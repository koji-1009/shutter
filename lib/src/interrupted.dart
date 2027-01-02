import 'dart:async';
import 'dart:io';

/// Work was stopped by [signal], which this process was sent.
class const Interrupted(final ProcessSignal signal) implements Exception {
  /// What a shell reports for a process the signal ended: 130 for
  /// `SIGINT`, 143 for `SIGTERM`.
  int get exitCode => 128 + signal.signalNumber;

  @override
  String toString() => 'interrupted by $signal';
}

/// The signals that ask this process to end. Windows has no `SIGTERM` to
/// watch.
List<Stream<ProcessSignal>> terminationSignals({bool? isWindows}) => [
  ProcessSignal.sigint.watch(),
  if (!(isWindows ?? Platform.isWindows)) ProcessSignal.sigterm.watch(),
];

/// Runs [body], telling [stop] of each of [signals] meanwhile, which has
/// [body] end early. Once it has ended after one, with a value or an
/// error, throws [Interrupted], so that its callers clean up.
Future<T> interruptible<T>(
  List<Stream<ProcessSignal>> signals,
  Future<T> Function() body, {
  required void Function(ProcessSignal signal) stop,
}) async {
  ProcessSignal? received;
  final subscriptions = [
    for (final stream in signals)
      stream.listen((signal) {
        received ??= signal;
        stop(signal);
      }),
  ];
  try {
    // A signal sent during the body's last synchronous work is delivered
    // only once the event loop gets a turn.
    final value = await body().whenComplete(
      () => Future<void>.delayed(Duration.zero),
    );
    if (received == null) return value;
  } on Object {
    if (received == null) rethrow;
  } finally {
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
  }
  throw Interrupted(received!);
}
