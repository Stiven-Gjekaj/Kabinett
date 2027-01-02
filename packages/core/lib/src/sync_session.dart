import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';

import 'clock.dart';
import 'database.dart';
import 'photos.dart';
import 'record_codec.dart';
import 'store.dart';
import 'sync_channel.dart';

const _batchRows = 2000;
const _maxBatchBytes = 6 * 1024 * 1024;
const _photoPart = 256 * 1024;
const _maxAnswers = 16;

/// How far a sync with one device is.
class SyncProgress {
  const SyncProgress({this.isDone = false, this.photosLeft = 0});

  /// The two devices have the same data.
  final bool isDone;
  final int photosLeft;
}

/// The photos that a connection gets at this moment, so that two connections
/// do not get the same one.
typedef PhotoClaims = Set<String>;

/// The times between two messages. A test makes them shorter.
class SyncTimes {
  const SyncTimes({
    this.ping = const Duration(seconds: 15),
    this.silence = const Duration(seconds: 45),
    this.gather = const Duration(milliseconds: 150),
  });
  final Duration ping;
  final Duration silence;

  /// The wait after a local write, so that many writes go in one message.
  final Duration gather;
}

/// Checks the first message of a linked device. Throws if a sync is not safe.
void checkHello(SyncMessage hello, Store store) {
  final protocol = hello.integer('protocol');
  final data = hello.integer('data');
  if (protocol > syncProtocol || data > syncDataVersion) {
    throw const SyncException(SyncStop.updateThis);
  }
  if (protocol < syncProtocol || data < syncDataVersion) {
    throw const SyncException(SyncStop.updateOther);
  }
  if (hello.json['mode'] != 'sync') return;
  final wall = hello.integer('wall');
  final here = store.clock.wallMillis;
  if ((wall - here).abs() > maxClockDrift.inMilliseconds) {
    throw SyncException(SyncStop.clock, '$wall $here');
  }
}

/// The first message. [peer] is the other device, as this device knows it.
SyncMessage syncHello(Store store, String name, [PeerRow? peer]) =>
    SyncMessage(MessageKind.hello, {
      'mode': 'sync',
      'protocol': syncProtocol,
      'data': syncDataVersion,
      'device': store.deviceId,
      'name': name,
      'database': store.databaseId,
      'last': store.lastSeq,
      'wall': store.clock.wallMillis,
      // The first version does not send these two, and does not read them.
      if (peer != null) 'have': peer.received,
      if (peer?.database != null) 'of': peer!.database,
    });

/// The largest number of bytes that [json] needs in a message before the
/// compression. The other device counts these bytes, and not the letters.
int jsonBytes(Object? json) => switch (json) {
  final String text => text.codeUnits.fold(
    3,
    (sum, unit) =>
        sum +
        switch (unit) {
          0x22 || 0x5c => 2,
          < 0x20 => 6,
          < 0x80 => 1,
          < 0x800 => 2,
          // Half of a pair without the other half becomes an escape.
          >= 0xd800 && < 0xe000 => 6,
          _ => 3,
        },
  ),
  final List<Object?> list => list.fold(
    2,
    (sum, each) => sum + 1 + jsonBytes(each),
  ),
  final Map<String, Object?> map => map.entries.fold(
    2,
    (sum, each) => sum + 2 + jsonBytes(each.key) + jsonBytes(each.value),
  ),
  _ => '$json'.length,
};

/// What this device remembers about a linked device, next to its row.
///
/// - `given` is the last row that this device sent to it. If the other device
///   has a later row, then the database of this device is an old copy.
/// - `whole` is there while this device needs all rows of the other device,
///   also the rows that it sent itself at a time before.
class PeerNotes {
  PeerNotes(this.db, this.peer);
  final KabinettDatabase db;
  final String peer;

  Future<String?> _read(String name) async => (await (db.select(
    db.meta,
  )..where((m) => m.name.equals('$name:$peer'))).getSingleOrNull())?.value;

  Future<void> _write(String name, String? value) => value == null
      ? (db.delete(db.meta)..where((m) => m.name.equals('$name:$peer'))).go()
      : db
            .into(db.meta)
            .insertOnConflictUpdate(
              MetaCompanion.insert(name: '$name:$peer', value: value),
            );

  Future<int?> given() async => int.tryParse(await _read('given') ?? '');
  Future<void> setGiven(int? row) => _write('given', row?.toString());

  Future<bool> needsWhole() async => await _read('whole') != null;
  Future<void> setNeedsWhole(bool value) =>
      _write('whole', value ? 'yes' : null);
}

