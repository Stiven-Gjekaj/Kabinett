import 'dart:ffi';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hashes;
import 'package:ffi/ffi.dart';
import 'package:sodium/sodium_sumo.dart';

/// The Noise protocol, revision 34, with the pattern XX.
///
/// All ciphers come from libsodium. The hash comes from `package:crypto`. The
/// test compares each message with the public test vectors of the protocol.
const noiseName = 'Noise_XX_25519_ChaChaPoly_SHA256';

/// The largest Noise message, and the text that fits into it.
const maxNoiseMessage = 65535;
const noiseTagBytes = 16;
const maxNoisePayload = maxNoiseMessage - noiseTagBytes;
const _keyBytes = 32;

typedef _AeadNative = Int Function(
  Pointer<Uint8> out,
  Pointer<UnsignedLongLong> outLength,
  Pointer<Uint8> input,
  UnsignedLongLong inputLength,
  Pointer<Uint8> data,
  UnsignedLongLong dataLength,
  Pointer<Uint8> secretNonce,
  Pointer<Uint8> nonce,
  Pointer<Uint8> key,
);

typedef _OpenNative = Int Function(
  Pointer<Uint8> out,
  Pointer<UnsignedLongLong> outLength,
  Pointer<Uint8> secretNonce,
  Pointer<Uint8> input,
  UnsignedLongLong inputLength,
  Pointer<Uint8> data,
  UnsignedLongLong dataLength,
  Pointer<Uint8> nonce,
  Pointer<Uint8> key,
);

// The Dart interface of libsodium leaves out this cipher, but the library has
// it. Noise needs exactly this one.
@Native<_AeadNative>(
  symbol: 'crypto_aead_chacha20poly1305_ietf_encrypt',
  assetId: 'package:sodium/libsodium',
)
external int _seal(
  Pointer<Uint8> out,
  Pointer<UnsignedLongLong> outLength,
  Pointer<Uint8> input,
  int inputLength,
  Pointer<Uint8> data,
  int dataLength,
  Pointer<Uint8> secretNonce,
  Pointer<Uint8> nonce,
  Pointer<Uint8> key,
);

@Native<_OpenNative>(
  symbol: 'crypto_aead_chacha20poly1305_ietf_decrypt',
  assetId: 'package:sodium/libsodium',
)
external int _open(
  Pointer<Uint8> out,
  Pointer<UnsignedLongLong> outLength,
  Pointer<Uint8> secretNonce,
  Pointer<Uint8> input,
  int inputLength,
  Pointer<Uint8> data,
  int dataLength,
  Pointer<Uint8> nonce,
  Pointer<Uint8> key,
);

/// The other side sent something that is not correct. Close the connection.
class NoiseException implements Exception {
  const NoiseException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// The key pair of a device.
class NoiseKeys {
  NoiseKeys(this.secret, this.public);

  factory NoiseKeys.generate(SodiumSumo sodium) =>
      NoiseKeys.fromSecret(sodium, sodium.randombytes.buf(_keyBytes));

  factory NoiseKeys.fromSecret(SodiumSumo sodium, Uint8List secret) {
    if (secret.length != _keyBytes) {
      throw const NoiseException('A key has the wrong length');
    }
    final key = SecureKey.fromList(sodium, secret);
    try {
      return NoiseKeys(secret, sodium.crypto.scalarmult.base(n: key));
    } finally {
      key.dispose();
    }
  }

  final Uint8List secret;
  final Uint8List public;
}

class _Cipher {
  Uint8List? key;
  int _nonce = 0;

  void start(Uint8List newKey) {
    key = newKey;
    _nonce = 0;
  }

  Uint8List seal(Uint8List data, Uint8List text) => _run(data, text, true);

  Uint8List open(Uint8List data, Uint8List sealed) => _run(data, sealed, false);

  Uint8List _run(Uint8List data, Uint8List input, bool sealing) {
    final key = this.key;
    if (key == null) return input;
    if (!sealing && input.length < noiseTagBytes) {
      throw const NoiseException('A message is too short');
    }
    if (_nonce >= 1 << 62) throw const NoiseException('The channel is old');
    return using((arena) {
      Pointer<Uint8> copy(Uint8List bytes) {
        final pointer = arena<Uint8>(bytes.length + 1);
        pointer.asTypedList(bytes.length).setAll(0, bytes);
        return pointer;
      }

      final nonce = arena<Uint8>(12);
      nonce.asTypedList(12).fillRange(0, 12, 0);
      for (var i = 0; i < 8; i++) {
        nonce[4 + i] = (_nonce >> (8 * i)) & 0xff;
      }
      final length = arena<UnsignedLongLong>();
      final out = arena<Uint8>(input.length + noiseTagBytes);
      final keyPointer = copy(key);
      final result = sealing
          ? _seal(
              out,
              length,
              copy(input),
              input.length, //
              copy(data),
              data.length,
              nullptr,
              nonce,
              keyPointer,
            )
          : _open(
              out,
              length,
              nullptr,
              copy(input),
              input.length, //
              copy(data),
              data.length,
              nonce,
              keyPointer,
            );
      keyPointer.asTypedList(_keyBytes).fillRange(0, _keyBytes, 0);
      if (result != 0) {
        throw const NoiseException('A message is damaged or not from the peer');
      }
      _nonce++;
      return Uint8List.fromList(out.asTypedList(length.value));
    });
  }
}

/// The encrypted channel after a handshake.
class NoiseChannel {
  NoiseChannel._(
    this._send,
    this._receive,
    this.remotePublic,
    this.handshakeHash,
  );

