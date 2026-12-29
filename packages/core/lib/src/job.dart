import 'dart:async';
import 'dart:isolate';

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
Future<T> runJob<T>(
  FutureOr<T> Function(Report report) work, {
  Report? onProgress,
  Cancel? cancel,
}) async {
  cancel?.check();
  final port = ReceivePort();
  final result = Completer<T>();
  final isolate = await Isolate.spawn(
    _run<T>,
    (work, port.sendPort),
    errorsAreFatal: true,
    onExit: port.sendPort,
  );
  final report = onProgress ?? _ignore;
  final events = port.listen((message) {
    switch (message) {
      case final double part:
        report(part);
      case (:final T value):
        if (!result.isCompleted) result.complete(value);
      case (:final Object error, :final String trace):
        if (!result.isCompleted) {
          result.completeError(error, StackTrace.fromString(trace));
        }
      case null:
        if (!result.isCompleted) {
          result.completeError(StateError('The job stopped without a result'));
        }
    }
  });
  unawaited(
    cancel?.stopped.then((_) {
      if (result.isCompleted) return;
      isolate.kill(priority: Isolate.immediate);
      result.completeError(const CancelledException());
    }),
  );
  try {
    return await result.future;
  } finally {
    await events.cancel();
    port.close();
  }
}

Future<void> _run<T>(
  (FutureOr<T> Function(Report report) work, SendPort port) start,
) async {
  final (work, port) = start;
  final clock = Stopwatch()..start();
  try {
    final value = await work((part) {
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
