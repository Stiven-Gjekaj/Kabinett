import 'dart:io';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:test/test.dart';

void main() {
  late Directory folder;
  late String part;
  setUp(() {
    folder = Directory.systemTemp.createTempSync('kabinett');
    part = '${folder.path}/file.part';
  });
  tearDown(() => folder.deleteSync(recursive: true));

  test('A job that stops leaves no part', () async {
    final cancel = Cancel();
    await expectLater(
      runJob(
        _writeForever(part),
        cancel: cancel,
        onProgress: (_) => cancel.stop(),
        parts: [part, '$part.closed'],
      ),
      throwsA(isA<CancelledException>()),
    );
    expect(folder.listSync(), isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(folder.listSync(), isEmpty);
  });

  test('A job that stops closes its files', () async {
    final cancel = Cancel();
    await expectLater(
      runJob(
        _writeForever(part),
        cancel: cancel,
        onProgress: (_) => cancel.stop(),
      ),
      throwsA(isA<CancelledException>()),
    );
    expect(File('$part.closed').existsSync(), isTrue);
  });

  test('A job that gives no report stops too', () async {
    final cancel = Cancel();
    final job = runJob(_turnForever, cancel: cancel);
    cancel.stop();
    await expectLater(job, throwsA(isA<CancelledException>()));
  });

  test('A job that fails leaves no part', () async {
    await expectLater(
      runJob(_writeAndFail(part), parts: [part]),
      throwsA(isA<FormatException>()),
    );
    expect(folder.listSync(), isEmpty);
  });

  test('A job that ends well keeps its files', () async {
    await runJob(_write(part), parts: [part]);
    expect(File(part).readAsStringSync(), 'x');
  });
}

void Function(Report) _write(String part) =>
    (_) => File(part).writeAsStringSync('x');

void Function(Report) _writeAndFail(String part) => (_) {
  File(part).writeAsStringSync('x');
  throw const FormatException('fault');
};

void Function(Report) _writeForever(String part) => (report) {
  final file = File(part).openSync(mode: FileMode.write);
  try {
    while (true) {
      file.writeStringSync('x');
      report(0.5);
    }
  } finally {
    file.closeSync();
    File('$part.closed').createSync();
  }
};

void _turnForever(Report report) {
  for (var i = 0; ; i++) {
    if (i < 0) return;
  }
}
