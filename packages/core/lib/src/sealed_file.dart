import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:sodium/sodium_sumo.dart';

import 'reader.dart';

/// A file that a password protects.
///
/// Argon2id makes the key from the password, and `secretstream` of libsodium
/// encrypts the file in parts. The head of the file is: the mark, the version,
/// the work of Argon2id, the salt, and then the encrypted stream.
const _mark = [0x4b, 0x41, 0x42, 0x49, 0x4e, 0x45, 0x54, 0x31];
const _partSize = 64 * 1024;

/// The most memory that a file can ask for. A file comes from a stranger.
const _maxMemory = 1 << 30;

/// The password is wrong, or the file is damaged.
class WrongPasswordException implements Exception {
  const WrongPasswordException();

  @override
  String toString() => 'The password is wrong, or the file is damaged';
}

Future<bool> isSealedFile(File file) async {
  final head = await file.openRead(0, _mark.length).expand((b) => b).toList();
  return const _BytesEqual()(head, _mark);
}

class _BytesEqual {
  const _BytesEqual();
  bool call(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

SecureKey _key(
  SodiumSumo sodium,
  String password,
  Uint8List salt,
  int operations,
  int memory,
) => sodium.crypto.pwhash.callStr(
  outLen: sodium.crypto.secretStream.keyBytes,
  password: password,
  salt: salt,
  opsLimit: operations,
  memLimit: memory,
);

Future<void> sealFile(
  SodiumSumo sodium,
  File input,
  File output,
  String password,
) async {
  final pwhash = sodium.crypto.pwhash;
  final salt = sodium.randombytes.buf(pwhash.saltBytes);
  final operations = pwhash.opsLimitModerate;
  final memory = pwhash.memLimitModerate;
  final key = _key(sodium, password, salt, operations, memory);
  final sink = output.openWrite();
  try {
    final numbers = ByteData(8)
      ..setUint32(0, operations)
      ..setUint32(4, memory);
    sink
      ..add(_mark)
      ..add(numbers.buffer.asUint8List())
      ..add(salt);
    await sink.addStream(
      sodium.crypto.secretStream.pushChunked(
        messageStream: input.openRead(),
        key: key,
        chunkSize: _partSize,
      ),
    );
  } finally {
    await sink.close();
    key.dispose();
  }
}

Future<void> openSealedFile(
  SodiumSumo sodium,
  File input,
  File output,
  String password,
) async {
  final pwhash = sodium.crypto.pwhash;
  final headLength = _mark.length + 8 + pwhash.saltBytes;
  final head = Uint8List.fromList(
    await input.openRead(0, headLength).expand((b) => b).toList(),
  );
  if (head.length != headLength) throw const WrongPasswordException();
  final numbers = ByteData.sublistView(head, _mark.length);
  final operations = numbers.getUint32(0);
  final memory = numbers.getUint32(4);
  if (operations < 1 || operations > 10 || memory > _maxMemory) {
    throw const InvalidFileException('The file asks for too much memory');
  }
  final key = _key(
    sodium,
    password,
    Uint8List.sublistView(head, _mark.length + 8),
    operations,
    memory,
  );
  // Each part goes to the file only after libsodium accepts it. The caller
  // gets the file only after the last part.
  final out = await output.open(mode: FileMode.write);
  var done = false;
  try {
    final parts = sodium.crypto.secretStream.pullChunked(
      cipherStream: input.openRead(headLength),
      key: key,
      chunkSize: _partSize,
    );
    await for (final part in parts) {
      await out.writeFrom(part);
    }
    done = true;
  } on SodiumException {
    throw const WrongPasswordException();
  } on StreamClosedEarlyException {
    throw const WrongPasswordException();
  } finally {
    await out.close();
    key.dispose();
    if (!done && output.existsSync()) await output.delete();
  }
}