/// One connection with a linked device, after both sides said hello.
class SyncSession {
  SyncSession({
    required this.store,
    required this.photos,
    required this.channel,
    required this.peer,
    required this.hello,
    required this.claims,
    this.times = const SyncTimes(),
    this.onProgress,
    this.onPhoto,
    this.onMerged,
  });

  final Store store;
  final PhotoFolder photos;
  final SyncChannel channel;

  /// The id of the other device, as the stamps have it.
  final String peer;

  /// The first message of the other device.
  final SyncMessage hello;
  final PhotoClaims claims;
  final SyncTimes times;
  final void Function(SyncProgress progress)? onProgress;
  final void Function(String hash)? onPhoto;
  final void Function()? onMerged;

  // The reason can come before anything waits for it.
  final _end = Completer<void>()..future.ignore();
  final _absent = <String>{};
  final _mine = <String>{};
  Completer<SyncMessage>? _batch;
  Completer<SyncMessage>? _photo;
  Completer<void> _wake = Completer();
  bool _dirty = true;
  int _received = 0;
  late final _notes = PeerNotes(store.db, peer);

  /// The last row that this device sent to the other one at any time.
  int? _given;

  /// The next pull must also give the rows that came from this device.
  bool _whole = false;

  /// This database is an old copy, and the other device does not know it yet.
  bool _isOldCopy = false;

  /// The other device said that its database is an old copy.
  bool _startedAgain = false;

  /// The last row of this device that the other device has.
  int _sent = 0;
  bool _pulled = false;
  int _photosLeft = 0;
  int _answers = 0;
  Future<void> _answering = Future.value();
  Timer? _gather;
  final _alive = Stopwatch()..start();

  /// Runs until the connection ends. Throws the reason.
  Future<void> run() async {
    final written = store.onWrite.listen((_) => tellChanged());
    final pulse = Timer.periodic(times.ping, (_) {
      if (_alive.elapsed > times.silence) {
        return _fail(const SyncException(SyncStop.lost));
      }
      unawaited(_send(const SyncMessage(MessageKind.ping)));
    });
    final parts = <Future<void>>[];
    try {
      await _readCursor();
      parts
        ..add(_guard(_listen()))
        ..add(_guard(_work()));
      await _end.future;
    } finally {
      pulse.cancel();
      _gather?.cancel();
      await written.cancel();
      channel.close();
      claims.removeAll(_mine);
      for (final waiting in [_batch, _photo]) {
        if (waiting != null && !waiting.isCompleted) {
          waiting.future.ignore();
          waiting.completeError(const SyncException(SyncStop.lost));
        }
      }
      if (!_wake.isCompleted) _wake.complete();
      // A part can still be in the database or in a file.
      await Future.wait(parts);
      await _answering;
    }
  }

  void stop() => _fail(const SyncException(SyncStop.lost));

  void _fail(Object error) {
    if (!_end.isCompleted) _end.completeError(asSyncException(error));
  }

  Future<void> _guard(Future<void> part) async {
    try {
      await part;
    } on ClockDriftException catch (error) {
      await channel.refuse(SyncStop.clock);
      _fail(SyncException(SyncStop.clock, '$error'));
    } on Object catch (error) {
      _fail(error);
    }
  }

  Future<void> _send(SyncMessage message) =>
      channel.send(message).then((_) {}, onError: _fail);

  /// Tells the other device that this device has something new.
  void tellChanged() {
    if (_end.isCompleted || (_gather?.isActive ?? false)) return;
    _gather = Timer(
      times.gather,
      () => unawaited(_send(const SyncMessage(MessageKind.changed))),
    );
  }

  void _report() {
    if (_end.isCompleted) return;
    final isDone =
        _pulled && !_dirty && _photosLeft == 0 && _sent >= store.lastSeq;
    onProgress?.call(SyncProgress(isDone: isDone, photosLeft: _photosLeft));
  }

  Future<void> _readCursor() async {
    final db = store.db;
    final row = await (db.select(
      db.peers,
    )..where((p) => p.device.equals(peer))).getSingleOrNull();
    if (row == null) throw const SyncException(SyncStop.notLinked);
    final database = hello.text('database');
    // The other device has a new database, or an old copy of the same one.
    final isSame =
        row.database == database && row.received <= hello.integer('last');
    _received = isSame ? row.received : 0;
    _given = await _notes.given();
    _whole = await _notes.needsWhole();
    final have = hello.json['have'];
    if (have is int &&
        hello.text('of') == store.databaseId &&
        have > (_given ?? store.lastSeq)) {
      // The other device has rows that this database never saw.
      _isOldCopy = _whole = true;
      _received = 0;
    }
    await db.transaction(() async {
      if (_isOldCopy) await _notes.setNeedsWhole(true);
      await (db.update(db.peers)..where((p) => p.device.equals(peer))).write(
        PeersCompanion(database: Value(database), received: Value(_received)),
      );
    });
  }

