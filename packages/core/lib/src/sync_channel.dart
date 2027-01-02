import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sodium/sodium_sumo.dart';

import 'noise.dart';
import 'reader.dart';

/// Raise this when the messages change in a way that an older app cannot read.
const syncProtocol = 1;

/// Raise this when the records change in a way that an older app can damage.
const syncDataVersion = 1;

const maxSyncMessage = 16 * 1024 * 1024;

/// The limit of a message that says hello, links two devices, or refuses. Such
/// a message has less than 1 KB in each version.
const maxFirstMessage = 16 * 1024;
const _handshakeTime = Duration(seconds: 10);

/// The longest wait for a device that must read why the connection ends.
const _refuseTime = Duration(seconds: 2);
final _prologue = utf8.encode('Kabinett sync 1');

/// The reason why two devices do not sync.
enum SyncStop {
  /// The other device does not know this device.
  notLinked,

  /// The user removed this device on another device.
  removed,

  /// The user removed the other device, here or on a linked device.
  removedHere,

  /// This app is too old for the other device.
  updateThis,

  /// The app on the other device is too old.
  updateOther,

  /// The two clocks are too far apart.
  clock,

  /// The link window is closed, or its time is over.
  linkClosed,

  /// The code or the digits are not correct.
  linkWrong,

  /// A person said no.
  linkDeclined,

  /// The other device sent something that is not correct.
  damaged,

  /// The connection ended.
  lost;

  static SyncStop of(Object? name) =>
      values.where((stop) => stop.name == name).firstOrNull ?? damaged;
}

class SyncException implements Exception {
  const SyncException(this.stop, [this.detail = '']);
  final SyncStop stop;
  final String detail;

  @override
  String toString() => detail.isEmpty ? stop.name : '${stop.name}: $detail';
}

/// Moves bytes to the other device. A test can use its own.
abstract interface class ByteLink {
  Stream<Uint8List> get input;

  /// Sends [bytes]. Completes when there is room for more.
  Future<void> send(Uint8List bytes);
  void close();
}

class SocketLink implements ByteLink {
  SocketLink(this.socket) : from = _from(socket) {
    socket.setOption(SocketOption.tcpNoDelay, true);
    // An error of the write side also comes out of the read side.
    unawaited(socket.done.then((_) {}, onError: (_) {}));
  }

  final Socket socket;

  /// The address of the other side.
  final String from;

  static String _from(Socket socket) {
    try {
      return socket.remoteAddress.address;
    } on SocketException {
      // The other side is gone.
      return '';
    }
  }

  @override
  Stream<Uint8List> get input => socket;

  @override
  Future<void> send(Uint8List bytes) {
    socket.add(bytes);
    return socket.flush();
  }

  @override
  void close() => socket.destroy();
}

enum MessageKind {
  hello,
  refuse,
  link,
  pull,
  batch,
  changed,
  want,
  photo,
  ping,
}

class SyncMessage {
  const SyncMessage(this.kind, [this.json = const {}, this.bytes]);

  final MessageKind kind;
  final Map<String, Object?> json;

  /// The part of a photo.
  final Uint8List? bytes;

  Uint8List encode() {
    final head = gzip.encode(utf8.encode(jsonEncode(json)));
    final body = bytes ?? Uint8List(0);
    final size = 4 + head.length + body.length;
    final out = Uint8List(5 + size);
    ByteData.sublistView(out)
      ..setUint8(0, kind.index)
      ..setUint32(1, size)
      ..setUint32(5, head.length);
    return out
      ..setAll(9, head)
      ..setAll(9 + head.length, body);
  }

  factory SyncMessage.decode(
    int kind,
    Uint8List content, {
    int limit = maxSyncMessage,
  }) {
    if (kind >= MessageKind.values.length || content.length < 4) {
      throw const SyncException(SyncStop.damaged, 'message');
    }
    final head = ByteData.sublistView(content).getUint32(0);
    if (head > content.length - 4) {
      throw const SyncException(SyncStop.damaged, 'length');
    }
    try {
      final text = utf8.decode(
        _unpack(Uint8List.sublistView(content, 4, 4 + head), limit),
      );
      final json = decodeUntrusted(text, maxBytes: limit);
      return SyncMessage(
        MessageKind.values[kind],
        json! as Map<String, Object?>,
        Uint8List.sublistView(content, 4 + head),
      );
    } on SyncException {
      rethrow;
    } on Exception catch (error) {
      throw SyncException(SyncStop.damaged, '$error');
    } on TypeError {
      throw const SyncException(SyncStop.damaged, 'content');
    }
  }

