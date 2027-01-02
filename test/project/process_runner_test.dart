import 'dart:io';

import 'package:cli_util/cli_util.dart' as cli_util;
import 'package:shutter/src/interrupted.dart';
import 'package:shutter/src/project/process_runner.dart';
import 'package:test/test.dart';

void main() {
  final dart = cli_util.dartExecutable!;

  test(
    'runProcess runs an executable, handing over stdout line by line',
    () async {
      final lines = <String>[];
      final result = await runProcess(dart, [
        '--version',
      ], onStdoutLine: lines.add);
      expect(result.exitCode, 0);
      expect(lines, isNotEmpty);
      expect(result.stdout, '${lines.join('\n')}\n');
      final quiet = await runProcess(dart, ['--version']);
      expect(quiet.stdout, result.stdout);
    },
  );

  test('a signal is passed on to the process, and reported once it has '
      'exited', () async {
    // Sent while the process starts.
    await expectLater(
      forwarding([Stream.value(ProcessSignal.sigterm)])('sleep', ['60']),
      throwsA(
        isA<Interrupted>().having(
          (e) => e.signal,
          'signal',
          ProcessSignal.sigterm,
        ),
      ),
    );
    // Sent while it runs.
    await expectLater(
      runProcess(
        'sleep',
        ['60'],
        signals: [
          Stream.fromFuture(
            Future.delayed(
              const Duration(milliseconds: 300),
              () => ProcessSignal.sigint,
            ),
          ),
        ],
      ),
      throwsA(
        isA<Interrupted>().having(
          (e) => e.signal,
          'signal',
          ProcessSignal.sigint,
        ),
      ),
    );
  }, testOn: '!windows');

  test(
    'on Windows, the processes a process started are ended with it',
    () async {
      final process = await Process.start(dart, ['--version']);
      final commands = <List<String>>[];
      stopProcess(
        process,
        ProcessSignal.sigint,
        isWindows: true,
        run: (executable, arguments) =>
            commands.add([executable, ...arguments]),
      );
      expect(commands, [
        ['taskkill', '/PID', '${process.pid}', '/T', '/F'],
      ]);
      expect(await process.exitCode, 0);
    },
  );
}
