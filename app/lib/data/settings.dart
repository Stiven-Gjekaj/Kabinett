import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:kabinett_core/kabinett_core.dart';

import '../l10n/texts.dart';

/// The first name of this device. A phone often gives "localhost" as [host],
/// and then two linked devices have the same useless name.
String deviceNameFrom(
  String host, {
  required bool isPhone,
  required double shortestSide,
}) {
  final name = host.trim().replaceFirst(
    RegExp(r'\.local$', caseSensitive: false),
    '',
  );
  if (name.isNotEmpty && !name.toLowerCase().startsWith('localhost')) {
    return name;
  }
  final t = lookupTexts(const Locale('en'));
  if (!isPhone) return t.computer;
  return shortestSide >= 600 ? t.tablet : t.phone;
}

/// The choices that stay on this device. They are not in a sync, a backup, or
/// an export.
class Settings extends ChangeNotifier {
  Settings(this._file, this._values);

  static Future<Settings> open(File file) async {
    var values = <String, Object?>{};
    try {
      values = jsonDecode(await file.readAsString()) as Map<String, Object?>;
    } on Object {
      // The first start has no file. A damaged file must not stop the app.
    }
    return Settings(file, values);
  }

  final File _file;
  final Map<String, Object?> _values;
  Future<void> _saving = Future.value();

  T? _get<T>(String key) => switch (_values[key]) {
    final T value => value,
    _ => null,
  };

  void _set(String key, Object? value) {
    if (_values[key] == value) return;
    value == null ? _values.remove(key) : _values[key] = value;
    notifyListeners();
    final text = jsonEncode(_values);
    _saving = _saving.then((_) async {
      final part = File('${_file.path}.part');
      await part.writeAsString(text, flush: true);
      await part.rename(_file.path);
    });
  }

  /// Completes when the last change is on the disk.
  Future<void> get saved => _saving;

  /// `light`, `dark`, or null for the choice of the system.
  String? get theme => _get('theme');
  set theme(String? value) => _set('theme', value);

  String get currency => _get('currency') ?? _systemCurrency();
  set currency(String value) => _set('currency', value);

  String get deviceName => _get('deviceName') ?? _systemName();
  set deviceName(String value) => _set('deviceName', value.trim());

  bool get syncOn => _get('syncOn') ?? false;
  set syncOn(bool value) => _set('syncOn', value);

  /// The address of the folder for the backups outside the app.
  String? get backupFolder => _get('backupFolder');
  set backupFolder(String? value) => _set('backupFolder', value);

  String? get backupFolderName => _get('backupFolderName');
  set backupFolderName(String? value) => _set('backupFolderName', value);

  bool get askedForFolder => _get('askedForFolder') ?? false;
  set askedForFolder(bool value) => _set('askedForFolder', value);

  int get lastDailyBackup => _get('lastDailyBackup') ?? 0;
  set lastDailyBackup(int value) => _set('lastDailyBackup', value);

  /// The last row of the database that a daily backup holds.
  int get backedUpSeq => _get('backedUpSeq') ?? -1;
  set backedUpSeq(int value) => _set('backedUpSeq', value);

  /// True until the folder of the user holds the newest backup.
  bool get outsideBackupDue => _get('outsideBackupDue') ?? false;
  set outsideBackupDue(bool value) =>
      _set('outsideBackupDue', value ? true : null);

  bool get reminders => _get('reminders') ?? false;
  set reminders(bool value) => _set('reminders', value);

  String? get authorName => _get('authorName');
  set authorName(String? value) => _set('authorName', value);

  /// The hosts that the user permitted, for each type.
  Set<String> hostsOf(String typeId) => {
    ...?(_get<Map<String, Object?>>('hosts')?[typeId] as List<Object?>?)
        ?.cast<String>(),
  };

  void permitHosts(String typeId, Set<String> hosts) => _set('hosts', {
    ...?_get<Map<String, Object?>>('hosts'),
    typeId: hosts.toList(),
  });

  /// The AI provider: `off`, `anthropic`, `openai`, or `ollama`.
  String get aiProvider => _get('aiProvider') ?? 'off';
  set aiProvider(String value) => _set('aiProvider', value);
  String get aiModel => _get('aiModel') ?? '';
  set aiModel(String value) => _set('aiModel', value.trim());
  String get aiAddress => _get('aiAddress') ?? 'http://localhost:11434';
  set aiAddress(String value) => _set('aiAddress', value.trim());

  /// The collection that got the last new item on this device.
  String? get lastCollection => _get('lastCollection');
  set lastCollection(String? value) => _set('lastCollection', value);

  /// The last layout of a collection on this device.
  ThingQuery viewOf(String collection) => ThingQuery.fromJson(
    _get<Map<String, Object?>>('views')?[collection],
    collectionId: collection,
  );

  void rememberView(String collection, ThingQuery query) => _set('views', {
    ...?_get<Map<String, Object?>>('views'),
    collection: {
      for (final MapEntry(:key, :value) in query.toJson().entries)
        if (const {'sort', 'descending', 'table'}.contains(key)) key: value,
    },
  });

  static String _systemName() {
    final view = PlatformDispatcher.instance.views.firstOrNull;
    return deviceNameFrom(
      Platform.localHostname,
      isPhone: Platform.isIOS || Platform.isAndroid,
      shortestSide: view == null
          ? 0
          : view.physicalSize.shortestSide / view.devicePixelRatio,
    );
  }

  static String _systemCurrency() {
    final country = Platform.localeName
        .split('.')
        .first
        .split(RegExp('[_-]'))
        .last
        .toUpperCase();
    const known = {
      'US': 'USD', 'GB': 'GBP', 'JP': 'JPY', 'CH': 'CHF', 'CA': 'CAD', //
      'AU': 'AUD', 'NZ': 'NZD', 'SE': 'SEK', 'NO': 'NOK', 'DK': 'DKK',
      'PL': 'PLN', 'CZ': 'CZK', 'HU': 'HUF', 'RO': 'RON', 'TR': 'TRY',
      'BR': 'BRL', 'MX': 'MXN', 'IN': 'INR', 'CN': 'CNY', 'KR': 'KRW',
      'ZA': 'ZAR', 'AL': 'ALL', 'SG': 'SGD', 'HK': 'HKD', 'TW': 'TWD',
      'TH': 'THB', 'ID': 'IDR', 'PH': 'PHP', 'IL': 'ILS', 'UA': 'UAH',
    };
    return known[country] ?? 'EUR';
  }
}