  String? text(String key) {
    final value = json[key];
    return value is String && value.length <= 500 ? value : null;
  }

  int integer(String key) {
    final value = json[key];
    if (value is int && value >= 0) return value;
    throw SyncException(SyncStop.damaged, key);
  }
}

Uint8List _unpack(Uint8List packed, int limit) {
  final out = BytesBuilder(copy: false);
  final sink = gzip.decoder.startChunkedConversion(_Limited(out, limit));
  const step = 1 << 14;
  for (var at = 0; at < packed.length; at += step) {
    final end = at + step < packed.length ? at + step : packed.length;
    sink.add(Uint8List.sublistView(packed, at, end));
  }
  sink.close();
  return out.takeBytes();
}

class _Limited implements Sink<List<int>> {
  _Limited(this.out, this.limit);
  final BytesBuilder out;
  final int limit;

  @override
  void add(List<int> data) {
    if (out.length + data.length > limit) {
      throw const SyncException(SyncStop.damaged, 'size');
    }
    out.add(data);
  }

  @override
  void close() {}
}

/// Reads an exact number of bytes from a stream. It reads no more than it
/// needs, so that a fast sender cannot fill the memory.
class _Intake {
  _Intake(Stream<Uint8List> input) : _input = StreamIterator(input);

  final StreamIterator<Uint8List> _input;
  Uint8List _rest = Uint8List(0);

  /// Gives null if the stream ends before the first byte.
  Future<Uint8List?> take(int count) async {
    final out = Uint8List(count);
    var filled = 0;
    while (filled < count) {
      if (_rest.isEmpty) {
        final bool more;
        try {
          more = await _input.moveNext();
        } on Object {
          throw const SyncException(SyncStop.lost);
        }
        if (!more) {
          if (filled == 0) return null;
          throw const SyncException(SyncStop.lost);
        }
        _rest = _input.current;
      }
      final step = _rest.length < count - filled
          ? _rest.length
          : count - filled;
      out.setRange(filled, filled + step, _rest);
      _rest = Uint8List.sublistView(_rest, step);
      filled += step;
    }
    return out;
  }
}

/// An encrypted connection. The other side proved [remoteKey].
class SyncChannel {
  SyncChannel._(this._link, this._intake, this._noise);

  /// Connects to a device. [accept] gets the key of the other side before this
  /// device shows its own key.
  static Future<SyncChannel> connect(
    SodiumSumo sodium,
    ByteLink link,
    NoiseKeys keys, {
    required bool Function(Uint8List key) accept,
  }) => _shake(link, () async {
    final intake = _Intake(link.input);
    final noise = NoiseHandshake(
      sodium,
      initiator: true,
      keys: keys,
      prologue: _prologue,
    );
    await _write(link, noise.write(Uint8List(0)));
    noise.read(await _read(intake));
    if (!accept(noise.remotePublic!)) {
      throw const SyncException(SyncStop.notLinked);
    }
    await _write(link, noise.write(Uint8List(0)));
    return SyncChannel._(link, intake, noise.finish());
  });

  /// Answers a device that connects.
  static Future<SyncChannel> answer(
    SodiumSumo sodium,
    ByteLink link,
    NoiseKeys keys,
  ) => _shake(link, () async {
    final intake = _Intake(link.input);
    final noise = NoiseHandshake(
      sodium,
      initiator: false,
      keys: keys,
      prologue: _prologue,
    );
    noise.read(await _read(intake));
    await _write(link, noise.write(Uint8List(0)));
    noise.read(await _read(intake));
    return SyncChannel._(link, intake, noise.finish());
  });

  static Future<SyncChannel> _shake(
    ByteLink link,
    Future<SyncChannel> Function() steps,
  ) async {
    // A close of the link ends a step that waits.
    final timer = Timer(_handshakeTime, link.close);
    try {
      return await steps();
    } on Object catch (error) {
      link.close();
      throw asSyncException(error);
    } finally {
      timer.cancel();
    }
  }

  final ByteLink _link;
  final _Intake _intake;
  final NoiseChannel _noise;
  Future<void> _sending = Future.value();
  bool _closed = false;

  Uint8List get remoteKey => _noise.remotePublic;
  Uint8List get handshakeHash => _noise.handshakeHash;
  bool get isClosed => _closed;

  static Future<void> _write(ByteLink link, Uint8List message) {
    final out = Uint8List(2 + message.length);
    ByteData.sublistView(out).setUint16(0, message.length);
    return link.send(out..setAll(2, message));
  }

