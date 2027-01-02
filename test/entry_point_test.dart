import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shutter/src/cli/io_sinks.dart';
import 'package:shutter/src/context.dart';
import 'package:shutter/src/engine/engine.dart';
import 'package:shutter/src/entry_point.dart';
import 'package:shutter/src/interrupted.dart';
import 'package:shutter/src/run/shot_run.dart';
import 'package:shutter/src/version.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// An engine whose `flutter test` a signal stopped.
class _InterruptedEngine implements Engine {
  @override
  Future<List<ShotResult>> capture(CaptureRequest request) async =>
      throw const Interrupted(ProcessSignal.sigterm);
}

/// An engine that finishes, a signal having arrived between the processes
/// it ran.
class _FinishingEngine implements Engine {
  @override
  Future<List<ShotResult>> capture(CaptureRequest request) async {
    await pumpEventQueue();
    return const [];
  }
}

/// A stack trace that fails to be read the first time, as formatting one
/// does once the working directory is gone.
class _UnformattableTrace implements StackTrace {
  var _read = false;

  @override
  String toString() {
    if (_read) return 'raw trace';
    _read = true;
    throw const FileSystemException('Getting current working directory failed');
  }
}

void main() {
  tearDown(() => exitCode = 0);

  test('--version prints the version', () async {
    exitCode = 3;
    final result = await captureIO(() => runApp(['--version']));
    expect(result.stdout, 'shutter $packageVersion\n');
    expect(exitCode, 0);
  });

  test('a successful command, and --help, set exit 0', () async {
    for (final args in [
      ['agent'],
      ['--help'],
    ]) {
      exitCode = 3;
      await captureIO(() => runApp(args));
      expect(exitCode, 0, reason: '$args');
    }
  });

  test('usage errors exit 64', () async {
    final result = await captureIO(() => runApp(['nope']));
    expect(exitCode, 64);
    expect(result.stderr, contains('Could not find a command named "nope"'));
  });

  test('ShutterException exits with its code', () async {
    final result = await captureIO(() => runApp(['diff', 'x', 'y']));
    expect(exitCode, 66);
    expect(result.stderr, startsWith('shutter: no run "x"'));
  });

  test('the zone error handler sets exit 70, and prints the stack trace when '
      'verbose', () async {
    final stack = StackTrace.current;
    final result = await captureIO(
      () => handleUncaughtZoneError(StateError('x'), stack),
    );
    expect(exitCode, 70);
    expect(
      result.stderr,
      'Unhandled error: Bad state: x\n'
      'Run it again with --verbose for the stack trace.\n',
    );
    final verbose = await captureIO(
      () => handleUncaughtZoneError(StateError('x'), stack, verbose: true),
    );
    expect(verbose.stderr, startsWith('Unhandled error: Bad state: x\n'));
    expect(verbose.stderr, contains('entry_point_test.dart'));
    expect(verbose.stderr, isNot(contains('--verbose')));
  });

  test('a stack trace that cannot be formatted is printed as it is', () async {
    final result = await captureIO(
      () => handleUncaughtZoneError(
        StateError('x'),
        _UnformattableTrace(),
        verbose: true,
      ),
    );
    expect(exitCode, 70);
    expect(result.stderr, 'Unhandled error: Bad state: x\nraw trace\n');
  });

  test('--verbose is given as the command line parses it', () {
    for (final (args, verbose) in [
      (['agent'], false),
      (['-v', 'agent'], true),
      (['-vv', 'agent'], true),
      (['agent', '--verbose'], true),
      (['shot', '--widget', '-v'], false),
      (['shot', '--', '-v'], false),
      (['--nope', '-v'], false),
    ]) {
      expect(isVerbose(args), verbose, reason: '$args');
    }
  });

  test('an internal error exits 70, with its stack trace only given '
      '--verbose, before or after the command', () async {
    for (final (args, trace) in [
      (['agent'], false),
      (['-v', 'agent'], true),
      (['agent', '--verbose'], true),
      (['-vv', 'agent'], true),
    ]) {
      exitCode = 0;
      final result = await captureIO(() async {
        // Writing to a closed sink throws.
        await ShutterIO.stdoutSink.close();
        // Not awaited: an error that ends the zone leaves it incomplete.
        unawaited(runApp(args));
        while (exitCode != 70) {
          await Future<void>.delayed(Duration.zero);
        }
      });
      expect(result.stderr, startsWith('Unhandled error: '));
      expect(
        result.stderr.contains('text_command.dart'),
        trace,
        reason: '$args',
      );
    }
  });

  test('a shot a signal stopped exits as the signal does, and leaves no '
      'run', () async {
    for (final (engine, signals) in [
      (_InterruptedEngine(), const <Stream<ProcessSignal>>[]),
      (_FinishingEngine(), [Stream.value(ProcessSignal.sigterm)]),
    ]) {
      final root = createProject();
      final result = await runCli(
        ['shot', '--widget', 'A()'],
        ShutterContext(
          workingDirectory: root,
          environment: {'FLUTTER_ROOT': createSdk()},
          engineFactory: (_) => engine,
          signals: signals,
        ),
      );
      expect(
        (result.exitCode, result.stdout, result.stderr),
        (143, '', ''),
        reason: '$engine',
      );
      expect(
        Directory(p.join(root, '.dart_tool', 'shutter', 'runs')).listSync(),
        isEmpty,
        reason: '$engine',
      );
    }
  });

  test('a closed pipe is not an error; the exit code stands', () async {
    for (final error in [
      const FileSystemException('writeFrom failed', '', OSError('', 32)),
      const SocketException('write failed', osError: OSError('', 32)),
    ]) {
      exitCode = 1;
      final result = await captureIO(
        () => handleUncaughtZoneError(error, StackTrace.empty),
      );
      expect((exitCode, result.stderr), (1, ''), reason: '$error');
    }
    await captureIO(
      () => handleUncaughtZoneError(
        const FileSystemException('x', '', OSError('', 13)),
        StackTrace.empty,
      ),
    );
    expect(exitCode, 70);
  });

  test('--version after a subcommand is not the version flag', () async {
    await captureIO(() => runApp(['shot', '--version']));
    expect(exitCode, 64);
  });
}
