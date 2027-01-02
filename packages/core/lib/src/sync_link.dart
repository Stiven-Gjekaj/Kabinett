import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'ids.dart';
import 'sync_channel.dart';

const linkTime = Duration(minutes: 2);

/// The attempts with digits in one window.
const linkAttempts = 5;
const _secretBytes = 16;

/// What a linked device tells about itself.
class DeviceIdentity {
  const DeviceIdentity({
    required this.device,
    required this.name,
    required this.key,
  });

  /// The id that is in the stamps of the device.
  final String device;
  final String name;

  /// The public key, in base64.
  final String key;

  /// The id of the record that all linked devices have.
  String get recordId => deviceRecordId(key);
}

String deviceRecordId(String key) => derivedId(['device', key]);

String keyText(Uint8List key) => base64Url.encode(key);

/// The content of the QR code.
class LinkCode {
  const LinkCode({
    required this.key,
    required this.secret,
    required this.hosts,
    required this.port,
  });

  /// Reads the text of a QR code. Gives null if it is not a link code.
  static LinkCode? parse(String text) {
    final uri = Uri.tryParse(text.trim());
    if (uri == null || !uri.isScheme('kabinett') || uri.host != 'link') {
      return null;
    }
    try {
      final key = base64Url.decode(uri.queryParameters['k'] ?? '');
      final secret = base64Url.decode(uri.queryParameters['s'] ?? '');
      final hosts = (uri.queryParameters['a'] ?? '').split(',');
      final port = int.parse(uri.queryParameters['p'] ?? '');
      if (key.length != 32 ||
          secret.length != _secretBytes ||
          hosts.length > 16 ||
          !hosts.every(isLocalAddress) ||
          port < 1 ||
          port > 65535) {
        return null;
      }
      return LinkCode(key: key, secret: secret, hosts: hosts, port: port);
    } on FormatException {
      return null;
    }
  }

  final Uint8List key;
  final Uint8List secret;
  final List<String> hosts;
  final int port;

  @override
  String toString() => Uri(
    scheme: 'kabinett',
    host: 'link',
    queryParameters: {
      'k': base64Url.encode(key),
      's': base64Url.encode(secret),
      'a': hosts.join(','),
      'p': '$port',
    },
  ).toString();
}

/// Tells if [host] is an address on a local network. Sync goes to no other
/// address, so that a false code cannot send the data to the internet.
bool isLocalAddress(String host) {
  final address = InternetAddress.tryParse(host);
  if (address == null) return false;
  if (address.isLoopback || address.isLinkLocal) return true;
  final bytes = address.rawAddress;
  if (address.type == InternetAddressType.IPv6) return bytes[0] & 0xfe == 0xfc;
  return bytes[0] == 10 ||
      (bytes[0] == 172 && bytes[1] >= 16 && bytes[1] < 32) ||
      (bytes[0] == 192 && bytes[1] == 168) ||
      // Private networks between devices use this part.
      (bytes[0] == 100 && bytes[1] >= 64 && bytes[1] < 128);
}

Uint8List _mac(List<int> key, String label, Uint8List hash) =>
    Uint8List.fromList(
      Hmac(sha256, key).convert([...utf8.encode(label), ...hash]).bytes,
    );

/// Compares two values in a time that does not depend on the values.
bool _equal(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a[i] ^ b[i];
  }
  return difference == 0;
}

/// The six digits that the two devices show.
String linkDigits(Uint8List first, Uint8List second, Uint8List hash) {
  final mac = _mac([...first, ...second], 'digits', hash);
  final number = ByteData.sublistView(mac).getUint64(0) >>> 1;
  return '${number % 1000000}'.padLeft(6, '0');
}

Uint8List _random([Random? random]) {
  final source = random ?? Random.secure();
  return Uint8List.fromList([
    for (var i = 0; i < _secretBytes; i++) source.nextInt(256),
  ]);
}

/// Asks the person. It gives the digits to compare, or the name of the other
/// device. False means no.
typedef AskDigits = Future<bool> Function(String digits);
typedef AskName = Future<bool> Function(String name);

/// The time in which this device accepts a new link.
class LinkWindow {
  LinkWindow({required this.askDigits, this.onLinked, Duration time = linkTime})
    : secret = _random() {
    _timer = Timer(time, close);
  }

  final Uint8List secret;
  final AskDigits askDigits;
  final void Function(DeviceIdentity other)? onLinked;
  late final Timer _timer;
  final _closed = Completer<void>();
  int _attempts = 0;
  bool _busy = false;

  bool get isOpen => !_closed.isCompleted;
  Future<void> get closed => _closed.future;

  void close() {
    _timer.cancel();
    if (isOpen) _closed.complete();
  }

  /// Only one device at a time can try. An attempt with digits counts. The
  /// secret of a code is too long to find, so an attempt with it does not.
  void _begin({required bool isCounted}) {
    if (!isOpen || _busy) throw const SyncException(SyncStop.linkClosed);
    _busy = true;
    if (isCounted && ++_attempts >= linkAttempts) {
      // This attempt can finish, but there is no other one.
      scheduleMicrotask(close);
    }
  }
}

Future<bool> _askInTime(Future<bool> answer, SyncChannel channel) => answer
    .timeout(linkTime, onTimeout: () => false)
    .then((yes) => yes && !channel.isClosed);

Map<String, Object?> _identity(DeviceIdentity me) => {
  'step': 'identity',
  'device': me.device,
  'name': me.name,
};

