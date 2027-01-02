import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:path/path.dart' as p;
import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';

/// A folder that the user selected. [address] opens it again after a restart.
typedef PickedFolder = ({String address, String name});

/// Lets the user select a folder outside the app.
Future<PickedFolder?> pickBackupFolder() async {
  if (Platform.isAndroid) {
    final folder = await SafUtil().pickDirectory(
      writePermission: true,
      persistablePermission: true,
    );
    return folder == null ? null : (address: folder.uri, name: folder.name);
  }
  if (Platform.isIOS) {
    final folder = await AppleFolderPlace.channel
        .invokeMapMethod<String, String>('pick');
    return folder == null
        ? null
        : (address: folder['bookmark']!, name: folder['name']!);
  }
  final path = await getDirectoryPath();
  return path == null ? null : (address: path, name: path);
}

/// Opens the folder from its saved address.
BackupPlace openBackupFolder(String address) => switch (address) {
  _ when Platform.isAndroid => AndroidFolderPlace(address),
  _ when Platform.isIOS => AppleFolderPlace(address),
  _ => FolderPlace(Directory(address)),
};

/// A folder on Android. The system gives an address and not a path.
class AndroidFolderPlace implements BackupPlace {
  AndroidFolderPlace(this.root);

  final String root;
  final _files = SafUtil();
  final _data = SafStream();

  Future<T> _checked<T>(Future<T> Function() work) async {
    try {
      return await work();
    } on PlatformException catch (error) {
      throw BackupPlaceException(
        error.message ?? 'The app cannot open the folder',
      );
    } on BackupPlaceException {
      rethrow;
    } on Exception catch (error) {
      // A read gives a Java fault. Its other lines are for a developer.
      throw BackupPlaceException('$error'.split('\n').first);
    }
  }

  Future<SafDocumentFile?> _find(String name) =>
      _files.child(root, name.split('/'));

  @override
  Future<List<String>> list(String folder) async => [
    for (final file in await _filesIn(folder)) file.name,
  ];

  @override
  Future<Map<String, int?>> lengths(String folder) async => {
    for (final file in await _filesIn(folder))
      if (!file.isDir) file.name: file.length < 0 ? null : file.length,
  };

  Future<List<SafDocumentFile>> _filesIn(String folder) => _checked(() async {
    if (!await _files.hasPersistedPermission(
      root,
      checkRead: true,
      checkWrite: true,
    )) {
      throw const BackupPlaceException();
    }
    final at = folder.isEmpty ? root : (await _find(folder))?.uri;
    if (at == null) return const [];
    return _files.list(at);
  });

  @override
  Future<Uint8List?> read(String name) => _checked(() async {
    final file = await _find(name);
    return file == null ? null : _data.readFileBytes(file.uri);
  });

  @override
  Future<void> write(String name, Uint8List bytes) => _checked(() async {
    final parts = name.split('/');
    final fileName = parts.removeLast();
    final folder = parts.isEmpty
        ? root
        : (await _files.mkdirp(root, parts)).uri;
    try {
      // A type that Android does not know keeps the name as it is.
      final part = await _data.writeFileBytes(
        folder,
        '$fileName.part',
        'application/octet-stream',
        bytes,
        overwrite: true,
      );
      final old = await _files.child(folder, [fileName]);
      if (old != null) await _files.delete(old.uri, false);
      await _files.rename(part.uri.toString(), false, fileName);
    } catch (_) {
      // A part only takes space. The first fault must stay the answer.
      try {
        final part = await _files.child(folder, ['$fileName.part']);
        if (part != null) await _files.delete(part.uri, false);
      } on PlatformException {
        // The folder is gone.
      }
      rethrow;
    }
  });

  @override
  Future<void> delete(String name) => _checked(() async {
    final file = await _find(name);
    if (file != null) await _files.delete(file.uri, file.isDir);
  });
}

/// A folder on iOS. The system asks for a bookmark to open it again.
class AppleFolderPlace implements BackupPlace {
  AppleFolderPlace(this.bookmark);

  static const channel = MethodChannel('kabinett/folder');
  final String bookmark;

  Future<T?> _call<T>(String method, [Map<String, Object?>? more]) async {
    try {
      return await channel.invokeMethod<T>(method, {
        'bookmark': bookmark,
        ...?more,
      });
    } on PlatformException catch (error) {
      throw BackupPlaceException(
        error.message ?? 'The app cannot open the folder',
      );
    }
  }

  @override
  Future<List<String>> list(String folder) async =>
      (await _call<List<Object?>>('list', {'path': folder}))!.cast<String>();

  @override
  Future<Map<String, int?>> lengths(String folder) async =>
      (await _call<Map<Object?, Object?>>('lengths', {
        'path': folder,
      }))!.cast<String, int?>();

  @override
  Future<Uint8List?> read(String name) => _call('read', {'path': name});

  @override
  Future<void> write(String name, Uint8List bytes) =>
      _call('write', {'path': name, 'bytes': bytes});

  @override
  Future<void> delete(String name) => _call('delete', {'path': name});
}

/// The place inside the app. It works also without a selected folder.
BackupPlace insidePlace(Directory support) =>
    FolderPlace(Directory(p.join(support.path, 'backups')));
