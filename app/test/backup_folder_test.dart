import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/platform/backup_folder.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:saf_stream/saf_stream_platform_interface.dart';
import 'package:saf_util/saf_util_platform_interface.dart';

/// Android throws a Java fault and not a PlatformException when a file does
/// not open.
class _JavaFault implements Exception {}

/// A folder that lists each file.
class _Files extends SafUtilPlatform {
  @override
  Future<SafDocumentFile?> child(String uri, List<String> names) async =>
      SafDocumentFile(
        uri: '$uri/${names.join('/')}',
        name: names.last,
        isDir: false,
        length: 3,
        lastModified: 0,
      );
}

/// The files of a cloud folder while the device is offline.
class _Offline extends SafStreamPlatform {
  @override
  Future<Uint8List> readFileBytes(String uri, {int? start, int? count}) =>
      throw _JavaFault();
}

void main() {
  test('a file on Android that does not open is a fault of the folder', () {
    final files = SafUtilPlatform.instance;
    final data = SafStreamPlatform.instance;
    addTearDown(() {
      SafUtilPlatform.instance = files;
      SafStreamPlatform.instance = data;
    });
    SafUtilPlatform.instance = _Files();
    SafStreamPlatform.instance = _Offline();
    // The list of the backups and the restore continue only after this fault.
    expect(
      AndroidFolderPlace('content://folder').read('photos/a.jpg'),
      throwsA(isA<BackupPlaceException>()),
    );
  });
}
