import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:image/image.dart' as img;
import 'package:kabinett_core/kabinett_core.dart';

/// A place in the photo that holds one line of text.
typedef TextBox = ({int left, int top, int right, int bottom});

/// Reads text with the PP-OCRv5 models, for the systems that have no engine
/// of their own. The models are in the app, so it works offline.
class OcrEngine {
  static const _folder = 'assets/ocr';
  static const _lineHeight = 48;
  static const _maxLines = 60;

  Future<(OrtSession, OrtSession, List<String>)>? _loaded;

  Future<(OrtSession, OrtSession, List<String>)> _load() async {
    final engine = OnnxRuntime();
    return (
      await engine.createSessionFromAsset('$_folder/det.onnx'),
      await engine.createSessionFromAsset('$_folder/rec.onnx'),
      // Number 0 means no letter, and the last number is a space.
      [
        '',
        ...(await rootBundle.loadString('$_folder/letters.txt')).split('\n'),
        ' ',
      ],
    );
  }

  Future<List<String>> read(Uint8List photo) async {
    final (find, recognize, letters) = await (_loaded ??= _load());
    final picture = await runJob(_openJob(photo));
    if (picture == null) return const [];
    final map = await _run(find, picture.data, [
      1, 3, picture.height, picture.width, //
    ]);
    final boxes = await runJob(
      _boxesJob(map.data, picture.width, picture.height),
    );
    boxes.sort((a, b) => (b.bottom - b.top).compareTo(a.bottom - a.top));
    final out = <String>[];
    for (final box in boxes.take(_maxLines)) {
      final line = lineInput(picture.data, picture.width, picture.height, box);
      final result = await _run(recognize, line.data, [
        1, 3, _lineHeight, line.width, //
      ]);
      final (text, score) = decodeLine(result.data, result.shape.last, letters);
      if (score > 0.6 && text.trim().isNotEmpty) out.add(text.trim());
    }
    return out;
  }

  Future<({Float32List data, List<int> shape})> _run(
    OrtSession session,
    Float32List data,
    List<int> shape,
  ) async {
    final input = await OrtValue.fromList(data, shape);
    final outputs = await session.run({session.inputNames.first: input});
    final first = outputs.values.first;
    final values = await first.asFlattenedList();
    final result = (
      data: values is Float32List
          ? values
          : Float32List.fromList([
              for (final v in values) (v as num).toDouble(),
            ]),
      shape: first.shape,
    );
    await input.dispose();
    for (final each in outputs.values) {
      await each.dispose();
    }
    return result;
  }

  static ({Float32List data, int width, int height})? Function(Report) _openJob(
    Uint8List photo,
  ) => (_) {
    final image = img.decodeImage(photo);
    return image == null ? null : photoInput(img.bakeOrientation(image));
  };

  static List<TextBox> Function(Report) _boxesJob(
    Float32List map,
    int width,
    int height,
  ) =>
      (_) => findBoxes(map, width, height);
}

const _mean = [0.485, 0.456, 0.406];
const _spread = [0.229, 0.224, 0.225];

/// Makes the numbers for the model that finds text: blue, green, then red.
({Float32List data, int width, int height}) photoInput(img.Image photo) {
  const longest = 960;
  final scale = min(1.0, longest / max(photo.width, photo.height));
  // The model needs sides that are a multiple of 32.
  int side(int length) => max(32, (length * scale / 32).round() * 32);
  final width = side(photo.width);
  final height = side(photo.height);
  final small = img.copyResize(
    photo,
    width: width,
    height: height,
    interpolation: img.Interpolation.linear,
  );
  final data = Float32List(3 * width * height);
  final size = width * height;
  var i = 0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++, i++) {
      final pixel = small.getPixel(x, y);
      data[i] = (pixel.b / 255 - _mean[0]) / _spread[0];
      data[size + i] = (pixel.g / 255 - _mean[1]) / _spread[1];
      data[2 * size + i] = (pixel.r / 255 - _mean[2]) / _spread[2];
    }
  }
  return (data: data, width: width, height: height);
}

