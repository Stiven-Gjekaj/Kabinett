import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:kabinett_core/kabinett_core.dart';

/// The keys of the user. They stay in the secure storage of the platform.
abstract interface class Secrets {
  Future<String?> read(String name);
  Future<void> write(String name, String? value);
}

class PlatformSecrets implements Secrets {
  // An app without an Apple certificate cannot use the newer keychain.
  final _storage = Platform.isMacOS
      ? const FlutterSecureStorage(
          mOptions: MacOsOptions(usesDataProtectionKeychain: false),
        )
      : const FlutterSecureStorage();

  @override
  Future<String?> read(String name) => _storage.read(key: name);

  @override
  Future<void> write(String name, String? value) => value == null
      ? _storage.delete(key: name)
      : _storage.write(key: name, value: value);
}

/// Keeps nothing on the disk. A test uses it.
class MemorySecrets implements Secrets {
  final values = <String, String>{};

  @override
  Future<String?> read(String name) async => values[name];

  @override
  Future<void> write(String name, String? value) async =>
      value == null ? values.remove(name) : values[name] = value;
}

/// The key of this device for the sync.
class SyncKeyBox implements KeyBox {
  SyncKeyBox(this.secrets);
  final Secrets secrets;

  @override
  Future<Uint8List?> read() async {
    final text = await secrets.read('sync-key');
    try {
      return text == null ? null : base64Decode(text);
    } on FormatException {
      // A damaged key is no key. The sync then makes a new one.
      return null;
    }
  }

  @override
  Future<void> write(Uint8List secret) =>
      secrets.write('sync-key', base64Encode(secret));
}

/// The name of a lookup key. The host is in it, so a type cannot send the key
/// to a different host.
String lookupKeyName(String host) => 'lookup-key:$host';
const aiKeyName = 'ai-key';
