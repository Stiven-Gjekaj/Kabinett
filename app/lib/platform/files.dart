import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kabinett_core/kabinett_core.dart' show newId;
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

/// True on a phone or a tablet.
final isPhone = Platform.isIOS || Platform.isAndroid;

/// Lets the user open a file. Android knows no Kabinett file, so it shows all
/// files.
Future<File?> pickFile({List<String> extensions = const []}) async {
  final file = await openFile(
    acceptedTypeGroups: [
      if (extensions.isNotEmpty && !isPhone)
        XTypeGroup(label: extensions.join(', '), extensions: extensions),
    ],
  );
  return file == null ? null : File(file.path);
}

/// Saves a finished file where the user wants it.
///
/// On a phone the share sheet opens, because it can also save. Gives false if
/// the user stops.
Future<bool> handOver(File file, {required String name}) async {
  if (isPhone) {
    final folder = await file.parent.createTemp('share-');
    try {
      final named = await file.copy(p.join(folder.path, name));
      final result = await SharePlus.instance.share(
        ShareParams(files: [XFile(named.path)]),
      );
      return result.status != ShareResultStatus.dismissed;
    } finally {
      await folder.delete(recursive: true);
    }
  }
  final extension = p.extension(name).replaceFirst('.', '');
  final place = await getSaveLocation(
    suggestedName: name,
    acceptedTypeGroups: [
      XTypeGroup(label: extension.toUpperCase(), extensions: [extension]),
    ],
  );
  if (place == null) return false;
  await file.copy(place.path);
  return true;
}

/// The same as [handOver], for text that is not in a file yet.
Future<bool> handOverText(
  String text, {
  required String name,
  required Directory work,
}) async {
  final file = File(p.join(work.path, newId()));
  await file.writeAsString(text, flush: true);
  try {
    return await handOver(file, name: name);
  } finally {
    if (file.existsSync()) await file.delete();
  }
}

/// Shares text, for example a wishlist.
Future<void> shareText(String text) =>
    SharePlus.instance.share(ShareParams(text: text));

/// Lets the user select photos that exist.
Future<List<Uint8List>> pickPhotos() async {
  if (isPhone) {
    // The quality makes iOS give a JPEG and not a HEIC file.
    final files = await ImagePicker().pickMultiImage(
      imageQuality: 95,
      requestFullMetadata: false,
    );
    return [for (final file in files) await file.readAsBytes()];
  }
  final files = await openFiles(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'Photos',
        extensions: ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'tif', 'tiff'],
      ),
    ],
  );
  return [for (final file in files) await file.readAsBytes()];
}

/// Takes a photo with the camera app of a phone.
Future<Uint8List?> takePhotoOnPhone() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.camera,
    imageQuality: 95,
    requestFullMetadata: false,
  );
  return file?.readAsBytes();
}
