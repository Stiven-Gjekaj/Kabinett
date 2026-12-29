import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import 'job.dart';
import 'reader.dart';
import 'store.dart';

const maxSmallBytes = 1024 * 1024;
const maxPhotoBytes = 30 * 1024 * 1024;

/// The longest side of a saved photo and of a thumbnail.
const photoSide = 2560;
const thumbnailSide = 480;
const _maxPixels = 120 * 1000 * 1000;

String photoHash(List<int> bytes) => '${sha256.convert(bytes)}';

/// The photos of the app. The name of each file is the hash of its content.
class PhotoFolder {
  PhotoFolder(this.root);

  final Directory root;

  Directory get _full => Directory(p.join(root.path, 'full'));
  Directory get _small => Directory(p.join(root.path, 'small'));

  static String _check(String hash) {
    if (!isPhotoHash(hash)) throw ArgumentError.value(hash, 'hash');
    return hash;
  }

  File file(String hash) => File(p.join(_full.path, '${_check(hash)}.jpg'));
  File thumbnail(String hash) =>
      File(p.join(_small.path, '${_check(hash)}.jpg'));

  bool has(String hash) => file(hash).existsSync();

  /// Saves a picture of the user, and gives its hash.
  ///
  /// The saved photo has no camera data and no location.
  Future<String> add(Uint8List picture) async {
    await prepare();
    final clean = await runJob(_cleanJob(picture));
    final hash = photoHash(clean);
    await _write(file(hash), clean);
    await makeThumbnail(hash);
    return hash;
  }

  static Uint8List Function(Report) _cleanJob(Uint8List picture) =>
      (_) => cleanPhoto(picture);

  /// Saves a photo that another device or a file sent. Checks its hash.
  Future<void> addExact(String hash, Uint8List bytes) async {
    if (photoHash(bytes) != _check(hash)) {
      throw const InvalidFileException('A photo is damaged');
    }
    await prepare();
    await _write(file(hash), bytes);
  }

  /// Saves the small picture that another device sent.
  Future<void> addSmall(String hash, Uint8List bytes) async {
    final to = thumbnail(hash);
    if (bytes.length > maxSmallBytes) {
      throw const InvalidFileException('A small picture is too large');
    }
    final info = img.JpegDecoder().startDecode(bytes);
    if (info == null ||
        info.width > thumbnailSide ||
        info.height > thumbnailSide) {
      throw const InvalidFileException('A small picture is not correct');
    }
    await prepare();
    await _write(to, bytes);
  }

  /// The place for a photo that did not arrive in full.
  File incoming(String hash) =>
      File(p.join(root.path, 'incoming', '${_check(hash)}.part'));

  /// Moves a complete file into the folder. The caller checked the hash.
  Future<void> take(String hash, File from) async {
    await prepare();
    final to = file(hash);
    if (to.existsSync()) return;
    try {
      await from.rename(to.path);
    } on FileSystemException {
      // The two folders are on different disks.
      await _write(to, await from.readAsBytes());
    }
  }

  Future<void> prepare() async {
    await _full.create(recursive: true);
    await _small.create(recursive: true);
  }

  // A file gets its name only when it is complete.
  static Future<void> _write(File to, Uint8List bytes) async {
    if (to.existsSync()) return;
    final part = File('${to.path}.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(to.path);
  }

  /// Makes the small picture for the lists. Gives null if there is no photo,
  /// or if the file is not a picture.
  Future<File?> makeThumbnail(String hash) async {
    final to = thumbnail(hash);
    if (to.existsSync()) return to;
    final from = file(hash);
    if (!from.existsSync()) return null;
    await prepare();
    final bytes = await runJob(_smallJob(from.path));
    if (bytes == null) return null;
    await _write(to, bytes);
    return to;
  }

  static Uint8List? Function(Report) _smallJob(String path) => (_) {
    try {
      return _shrink(File(path).readAsBytesSync(), thumbnailSide, 82);
    } on InvalidFileException {
      return null;
    }
  };

  Future<Set<String>> all() async {
    if (!_full.existsSync()) return {};
    return {
      await for (final each in _full.list())
        if (each is File && isPhotoHash(p.basenameWithoutExtension(each.path)))
          p.basenameWithoutExtension(each.path),
    };
  }

  Future<void> remove(Iterable<String> hashes) async {
    for (final hash in hashes) {
      for (final each in [file(hash), thumbnail(hash)]) {
        if (each.existsSync()) await each.delete();
      }
    }
  }

  /// Removes each photo that no record uses, and each part of a file.
  Future<void> removeUnused(Store store) async {
    final used = {
      for (final row
          in await store.db.customSelect('SELECT hash FROM photos').get())
        row.read<String>('hash'),
    };
    await remove((await all()).difference(used));
    final waiting = Directory(p.join(root.path, 'incoming'));
    if (waiting.existsSync()) {
      await for (final each in waiting.list()) {
        if (!used.contains(p.basenameWithoutExtension(each.path))) {
          await each.delete();
        }
      }
    }
    if (!_full.existsSync()) return;
    await for (final each in _full.list()) {
      if (each is File && each.path.endsWith('.part')) await each.delete();
    }
  }
}

/// Makes a JPEG with no data about the camera or the place.
Uint8List cleanPhoto(Uint8List picture) => _shrink(picture, photoSide, 88);

Uint8List _shrink(Uint8List bytes, int side, int quality) {
  if (bytes.length > maxPhotoBytes) {
    throw const InvalidFileException('The picture is too large');
  }
  img.Image? image;
  try {
    final decoder = img.findDecoderForData(bytes);
    final info = decoder?.startDecode(bytes);
    if (info == null) {
      throw const InvalidFileException('The app cannot read this picture');
    }
    if (info.width * info.height > _maxPixels) {
      throw const InvalidFileException('The picture has too many pixels');
    }
    image = decoder!.decodeFrame(0);
  } on InvalidFileException {
    rethrow;
  } catch (_) {
    // The decoder can fail in many ways on a damaged file.
    image = null;
  }
  if (image == null) {
    throw const InvalidFileException('The app cannot read this picture');
  }
  var out = img.bakeOrientation(image);
  if (out.width > side || out.height > side) {
    out = out.width >= out.height
        ? img.copyResize(
            out,
            width: side,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            out,
            height: side,
            interpolation: img.Interpolation.average,
          );
  }
  if (out.hasAlpha) {
    final white = img.Image(width: out.width, height: out.height)
      ..clear(img.ColorRgb8(255, 255, 255));
    out = img.compositeImage(white, out);
  }
  out
    ..exif = img.ExifData()
    ..iccProfile = null
    ..textData = null;
  return img.encodeJpg(out, quality: quality);
}
