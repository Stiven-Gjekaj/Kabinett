import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sodium/sodium_sumo.dart';

import '../platform/backup_folder.dart';
import '../platform/finder.dart';
import '../platform/reminders.dart';
import '../platform/secrets.dart';
import 'gallery_client.dart';
import 'settings.dart';

const appVersion = '1.0.0';
const appRepository = 'ZeroWarnings/Kabinett';
const galleryRepository = 'ZeroWarnings/Kabinett-Gallery';

/// How the last automatic backup went.
enum BackupState { unknown, good, noFolder, folderGone, failed }

/// All that the screens use. One object lives as long as the app.
class Services {
  Services._({
    required this.root,
    required this.work,
    required this.store,
    required this.photos,
    required this.settings,
    required this.secrets,
    required this.sodium,
    required this.builtInTypes,
    required this.csvMaps,
    required this.reminders,
    LookupTransport? transport,
    Finder? finder,
  }) : library = Library(store),
       transport =
           transport ??
           HttpTransport(
             userAgent:
                 'Kabinett/$appVersion (+https://github.com/$appRepository)',
           ) {
    lookup = LookupClient(
      this.transport,
      keyOf: (host) => secrets.read(lookupKeyName(host)),
    );
    gallery = GalleryClient(this.transport, File(p.join(root.path, 'gallery')));
    sync = SyncService(
      store: store,
      photos: photos,
      sodium: sodium,
      keyBox: SyncKeyBox(secrets),
      finder: finder ?? BonsoirFinder(),
      deviceName: () => settings.deviceName,
      onPhoto: (hash) => photoArrived.value++,
    );
    _writes = store.onWrite.listen((_) => _afterWrite());
  }

  /// Opens the data of the app. [root] is a folder that only a test gives.
  static Future<Services> open({
    Directory? root,
    Secrets? secrets,
    LookupTransport? transport,
    Finder? finder,
  }) async {
    final folder = root ?? await getApplicationSupportDirectory();
    await folder.create(recursive: true);
    final work = Directory(p.join(folder.path, 'work'));
    // A stopped job can leave a file here.
    if (work.existsSync()) await work.delete(recursive: true);
    await work.create();
    final file = File(p.join(folder.path, 'kabinett.sqlite'));
    final copies = Directory(p.join(folder.path, 'before-update'));
    await copyBeforeMigration(file, copies, KabinettDatabase.currentSchema);
    await removeOldCopies(copies, DateTime.now());
    final db = KabinettDatabase(
      NativeDatabase.createInBackground(
        file,
        setup: (raw) => raw
          ..execute('PRAGMA journal_mode = WAL')
          ..execute('PRAGMA synchronous = NORMAL'),
      ),
    );
    final results = await Future.wait<Object>([
      Store.open(db),
      Settings.open(File(p.join(folder.path, 'settings.json'))),
      Future.sync(SodiumSumoInit.init),
      _readTypes(),
      _readMaps(),
    ]);
    return Services._(
      root: folder,
      work: work,
      store: results[0] as Store,
      settings: results[1] as Settings,
      sodium: results[2] as SodiumSumo,
      builtInTypes: results[3] as List<TypeDef>,
      csvMaps: results[4] as List<CsvMap>,
      photos: PhotoFolder(Directory(p.join(folder.path, 'photos'))),
      secrets: secrets ?? PlatformSecrets(),
      reminders: Reminders(),
      transport: transport,
      finder: finder,
    );
  }

  static Future<List<String>> _assets(String folder) async {
    final all = await AssetManifest.loadFromAssetBundle(rootBundle);
    return Future.wait([
      for (final name in all.listAssets())
        if (name.startsWith(folder) && name.endsWith('.json'))
          rootBundle.loadString(name, cache: false),
    ]);
  }

  static Future<List<TypeDef>> _readTypes() async =>
      [for (final text in await _assets('assets/types/')) TypeDef.parse(text)]
        ..sort((a, b) => foldText(a.name).compareTo(foldText(b.name)));

  static Future<List<CsvMap>> _readMaps() async => [
    for (final text in await _assets('assets/maps/'))
      CsvMap.fromJson(jsonDecode(text)),
  ];

