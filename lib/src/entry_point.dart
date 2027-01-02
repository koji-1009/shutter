import 'dart:async';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:io/io.dart' show ExitCode;
import 'package:stack_trace/stack_trace.dart';

import 'cli/io_sinks.dart';
import 'cli/runner.dart';
import 'context.dart';
import 'interrupted.dart';
import 'shutter_exception.dart';

/// Process entrypoint. Wraps the [CommandRunner] in a guarded zone so
/// uncaught errors surface a deterministic, sysexits-aligned exit code
/// rather than crashing the VM:
///
/// - [ShutterException]         → its own code (`78 EX_CONFIG` by default)
/// - `UsageException` (bad CLI) → `64 EX_USAGE`
/// - [Interrupted]              → 128 + the signal's number
/// - any other uncaught error   → `70 EX_SOFTWARE`
Future<void> runApp(List<String> arguments) async {
  await runZonedGuarded(
    () async {
      exitCode = await runShutter(
        arguments,
        ShutterContext(signals: terminationSignals()),
      );
    },
    (error, stack) =>
        handleUncaughtZoneError(error, stack, verbose: isVerbose(arguments)),
  );
}

/// Whether [arguments] give `--verbose`, as the commands parse them.
bool isVerbose(List<String> arguments) {
  // Parsing reads nothing of the context, whose default working directory
  // may be what failed.
  final runner = buildCommandRunner(ShutterContext(workingDirectory: ''));
  try {
    return runner.parse(arguments).flag('verbose');
  } on UsageException {
    return false;
  }
}

/// Runs one CLI invocation against [context] and returns its exit code,
/// printing expected failures to stderr.
Future<int> runShutter(List<String> arguments, ShutterContext context) async {
  try {
    return await buildCommandRunner(context).run(arguments) ??
        ExitCode.success.code;
  } on ShutterException catch (e) {
    ShutterIO.stderrSink.writeln(e.toString());
    return e.exitCode;
  } on UsageException catch (e) {
    ShutterIO.stderrSink.writeln(e.toString());
    return ExitCode.usage.code;
  } on Interrupted catch (e) {
    return e.exitCode;
  }
}

/// Surfaces an unhandled async error from the [runApp] zone as an
/// `EX_SOFTWARE` exit, with its stack trace when [verbose]. A reader that
/// closed the pipe early (`shutter diff ... | grep -q changed`) is not an
/// error: the rest of the output has nowhere to go, and the command's
/// exit code stands.
void handleUncaughtZoneError(
  Object error,
  StackTrace stack, {
  bool verbose = false,
}) {
  if (_isBrokenPipe(error)) return;
  exitCode = ExitCode.software.code;
  ShutterIO.stderrSink
    ..writeln('Unhandled error: $error')
    ..writeln(
      verbose
          ? _terse(stack)
          : 'Run it again with --verbose for the stack trace.',
    );
}

/// [stack] without the frames of the Dart core libraries, or as it is when
/// it cannot be formatted: that takes the working directory, which may be
/// gone.
String _terse(StackTrace stack) {
  try {
    return '${Trace.from(stack).terse}';
  } on Object {
    return '$stack';
  }
}

/// `EPIPE`, as a write to stdout reports it.
bool _isBrokenPipe(Object error) => switch (error) {
  FileSystemException(:final osError?) ||
  SocketException(:final osError?) => osError.errorCode == 32,
  _ => false,
};