DeviceIdentity _readIdentity(
  SyncMessage message,
  SyncChannel channel,
  DeviceIdentity me,
) {
  final device = message.text('device');
  final name = message.text('name');
  if (message.json['step'] == 'no') {
    throw const SyncException(SyncStop.linkDeclined);
  }
  if (message.json['step'] != 'identity' ||
      device == null ||
      !isId(device) ||
      name == null) {
    throw const SyncException(SyncStop.damaged, 'identity');
  }
  final key = keyText(channel.remoteKey);
  if (device == me.device || key == me.key) {
    throw const SyncException(SyncStop.damaged, 'This is the same device');
  }
  return DeviceIdentity(
    device: device,
    name: name.length > 60 ? name.substring(0, 60) : name,
    key: key,
  );
}

Uint8List _value(SyncMessage message, String step, int length) {
  try {
    if (message.json['step'] == 'no') {
      throw const SyncException(SyncStop.linkDeclined);
    }
    final bytes = base64.decode(message.text('value') ?? '');
    if (message.json['step'] == step && bytes.length == length) return bytes;
  } on FormatException {
    // The same error as for each other bad value.
  }
  throw SyncException(SyncStop.damaged, step);
}

Future<void> _send(SyncChannel channel, String step, [List<int>? value]) =>
    channel.send(
      SyncMessage(MessageKind.link, {
        'step': step,
        if (value != null) 'value': base64.encode(value),
      }),
    );

/// The side that has the open window. [hello] is its first message.
Future<DeviceIdentity> answerLink(
  SyncChannel channel,
  SyncMessage hello,
  DeviceIdentity me,
  LinkWindow? window, {
  required Future<void> Function(DeviceIdentity other) save,
}) async {
  if (window == null) throw const SyncException(SyncStop.linkClosed);
  final proof = hello.text('proof');
  window._begin(isCounted: proof == null);
  try {
    final hash = channel.handshakeHash;
    if (proof != null) {
      final expected = base64.encode(_mac(window.secret, 'link', hash));
      if (!_equal(utf8.encode(proof), utf8.encode(expected))) {
        throw const SyncException(SyncStop.linkWrong);
      }
      await channel.send(SyncMessage(MessageKind.link, _identity(me)));
    } else {
      final mine = _random();
      await _send(channel, 'commit', _mac(mine, 'commit', hash));
      final theirs = _value(
        await channel.expect(MessageKind.link),
        'value',
        _secretBytes,
      );
      await _send(channel, 'value', mine);
      final digits = linkDigits(theirs, mine, hash);
      if (!await _askInTime(window.askDigits(digits), channel)) {
        await _send(channel, 'no');
        throw const SyncException(SyncStop.linkDeclined);
      }
      await channel.send(SyncMessage(MessageKind.link, _identity(me)));
    }
    // The other person looks at a question too.
    final other = _readIdentity(
      await channel.expect(MessageKind.link, within: linkTime),
      channel,
      me,
    );
    if (!window.isOpen && window._attempts < linkAttempts) {
      throw const SyncException(SyncStop.linkClosed);
    }
    await save(other);
    await _send(channel, 'done');
    window.close();
    window.onLinked?.call(other);
    return other;
  } finally {
    window._busy = false;
  }
}

Map<String, Object?> _hello(Map<String, Object?> more) => {
  'mode': 'link',
  'protocol': syncProtocol,
  'data': syncDataVersion,
  ...more,
};

Future<DeviceIdentity> _finishLink(
  SyncChannel channel,
  DeviceIdentity me,
  DeviceIdentity other,
  Future<void> Function(DeviceIdentity other) save,
) async {
  await channel.send(SyncMessage(MessageKind.link, _identity(me)));
  final done = await channel.expect(MessageKind.link);
  if (done.json['step'] != 'done') {
    throw const SyncException(SyncStop.damaged, 'done');
  }
  await save(other);
  return other;
}

/// The side that scanned [code]. The channel has the key of the code already.
Future<DeviceIdentity> linkWithCode(
  SyncChannel channel,
  LinkCode code,
  DeviceIdentity me, {
  required AskName ask,
  required Future<void> Function(DeviceIdentity other) save,
}) async {
  if (!_equal(channel.remoteKey, code.key)) {
    throw const SyncException(SyncStop.linkWrong);
  }
  await channel.send(
    SyncMessage(
      MessageKind.hello,
      _hello({
        'proof': base64.encode(
          _mac(code.secret, 'link', channel.handshakeHash),
        ),
      }),
    ),
  );
  final other = _readIdentity(
    await channel.expect(MessageKind.link),
    channel,
    me,
  );
  if (!await _askInTime(ask(other.name), channel)) {
    await _send(channel, 'no');
    throw const SyncException(SyncStop.linkDeclined);
  }
  return _finishLink(channel, me, other, save);
}

/// The side that selected a device in the list, or typed its address.
Future<DeviceIdentity> linkWithDigits(
  SyncChannel channel,
  DeviceIdentity me, {
  required AskDigits ask,
  required Future<void> Function(DeviceIdentity other) save,
}) async {
  final hash = channel.handshakeHash;
  await channel.send(SyncMessage(MessageKind.hello, _hello(const {})));
  final commit = _value(await channel.expect(MessageKind.link), 'commit', 32);
  final mine = _random();
  await _send(channel, 'value', mine);
  final theirs = _value(
    await channel.expect(MessageKind.link),
    'value',
    _secretBytes,
  );
  if (!_equal(commit, _mac(theirs, 'commit', hash))) {
    throw const SyncException(SyncStop.linkWrong);
  }
  if (!await _askInTime(ask(linkDigits(mine, theirs, hash)), channel)) {
    await _send(channel, 'no');
    throw const SyncException(SyncStop.linkDeclined);
  }
  final other = _readIdentity(
    await channel.expect(MessageKind.link, within: linkTime),
    channel,
    me,
  );
  return _finishLink(channel, me, other, save);
}