  final Directory root;
  final Directory work;
  final Store store;
  final Library library;
  final PhotoFolder photos;
  final Settings settings;
  final Secrets secrets;
  final SodiumSumo sodium;
  final List<TypeDef> builtInTypes;
  final List<CsvMap> csvMaps;
  final Reminders reminders;
  final LookupTransport transport;
  late final LookupClient lookup;
  late final GalleryClient gallery;
  late final SyncService sync;
  late final StreamSubscription<void> _writes;

  /// Changes when a photo comes from a linked device.
  final photoArrived = ValueNotifier(0);
  final backupState = ValueNotifier(BackupState.unknown);

  KabinettDatabase get db => store.db;

  Timer? _afterWriteTimer;

  void _afterWrite() {
    _afterWriteTimer?.cancel();
    _afterWriteTimer = Timer(const Duration(seconds: 5), () {
      if (settings.reminders) unawaited(updateReminders());
    });
  }

  // -------------------------------------------------------------------------
  // Backups
  // -------------------------------------------------------------------------

  Backups get insideBackups => Backups(insidePlace(root));

  Backups? get outsideBackups {
    final address = settings.backupFolder;
    return address == null ? null : Backups(openBackupFolder(address));
  }

  Future<Object?> _lastBackup = Future.value();

  /// Makes a backup in the selected folder and inside the app.
  ///
  /// Only one backup runs at a time. Throws if none of the two places works. If
  /// only the selected folder fails, the state that this gives tells it.
  Future<BackupState> backUp(
    BackupReason reason, {
    Report? onProgress,
    Cancel? cancel,
  }) => _inTurn(() => _backUp(reason, onProgress, cancel));

  Future<T> _inTurn<T>(Future<T> Function() work) {
    final next = _lastBackup.then((_) {}, onError: (_) {}).then((_) => work());
    _lastBackup = next;
    return next;
  }

  /// Restores a backup of [place]. Gives the result and the number of missing
  /// photos.
  ///
  /// If the app holds data, it makes a backup of that data first. No other
  /// backup runs until the end, because it could remove [info].
  Future<(RestoreResult, int)> restoreBackup(
    Backups place,
    BackupInfo info,
    RestoreMode mode, {
    Report? onProgress,
    Cancel? cancel,
  }) => _inTurn(() async {
    if (!await isEmptyStore(store)) {
      await _backUp(BackupReason.beforeRestore, null, cancel, keep: info.path);
    }
    cancel?.check();
    return place.restore(
      info,
      store,
      photos,
      mode,
      onProgress: onProgress,
      cancel: cancel,
    );
  });

  Future<BackupState> _backUp(
    BackupReason reason,
    Report? onProgress,
    Cancel? cancel, {
    String? keep,
  }) async {
    await Directory(p.join(root.path, 'backups')).create(recursive: true);
    final state = await _backUpOutside(reason, onProgress, cancel, keep);
    try {
      // With a good outside backup, the inside one is a second copy.
      await insideBackups.make(
        store,
        photos,
        reason,
        work: work,
        keep: keep,
        onProgress: state == BackupState.noFolder ? onProgress : null,
        cancel: cancel,
      );
    } on CancelledException {
      if (state != BackupState.good) rethrow;
    } on Exception {
      if (state != BackupState.good) {
        backupState.value = BackupState.failed;
        rethrow;
      }
    }
    return backupState.value = state;
  }

  Future<BackupState> _backUpOutside(
    BackupReason reason,
    Report? onProgress,
    Cancel? cancel,
    String? keep,
  ) async {
    final outside = outsideBackups;
    if (outside == null) return BackupState.noFolder;
    final address = settings.backupFolder;
    try {
      await outside.make(
        store,
        photos,
        reason,
        work: work,
        keep: keep,
        onProgress: onProgress,
        cancel: cancel,
      );
      // The user can select a different folder while this runs.
      if (address == settings.backupFolder) settings.outsideBackupDue = false;
      return BackupState.good;
    } on CancelledException {
      rethrow;
    } on Exception {
      settings.outsideBackupDue = true;
      _lastOutsideFault = DateTime.now();
      // A phone gives the same error for a full disk and for a folder that is
      // gone, so look at the folder.
      return await _opens(outside.place)
          ? BackupState.failed
          : BackupState.folderGone;
    }
  }

