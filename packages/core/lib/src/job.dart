import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

/// The user stopped a long job.
class CancelledException implements Exception {
  const CancelledException();

  @override
  String toString() => 'The user stopped this';
}

/// Lets a screen stop a long job.
class Cancel {
  final _stopped = Completer<void>();

  bool get isStopped => _stopped.isCompleted;
  Future<void> get stopped => _stopped.future;

  void stop() {
    if (!isStopped) _stopped.complete();
  }

  void check() {
    if (isStopped) throw const CancelledException();
  }
}

/// Reports the part of a job that is complete, from 0 to 1.
typedef Report = void Function(double part);

void _ignore(double part) {}

/// Runs [work] in its own isolate, so that the screen stays free.
///
/// [work] must not hold on to an object that an isolate cannot send. Make the
/// closure in a static function that gets only plain values.
///
/// After a stop, the next report of [work] throws, so that its `finally` blocks
/// close the files. Windows does not delete a file that is open. A job that
/// gives no report in time ends at once, and its `finally` blocks do not run.
///
/// This function deletes the [parts], the files of a job that did not finish.
Future<T> runJob<T>(
  FutureOr<T> Function(Report report) work, {
  Report? onProgress,
  Cancel? cancel,
  List<String> parts = const [],
}) async {
  cancel?.check();
  final port = ReceivePort();
  final result = Completer<T>();
  // A busy isolate reads no messages, but it can read this memory.
  final stop = calloc<Uint8>();
  final Isolate isolate;
  try {
    isolate = await Isolate.spawn(
      _run<T>,
      (work, port.sendPort, stop.address),
      errorsAreFatal: true,
      onExit: port.sendPort,
    );
  } catch (_) {
    port.close();
    calloc.free(stop);
    rethrow;
  }
  final report = onProgress ?? _ignore;
  Timer? longest;
  var mayRun = false;
  final events = port.listen((message) {
    switch (message) {
      case final double part:
        report(part);
      case (:final T value):
        if (result.isCompleted) break;
        if (cancel?.isStopped ?? false) {
          result.completeError(const CancelledException());
        } else {
          result.complete(value);
        }
      case (:final Object error, :final String trace):
        if (!result.isCompleted) {
          result.completeError(error, StackTrace.fromString(trace));
        }
      case null:
        if (!result.isCompleted) {
          result.completeError(
            cancel?.isStopped ?? false
                ? const CancelledException()
                : StateError('The job stopped without a result'),
          );
        }
    }
  });
  unawaited(
    cancel?.stopped.then((_) {
      if (result.isCompleted) return;
      stop.value = 1;
      longest = Timer(const Duration(seconds: 1), () {
        isolate.kill(priority: Isolate.immediate);
        // The job can still write until it is gone. A long call into the system
        // can hold it, and the user does not wait for that.
        longest = Timer(const Duration(seconds: 1), () {
          if (result.isCompleted) return;
          mayRun = true;
          result.completeError(const CancelledException());
        });
      });
    }),
  );
  try {
    return await result.future;
  } catch (_) {
    for (final part in parts) {
      await deleteIfFree(File(part));
    }
    rethrow;
  } finally {
    longest?.cancel();
    await events.cancel();
    port.close();
    // A job that still runs can read this memory.
    if (!mayRun) calloc.free(stop);
  }
}

/// Deletes a file or a folder of a job.
///
/// Windows refuses this while a stopped job holds the file. The next start of
/// the app empties the folder of the jobs.
Future<void> deleteIfFree(FileSystemEntity each) async {
  try {
    if (each.existsSync()) await each.delete(recursive: true);
  } on FileSystemException {
    // It stays until the next start.
  }
}

Future<void> _run<T>(
  (FutureOr<T> Function(Report report) work, SendPort port, int stop) start,
) async {
  final (work, port, address) = start;
  final stop = Pointer<Uint8>.fromAddress(address);
  final clock = Stopwatch()..start();
  try {
    final value = await work((part) {
      if (stop.value != 0) throw const CancelledException();
      // A screen does not need more than 20 reports in a second.
      if (clock.elapsedMilliseconds < 50 && part < 1) return;
      clock.reset();
      port.send(part);
    });
    Isolate.exit(port, (value: value));
  } catch (error, trace) {
    try {
      port.send((error: error, trace: '$trace'));
    } catch (_) {
      port.send((error: StateError('$error') as Object, trace: '$trace'));
    }
  }
}
