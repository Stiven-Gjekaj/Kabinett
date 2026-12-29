import 'dart:io';

import 'package:flutter/services.dart';

import 'ocr_engine.dart';

/// Reads the visible text of a photo on the device. It sends nothing.
class TextReader {
  static const _apple = MethodChannel('kabinett/text');
  static final _bundled = OcrEngine();

  /// Gives the lines, with the largest text first.
  static Future<List<String>> read(Uint8List photo) async {
    if (Platform.isMacOS || Platform.isIOS) {
      final lines = await _apple.invokeListMethod<String>('read', photo);
      return lines ?? const [];
    }
    return _bundled.read(photo);
  }
}