  static Future<bool> _opens(BackupPlace place) async {
    try {
      await place.list('');
      return true;
    } on Exception {
      return false;
    }
  }

  DateTime? _lastOutsideFault;

  /// Asks for the outside folder. Gives false if the user stops.
  Future<bool> selectBackupFolder() async {
    final folder = await pickBackupFolder();
    if (folder == null) return false;
    settings
      ..backupFolder = folder.address
      ..backupFolderName = folder.name
      ..outsideBackupDue = true
      ..askedForFolder = true;
    await checkBackupFolder();
    return true;
  }

  bool _checking = false;

  /// Makes the backup of the day when data changed.
  Future<void> dailyBackup({DateTime? now}) async {
    if (_checking) return;
    _checking = true;
    try {
      final today = now ?? DateTime.now();
      final last = DateTime.fromMillisecondsSinceEpoch(
        settings.lastDailyBackup,
      );
      final isToday =
          last.year == today.year &&
          last.month == today.month &&
          last.day == today.day;
      final seq = store.lastSeq;
      if (isToday || seq == settings.backedUpSeq || seq == 0) {
        await checkBackupFolder();
        await _retryOutside();
        return;
      }
      await backUp(BackupReason.daily);
      settings
        ..lastDailyBackup = today.millisecondsSinceEpoch
        ..backedUpSeq = seq;
    } on Exception {
      // The state shows the fault on the home screen.
    } finally {
      _checking = false;
    }
  }

  /// Makes the outside backup that did not work before.
  ///
  /// The inside backup of the day is there already. A second one would push out
  /// an older day.
  Future<void> _retryOutside() async {
    final last = _lastOutsideFault;
    if (!settings.outsideBackupDue ||
        store.lastSeq == 0 ||
        backupState.value == BackupState.folderGone ||
        (last != null &&
            DateTime.now().difference(last) < const Duration(hours: 1))) {
      return;
    }
    await _inTurn(
      () async => backupState.value = await _backUpOutside(
        BackupReason.daily,
        null,
        null,
        null,
      ),
    );
  }

  /// Finds out if the outside folder still works.
  ///
  /// A list of the folder is not a backup, so a failed backup stays visible
  /// until one works.
  Future<void> checkBackupFolder() async {
    final address = settings.backupFolder;
    if (address == null) {
      backupState.value = BackupState.noFolder;
      return;
    }
    final before = backupState.value;
    final wasBroken =
        before == BackupState.failed || before == BackupState.folderGone;
    backupState.value = !await _opens(openBackupFolder(address))
        ? BackupState.folderGone
        : wasBroken && settings.outsideBackupDue
        ? BackupState.failed
        : BackupState.good;
  }

  // -------------------------------------------------------------------------
  // Reminders and the life of the app
  // -------------------------------------------------------------------------

  Future<void> updateReminders() async {
    final loans = await db
        .customSelect(
          'SELECT l.id AS id, l.borrower AS borrower, l.date_due AS due, '
          't.title AS title FROM loans l JOIN copies c ON c.id = l.copy_id '
          'JOIN things t ON t.id = c.thing_id WHERE l.alive AND c.alive '
          'AND t.alive AND l.date_returned IS NULL AND l.date_due IS NOT NULL '
          'ORDER BY l.date_due LIMIT 60',
        )
        .get();
    await reminders.replaceAll([
      if (settings.reminders)
        for (final row in loans)
          (
            borrower: row.read<String>('borrower'),
            title: row.read<String>('title'),
            due: row.read<String>('due'),
          ),
    ]);
  }

  /// The app is on the screen.
  Future<void> resume() async {
    if (settings.syncOn) {
      try {
        await sync.start();
      } on Exception {
        // The settings show that the sync does not run.
      }
    }
    await dailyBackup();
  }

  /// The app goes to the background. A phone stops the network soon.
  Future<void> pause() async {
    if (Platform.isIOS || Platform.isAndroid) await sync.stop();
  }

  Future<void> close() async {
    _afterWriteTimer?.cancel();
    await _writes.cancel();
    await sync.close();
    await settings.saved;
    await store.close();
  }
}