/// Finds each group of points where the model sees text.
List<TextBox> findBoxes(Float32List map, int width, int height) {
  final seen = Uint8List(width * height);
  final boxes = <TextBox>[];
  final open = <int>[];
  for (var start = 0; start < width * height; start++) {
    if (seen[start] != 0 || map[start] <= 0.3) continue;
    var left = width;
    var right = 0;
    var top = height;
    var bottom = 0;
    var count = 0;
    var sum = 0.0;
    seen[start] = 1;
    open.add(start);
    while (open.isNotEmpty) {
      final at = open.removeLast();
      final x = at % width;
      final y = at ~/ width;
      left = min(left, x);
      right = max(right, x);
      top = min(top, y);
      bottom = max(bottom, y);
      count++;
      sum += map[at];
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nx = x + dx;
        final ny = y + dy;
        if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
        final next = ny * width + nx;
        if (seen[next] == 0 && map[next] > 0.3) {
          seen[next] = 1;
          open.add(next);
        }
      }
    }
    final w = right - left + 1;
    final h = bottom - top + 1;
    if (count < 12 || h < 3 || sum / count < 0.6) continue;
    // The model marks the middle of a line, so the box must grow.
    final grow = (w * h * 1.5 / (2 * (w + h))).ceil();
    boxes.add((
      left: max(0, left - grow),
      top: max(0, top - grow),
      right: min(width - 1, right + grow),
      bottom: min(height - 1, bottom + grow),
    ));
  }
  return boxes;
}

/// Cuts one line out of the photo and scales it for the model that reads it.
({Float32List data, int width}) lineInput(
  Float32List photo,
  int photoWidth,
  int photoHeight,
  TextBox box,
) {
  const height = 48;
  final w = box.right - box.left + 1;
  final h = box.bottom - box.top + 1;
  final width = (w * height / h).ceil().clamp(48, 2000);
  final data = Float32List(3 * width * height);
  final size = photoWidth * photoHeight;
  for (var channel = 0; channel < 3; channel++) {
    double at(int x, int y) =>
        ((photo[channel * size + y * photoWidth + x] * _spread[channel] +
                _mean[channel]) -
            0.5) /
        0.5;
    for (var y = 0; y < height; y++) {
      final fromY = box.top + (y + 0.5) * h / height - 0.5;
      final y0 = fromY.floor().clamp(box.top, box.bottom);
      final y1 = min(y0 + 1, box.bottom);
      final partY = (fromY - y0).clamp(0.0, 1.0);
      for (var x = 0; x < width; x++) {
        final fromX = box.left + (x + 0.5) * w / width - 0.5;
        final x0 = fromX.floor().clamp(box.left, box.right);
        final x1 = min(x0 + 1, box.right);
        final partX = (fromX - x0).clamp(0.0, 1.0);
        final top = at(x0, y0) * (1 - partX) + at(x1, y0) * partX;
        final low = at(x0, y1) * (1 - partX) + at(x1, y1) * partX;
        data[(channel * height + y) * width + x] =
            top * (1 - partY) + low * partY;
      }
    }
  }
  return (data: data, width: width);
}

/// Turns the answer of the model into text, with a score from 0 to 1.
(String, double) decodeLine(
  Float32List data,
  int classes,
  List<String> letters,
) {
  final out = StringBuffer();
  var before = 0;
  var sum = 0.0;
  var count = 0;
  for (var step = 0; step < data.length ~/ classes; step++) {
    var best = 0;
    for (var i = 1; i < classes; i++) {
      if (data[step * classes + i] > data[step * classes + best]) best = i;
    }
    if (best != 0 && best != before && best < letters.length) {
      out.write(letters[best]);
      sum += data[step * classes + best];
      count++;
    }
    before = best;
  }
  return (out.toString(), count == 0 ? 0 : sum / count);
}
