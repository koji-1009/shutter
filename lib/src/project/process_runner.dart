import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../interrupted.dart';

/// Seam over running a process, so commands can be tested without a
/// Flutter SDK on the machine. [onStdoutLine] receives each line of
/// stdout as the process writes it.
typedef ProcessRunner = Future<ProcessResult> Function(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
  void Function(String line)? onStdoutLine,
});

/// [runProcess], forwarding [signals].
ProcessRunner forwarding(List<Stream<ProcessSignal>> signals) =>
    (executable, arguments, {workingDirectory, onStdoutLine}) => runProcess(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      onStdoutLine: onStdoutLine,
      signals: signals,
    );

/// Runs [executable] to its exit, collecting stdout as lines and stderr
/// as it is.
///
/// Each of [signals] stops the process, which would otherwise outlive
/// this one; once it has exited, whatever its exit code, throws
/// [Interrupted], without waiting for processes it started that still
/// hold its output open.
Future<ProcessResult> runProcess(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
  void Function(String line)? onStdoutLine,
  List<Stream<ProcessSignal>> signals = const [],
}) {
  Process? running;
  // Sent before the process had started.
  ProcessSignal? early;
  final stopped = Completer<void>();
  return interruptible(
    signals,
    () async {
      final process = running = await Process.start(
        executable,
        arguments,
        workingDirectory: workingDirectory,
        runInShell: Platform.isWindows,
      );
      if (early case final signal?) stopProcess(process, signal);
      final end = stopped.future.then((_) => process.exitCode);
      final stderr = _until(
        end,
        process.stderr,
      ).transform(systemEncoding.decoder).join();
      final stdout = StringBuffer();
      await _until(end, process.stdout)
          .transform(systemEncoding.decoder)
          .transform(const LineSplitter())
          .forEach((line) {
            stdout.writeln(line);
            onStdoutLine?.call(line);
          });
      return ProcessResult(
        process.pid,
        await process.exitCode,
        '$stdout',
        await stderr,
      );
    },
    stop: (signal) {
      if (!stopped.isCompleted) stopped.complete();
      if (running case final process?) {
        stopProcess(process, signal);
      } else {
        early = signal;
      }
    },
  );
}

/// [source], closed when [end] completes if it has not ended by then.
Stream<List<int>> _until(Future<void> end, Stream<List<int>> source) {
  final controller = StreamController<List<int>>();
  final subscription = source.listen(
    controller.add,
    onError: controller.addError,
    onDone: controller.close,
  );
  controller.onCancel = subscription.cancel;
  unawaited(
    end.then((_) async {
      await subscription.cancel();
      await controller.close();
    }),
  );
  return controller.stream;
}

/// Passes [signal] on to [process].
///
/// On Windows, ends it with every process it started: [runProcess] runs a
/// shell there, which killing alone would leave `flutter` running, and a
/// Ctrl+C does not reach either, since Dart starts them without this
/// process's console.
void stopProcess(
  Process process,
  ProcessSignal signal, {
  bool? isWindows,
  void Function(String executable, List<String> arguments) run =
      Process.runSync,
}) {
  if (isWindows ?? Platform.isWindows) {
    run('taskkill', ['/PID', '${process.pid}', '/T', '/F']);
  } else {
    process.kill(signal);
  }
}