  // -------------------------------------------------------------------------
  // Messages from the other device
  // -------------------------------------------------------------------------

  Future<void> _listen() async {
    while (!_end.isCompleted) {
      final message = await channel.receive();
      if (message == null) throw const SyncException(SyncStop.lost);
      _alive.reset();
      switch (message.kind) {
        case MessageKind.pull:
          final isWhole = message.json['all'] == true;
          _answer(() => _answerPull(message.integer('after'), isWhole));
        case MessageKind.want:
          _answer(() => _answerWant(message));
        case MessageKind.batch:
          _complete(_batch, message);
        case MessageKind.photo:
          _complete(_photo, message);
        case MessageKind.changed:
          _absent.clear();
          _wakeUp();
        case MessageKind.ping:
          break;
        case MessageKind.refuse:
          throw SyncChannel.refusal(message);
        case MessageKind.hello || MessageKind.link:
          throw const SyncException(SyncStop.damaged, 'order');
      }
    }
  }

  void _complete(Completer<SyncMessage>? waiting, SyncMessage message) {
    if (waiting == null || waiting.isCompleted) {
      throw const SyncException(SyncStop.damaged, 'answer');
    }
    waiting.complete(message);
  }

  void _wakeUp() {
    _dirty = true;
    if (!_wake.isCompleted) _wake.complete();
  }

  /// Answers in a queue of its own. The listener never waits for a send, or
  /// two devices that send at the same time can wait for each other.
  void _answer(Future<void> Function() work) {
    if (++_answers > _maxAnswers) {
      throw const SyncException(SyncStop.damaged, 'too many questions');
    }
    _answering = _answering.then((_) async {
      if (!_end.isCompleted) await _guard(work());
      _answers--;
    });
  }

  Future<void> _answerPull(int after, bool isWhole) async {
    final mustStartAgain = _isOldCopy && after > 0;
    _isOldCopy = false;
    if (mustStartAgain) {
      // The numbers of this database have a different meaning now.
      await channel.send(
        SyncMessage(MessageKind.batch, {
          'records': const <Object?>[],
          'purges': const <Object?>[],
          'last': after,
          'again': true,
        }),
      );
      return;
    }
    // The number of a pull is the last row that the other device saved.
    _sent = after;
    var limit = _batchRows;
    while (true) {
      final rows = await store.readSince(
        after,
        exceptFrom: isWhole ? null : peer,
        limit: limit,
      );
      final json = {
        'records': [for (final patch in rows.patches) patchToJson(patch)],
        'purges': [
          for (final mark in rows.purges) [mark.id, '${mark.stamp}'],
        ],
        'last': rows.last,
      };
      if (limit > 1 && jsonBytes(json) > _maxBatchBytes) {
        limit ~/= 4;
        if (limit < 1) limit = 1;
        continue;
      }
      if (rows.last == after) _sent = store.lastSeq;
      // This goes to the disk before the rows go out.
      if (rows.last > (_given ?? -1)) {
        await _notes.setGiven(_given = rows.last);
      }
      await channel.send(SyncMessage(MessageKind.batch, json));
      _report();
      return;
    }
  }

  Future<void> _answerWant(SyncMessage message) async {
    final hash = message.text('hash') ?? '';
    if (!isPhotoHash(hash)) throw const SyncException(SyncStop.damaged, 'hash');
    final isSmall = message.json['small'] == true;
    final from = message.integer('from');
    final file = isSmall ? photos.thumbnail(hash) : photos.file(hash);
    if (isSmall && !file.existsSync() && photos.has(hash)) {
      await photos.makeThumbnail(hash);
    }
    if (!file.existsSync()) {
      await channel.send(const SyncMessage(MessageKind.photo, {'size': 0}));
      return;
    }
    final open = await file.open();
    try {
      final size = await open.length();
      await open.setPosition(from < size ? from : size);
      final part = await open.read(isSmall ? maxSmallBytes : _photoPart);
      await channel.send(SyncMessage(MessageKind.photo, {'size': size}, part));
    } finally {
      await open.close();
    }
  }

  // -------------------------------------------------------------------------
  // Questions to the other device
  // -------------------------------------------------------------------------

  Future<void> _work() async {
    while (!_end.isCompleted) {
      _dirty = false;
      if (_wake.isCompleted) _wake = Completer();
      await _pullAll();
      final waits = await _getPhotos();
      _report();
      if (_dirty) continue;
      await (waits
          ? _wake.future.timeout(const Duration(seconds: 2), onTimeout: () {})
          : _wake.future);
    }
  }

