import 'dart:convert';
import 'dart:io';

import 'package:cli_util/cli_util.dart' as cli_util;
import 'package:path/path.dart' as p;
import 'package:shutter/src/project/project.dart';
import 'package:shutter/src/run/shot_run.dart';
import 'package:shutter/src/version.dart';
import 'package:test/test.dart';
import 'package:test_descriptor/test_descriptor.dart' as d;
import 'package:test_process/test_process.dart';

import 'helpers.dart';

final _dart = cli_util.dartExecutable!;
final _script = p.absolute('bin', 'shutter.dart');

/// `bin/shutter.dart` in a process of its own: what the in-memory tests
/// cannot see, such as the exit code reaching the OS and stdout being a
/// pipe.
Future<TestProcess> shutter(
  List<String> args, {
  String? workingDirectory,
  Map<String, String>? environment,
}) => TestProcess.start(
  _dart,
  [_script, ...args],
  workingDirectory: workingDirectory,
  environment: environment,
);

void main() {
  test('--version prints to stdout and exits 0', () async {
    final process = await shutter(['--version']);
    await expectLater(process.stdout, emits('shutter $packageVersion'));
    await process.shouldExit(0);
  });

  test('an argument a command rejects prints its usage to stderr, exit '
      '64', () async {
    final process = await shutter(['shot', '--size', '1x1']);
    await expectLater(
      process.stderr,
      emitsThrough('shutter: --import and --size need --widget.'),
    );
    await expectLater(
      process.stderr,
      emitsThrough(
        'Usage: shutter shot <preview-file>... | shutter shot --widget <expression>',
      ),
    );
    await expectLater(process.stdout, emitsDone);
    await process.shouldExit(64);
  });

  test('a reader that closes the pipe early leaves no error', () async {
    final process = await Process.start(_dart, [_script, 'manual']);
    // Closed before the output is written, as `| grep -q` or `| head`
    // close it once they have read enough.
    await process.stdout.listen(null).cancel();
    final stderr = process.stderr.transform(utf8.decoder).join();
    expect(await process.exitCode, 0);
    expect(await stderr, isEmpty);
  });

  const shot = ['shot', '--widget', 'A()'];
  const diff = ['diff', 'r1', 'r2', '--composite', '--title', 'x'];
  for (final (args, signal, code) in [
    (shot, ProcessSignal.sigint, 130),
    (shot, ProcessSignal.sigterm, 143),
    (diff, ProcessSignal.sigterm, 143),
  ]) {
    test('$signal to `${args.join(' ')}` stops flutter test too, leaves '
        'nothing behind, and exits $code', () async {
      // Exits 0 when stopped, as Flutter does, and leaves a process that
      // holds its output open.
      await d.dir('sdk', [
        d.dir('bin', [
          d.file('flutter', r'''
#!/bin/sh
sleep 20 &
trap 'echo yes > stopped; exit 0' INT TERM
echo yes > started
i=0
while [ $i -lt 200 ]; do sleep 0.1; i=$((i + 1)); done
'''),
        ]),
      ]).create();
      Process.runSync('chmod', ['+x', d.path('sdk/bin/flutter')]);
      await d.dir('app', [
        d.file('pubspec.yaml', '''
name: app
publish_to: none
dev_dependencies:
  flutter_test:
    sdk: flutter
'''),
      ]).create();
      final project = Project.load(d.path('app'));
      for (final (id, color) in [('r1', 0), ('r2', 255)]) {
        final run = addRun(
          project,
          id,
          shots: const [
            ShotResult(
              id: 'a.0',
              status: ShotStatus.ok,
              name: 'A',
              png: 'a.0.png',
            ),
          ],
        );
        File(run.shots.single.png!)
            .writeAsBytesSync(png(2, 2, [color, color, color, 255]));
      }

      final process = await shutter(
        args,
        workingDirectory: d.path('app'),
        environment: {'FLUTTER_ROOT': d.path('sdk')},
      );
      final started = File(d.path('app/started'));
      while (!started.existsSync()) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      final stopping = Stopwatch()..start();
      process.signal(signal);
      final exitCode = await process.exitCode;
      expect(stopping.elapsed, lessThan(const Duration(seconds: 10)));

      List<String> left(String dir) => [
        if (Directory(dir).existsSync())
          for (final entity in Directory(dir).listSync())
            p.basename(entity.path),
      ]..sort();
      expect(
        {
          'exit code': exitCode,
          'flutter stopped': File(d.path('app/stopped')).existsSync(),
          'tests': left(project.testDir),
          'runs': left(project.runsDir),
          'diffs': left(project.diffsDir),
        },
        {
          'exit code': code,
          'flutter stopped': true,
          'tests': isEmpty,
          'runs': ['r1', 'r2'],
          'diffs': isEmpty,
        },
      );
    }, testOn: '!windows');
  }
}