  final _Cipher _send;
  final _Cipher _receive;

  /// The public key that the other side proved.
  final Uint8List remotePublic;

  /// A value that only this handshake has. The two sides have the same one.
  final Uint8List handshakeHash;

  static final _none = Uint8List(0);

  Uint8List seal(Uint8List text) {
    if (text.length > maxNoisePayload) {
      throw const NoiseException('A message is too long');
    }
    return _send.seal(_none, text);
  }

  Uint8List open(Uint8List sealed) => _receive.open(_none, sealed);
}

/// One handshake. Write and read the three messages in turn.
class NoiseHandshake {
  NoiseHandshake(
    this._sodium, {
    required this.initiator,
    required NoiseKeys keys,
    required Uint8List prologue,
    NoiseKeys? ephemeralForTests,
  }) : _static = keys,
       _ephemeral = ephemeralForTests ?? NoiseKeys.generate(_sodium) {
    final name = Uint8List.fromList(noiseName.codeUnits);
    _hash = name.length <= 32
        ? (Uint8List(32)..setAll(0, name))
        : _sha256(name);
    _chain = _hash;
    _mixHash(prologue);
  }

  final SodiumSumo _sodium;
  final bool initiator;
  final NoiseKeys _static;
  final NoiseKeys _ephemeral;
  final _cipher = _Cipher();
  late Uint8List _hash;
  late Uint8List _chain;
  Uint8List? _remoteStatic;
  Uint8List? _remoteEphemeral;
  int _step = 0;

  static Uint8List _sha256(List<int> bytes) =>
      Uint8List.fromList(hashes.sha256.convert(bytes).bytes);

  static Uint8List _hmac(Uint8List key, List<int> bytes) =>
      Uint8List.fromList(hashes.Hmac(hashes.sha256, key).convert(bytes).bytes);

  void _mixHash(Uint8List data) => _hash = _sha256([..._hash, ...data]);

  (Uint8List, Uint8List) _derive(Uint8List input) {
    final temporary = _hmac(_chain, input);
    final first = _hmac(temporary, const [1]);
    return (first, _hmac(temporary, [...first, 2]));
  }

  void _mixKey(Uint8List secret, Uint8List public) {
    final key = SecureKey.fromList(_sodium, secret);
    try {
      final shared = _sodium.crypto.scalarmult(n: key, p: public);
      final (chain, next) = _derive(shared.extractBytes());
      shared.dispose();
      _chain = chain;
      _cipher.start(next);
    } on SodiumException {
      throw const NoiseException('A key of the peer is not correct');
    } finally {
      key.dispose();
    }
  }

  Uint8List _sealAndHash(Uint8List text) {
    final sealed = _cipher.seal(_hash, text);
    _mixHash(sealed);
    return sealed;
  }

  Uint8List _openAndHash(Uint8List sealed) {
    final text = _cipher.open(_hash, sealed);
    _mixHash(sealed);
    return text;
  }

  void _turn({required bool write}) {
    if (_step > 2 || (_step.isEven == initiator) != write) {
      throw const NoiseException('A handshake message is out of order');
    }
  }

  Uint8List write(Uint8List payload) {
    _turn(write: true);
    final out = BytesBuilder();
    if (_step < 2) {
      out.add(_ephemeral.public);
      _mixHash(_ephemeral.public);
    }
    if (_step == 1) _mixKey(_ephemeral.secret, _remoteEphemeral!);
    if (_step > 0) {
      out.add(_sealAndHash(_static.public));
      _mixKey(_static.secret, _remoteEphemeral!);
    }
    out.add(_sealAndHash(payload));
    _step++;
    return out.toBytes();
  }

  Uint8List read(Uint8List message) {
    _turn(write: false);
    var at = 0;
    Uint8List take(int count) {
      if (message.length < at + count) {
        throw const NoiseException('A handshake message is too short');
      }
      return Uint8List.sublistView(message, at, at += count);
    }

    if (_step < 2) {
      _remoteEphemeral = Uint8List.fromList(take(_keyBytes));
      _mixHash(_remoteEphemeral!);
    }
    if (_step == 1) _mixKey(_ephemeral.secret, _remoteEphemeral!);
    if (_step > 0) {
      _remoteStatic = _openAndHash(take(_keyBytes + noiseTagBytes));
      _mixKey(_ephemeral.secret, _remoteStatic!);
    }
    final payload = _openAndHash(Uint8List.sublistView(message, at));
    _step++;
    return payload;
  }

  bool get isDone => _step == 3;

  /// The public key that the other side showed. It is null before that.
  Uint8List? get remotePublic => _remoteStatic;

  NoiseChannel finish() {
    if (!isDone) throw const NoiseException('The handshake is not complete');
    final (first, second) = _derive(Uint8List(0));
    final toResponder = _Cipher()..start(first);
    final toInitiator = _Cipher()..start(second);
    return NoiseChannel._(
      initiator ? toResponder : toInitiator,
      initiator ? toInitiator : toResponder,
      _remoteStatic!,
      _hash,
    );
  }
}