  static Future<Uint8List> _read(_Intake intake) async =>
      await _readOrEnd(intake) ?? (throw const SyncException(SyncStop.lost));

  static Future<Uint8List?> _readOrEnd(_Intake intake) async {
    final size = await intake.take(2);
    if (size == null) return null;
    final count = ByteData.sublistView(size).getUint16(0);
    return await intake.take(count) ??
        (count == 0
            ? throw const SyncException(SyncStop.damaged, 'empty')
            : throw const SyncException(SyncStop.lost));
  }

  /// Sends one message after all messages before it.
  Future<void> send(SyncMessage message) {
    final next = _sending.then((_) async {
      if (_closed) throw const SyncException(SyncStop.lost);
      final data = message.encode();
      try {
        for (var at = 0; at < data.length; at += maxNoisePayload) {
          final end = at + maxNoisePayload < data.length
              ? at + maxNoisePayload
              : data.length;
          await _write(
            _link,
            _noise.seal(Uint8List.sublistView(data, at, end)),
          );
        }
      } on Object catch (error) {
        close();
        throw asSyncException(error);
      }
    });
    _sending = next.then((_) {}, onError: (_) {});
    return next;
  }

  /// Reads the next message. Gives null when the other side closed.
  ///
  /// A message has at most [limit] bytes, packed and also unpacked.
  Future<SyncMessage?> receive({int limit = maxSyncMessage}) async {
    try {
      final first = await _readOrEnd(_intake);
      if (first == null) return null;
      var data = _noise.open(first);
      if (data.length < 5) throw const SyncException(SyncStop.damaged, 'head');
      final size = ByteData.sublistView(data).getUint32(1);
      if (size > limit) {
        throw const SyncException(SyncStop.damaged, 'size');
      }
      if (data.length < 5 + size) {
        final all = BytesBuilder(copy: false)..add(data);
        while (all.length < 5 + size) {
          final part = _noise.open(await _read(_intake));
          if (part.isEmpty) throw const SyncException(SyncStop.damaged, 'part');
          all.add(part);
        }
        data = all.takeBytes();
      }
      if (data.length != 5 + size) {
        throw const SyncException(SyncStop.damaged, 'length');
      }
      return SyncMessage.decode(
        data[0],
        Uint8List.sublistView(data, 5),
        limit: limit,
      );
    } on Object catch (error) {
      close();
      throw asSyncException(error);
    }
  }

  /// Reads the next message. It must have the kind [kind].
  ///
  /// The message must be small, because the two devices still say hello.
  Future<SyncMessage> expect(
    MessageKind kind, {
    Duration within = _handshakeTime,
  }) async {
    final timer = Timer(within, close);
    try {
      final message = await receive(limit: maxFirstMessage);
      if (message == null) throw const SyncException(SyncStop.lost);
      if (message.kind == MessageKind.refuse) throw refusal(message);
      if (message.kind != kind) {
        throw SyncException(SyncStop.damaged, 'order: ${message.kind.name}');
      }
      return message;
    } finally {
      timer.cancel();
    }
  }

  /// Tells the reason to the other side, and closes.
  ///
  /// A device that reads nothing does not hear the reason, but the connection
  /// ends.
  Future<void> refuse(SyncStop stop) async {
    final timer = Timer(_refuseTime, close);
    try {
      // The other side reads the reason as a text about itself.
      final reason = stop == SyncStop.removedHere ? SyncStop.removed : stop;
      await send(SyncMessage(MessageKind.refuse, {'reason': reason.name}));
      // Give the message time to arrive before the socket goes away.
      await Future<void>.delayed(const Duration(milliseconds: 100));
    } on SyncException {
      // The other side is gone.
    } finally {
      timer.cancel();
      close();
    }
  }

  static SyncException refusal(SyncMessage message) =>
      SyncException(switch (SyncStop.of(message.json['reason'])) {
        // The other side speaks about itself.
        SyncStop.updateThis => SyncStop.updateOther,
        SyncStop.updateOther => SyncStop.updateThis,
        SyncStop.removedHere => SyncStop.damaged,
        final other => other,
      });

  void close() {
    if (_closed) return;
    _closed = true;
    _link.close();
  }
}

SyncException asSyncException(Object error) => switch (error) {
  final SyncException known => known,
  NoiseException(:final message) => SyncException(SyncStop.damaged, message),
  InvalidFileException() => SyncException(SyncStop.damaged, '$error'),
  IOException() || StateError() => const SyncException(SyncStop.lost),
  _ => SyncException(SyncStop.damaged, '$error'),
};