  Future<void> _pullAll() async {
    while (true) {
      final waiting = _batch = Completer();
      await channel.send(
        SyncMessage(MessageKind.pull, {
          'after': _received,
          if (_whole) 'all': true,
        }),
      );
      final message = await waiting.future;
      if (message.json['again'] == true) {
        if (_startedAgain) throw const SyncException(SyncStop.damaged, 'again');
        _startedAgain = true;
        final db = store.db;
        await (db.update(db.peers)..where((p) => p.device.equals(peer))).write(
          const PeersCompanion(received: Value(0)),
        );
        _received = 0;
        continue;
      }
      final last = message.integer('last');
      if (last == _received) {
        if (_whole) await _notes.setNeedsWhole(_whole = false);
        break;
      }
      if (last < _received) throw const SyncException(SyncStop.damaged, 'last');
      final records = message.json['records'];
      final purges = message.json['purges'];
      if (records is! List<Object?> || purges is! List<Object?>) {
        throw const SyncException(SyncStop.damaged, 'batch');
      }
      final db = store.db;
      Future<void> save() =>
          (db.update(db.peers)..where((p) => p.device.equals(peer))).write(
            PeersCompanion(
              received: Value(last),
              lastSync: Value(store.clock.wallMillis),
            ),
          );
      if (records.isEmpty && purges.isEmpty) {
        await save();
      } else {
        await store.merge(
          [for (final each in records) patchFromJson(each, 'sync')],
          [for (final each in purges) purgeFromJson(each, 'sync')],
          origin: peer,
          inTransaction: save,
        );
        onMerged?.call();
      }
      _received = last;
    }
    _pulled = true;
    final db = store.db;
    await (db.update(db.peers)..where((p) => p.device.equals(peer))).write(
      PeersCompanion(lastSync: Value(store.clock.wallMillis)),
    );
  }

  /// Gets the photos that this device does not have. Gives true if another
  /// connection gets one of them.
  Future<bool> _getPhotos() async {
    final used = [
      for (final row
          in await store.db
              .customSelect('SELECT DISTINCT hash FROM photos WHERE alive')
              .get())
        row.read<String>('hash'),
    ];
    final here = await photos.all();
    final missing = [
      for (final hash in used)
        if (!here.contains(hash) && !_absent.contains(hash)) hash,
    ];
    _photosLeft = missing.length;
    _report();
    var waits = false;
    for (final hash in missing) {
      if (_dirty) return waits;
      if (photos.thumbnail(hash).existsSync()) continue;
      final answer = await _ask(hash, small: true, from: 0);
      if (answer.integer('size') > 0) {
        await photos.addSmall(hash, answer.bytes!);
      }
    }
    for (final hash in missing) {
      if (_dirty) return waits;
      if (!claims.add(hash)) {
        waits = true;
        continue;
      }
      _mine.add(hash);
      try {
        if (photos.has(hash) || await _getPhoto(hash)) {
          onPhoto?.call(hash);
        } else {
          _absent.add(hash);
        }
        _photosLeft--;
        _report();
      } finally {
        claims.remove(hash);
        _mine.remove(hash);
      }
    }
    return waits;
  }

  Future<SyncMessage> _ask(
    String hash, {
    required bool small,
    required int from,
  }) async {
    final waiting = _photo = Completer();
    await channel.send(
      SyncMessage(MessageKind.want, {
        'hash': hash,
        'small': small,
        'from': from,
      }),
    );
    return waiting.future;
  }

  Future<bool> _getPhoto(String hash) async {
    final part = photos.incoming(hash);
    await part.parent.create(recursive: true);
    var at = part.existsSync() ? await part.length() : 0;
    final file = await part.open(mode: FileMode.append);
    try {
      while (true) {
        final answer = await _ask(hash, small: false, from: at);
        final size = answer.integer('size');
        final bytes = answer.bytes ?? Uint8List(0);
        if (size == 0) return false;
        if (at > size) {
          await file.truncate(0);
          return false;
        }
        if (size > maxPhotoBytes ||
            at + bytes.length > size ||
            (bytes.isEmpty && at < size)) {
          throw const SyncException(SyncStop.damaged, 'photo');
        }
        await file.writeFrom(bytes);
        at += bytes.length;
        if (at == size) break;
      }
      await file.flush();
    } finally {
      await file.close();
    }
    if (photoHash(await part.readAsBytes()) != hash) {
      // Start again at the next connection.
      await part.delete();
      return false;
    }
    await photos.take(hash, part);
    return true;
  }
}
