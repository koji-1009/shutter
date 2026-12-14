@Tags(['e2e'])
library;

import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:shutter/src/run/logical_size.dart';
import 'package:shutter/src/run/manifest.dart';
import 'package:shutter/src/run/shot_run.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import 'e2e_helpers.dart';

void main() {
  test('--widget shoots one widget without touching lib/; a broken one '
      'is an error shot', () async {
    final root = await exampleCopy('widget');
    List<String> libFiles() => [
      for (final f in Directory(p.join(root, 'lib')).listSync(recursive: true))
        p.relative(f.path, from: root),
    ]..sort();
    final before = libFiles();
    final result = await shutter(root, [
      'shot',
      '--widget',
      'const PrimaryButton(label: "Widget")',
      '--import',
      'lib/ui/button.dart',
      '--size',
      '200x56',
    ]);
    expect(result.exitCode, 0, reason: result.stdout + result.stderr);
    final shot = readRun(lastRun(root)).shots.single;
    expect(shot.name, 'const PrimaryButton(label: "Widget")');
    expect((shot.status, shot.file), (ShotStatus.ok, null));
    expect(shot.size, const LogicalSize(200, 56));
    expect(libFiles(), before);

    // Without --size the widget is shot at its own size.
    final natural = await shutter(root, [
      'shot',
      '--widget',
      'const PrimaryButton(label: "Widget")',
      '--import',
      'lib/ui/button.dart',
    ]);
    expect(natural.exitCode, 0, reason: natural.stdout + natural.stderr);
    final own = readRun(lastRun(root)).shots.single.size!;
    expect(own.width, lessThan(200));
    expect(own.height, 52);

    // Without --size the width stops at the viewport's 800; --size
    // unbounded shoots the widget at its own width, past the viewport.
    const wide = 'SizedBox(width: 1200, height: 30)';
    final capped = await shutter(root, ['shot', '--widget', wide]);
    expect(capped.exitCode, 0, reason: capped.stdout + capped.stderr);
    expect(
      readRun(lastRun(root)).shots.single.size,
      const LogicalSize(800, 30),
    );
    final free = await shutter(root, [
      'shot',
      '--widget',
      wide,
      '--size',
      'unbounded',
    ]);
    expect(free.exitCode, 0, reason: free.stdout + free.stderr);
    final freeShot = readRun(lastRun(root)).shots.single;
    expect(freeShot.size, const LogicalSize(1200, 30));
    final freeImage = img.decodePng(File(freeShot.png!).readAsBytesSync())!;
    expect((freeImage.width, freeImage.height), (2400, 60));

    // --size <width>x fixes the width and leaves the height the widget's
    // own, as in a scrolling list: wrapped text grows down.
    const text = 'Text("word word word word word word word word word word")';
    final line = await shutter(root, ['shot', '--widget', text]);
    expect(line.exitCode, 0, reason: line.stdout + line.stderr);
    final oneLine = readRun(lastRun(root)).shots.single.size!;
    final narrow = await shutter(root, [
      'shot',
      '--widget',
      text,
      '--size',
      '120x',
    ]);
    expect(narrow.exitCode, 0, reason: narrow.stdout + narrow.stderr);
    final wrapped = readRun(lastRun(root)).shots.single.size!;
    expect(wrapped.width, 120);
    expect(wrapped.height, greaterThan(oneLine.height * 2));

    final broken = await shutter(root, ['shot', '--widget', 'Missing()']);
    expect(broken.exitCode, 2, reason: broken.stdout + broken.stderr);
    final brokenRun = (loadYaml(broken.stdout) as YamlMap)['run'] as String;
    final error = readRun(brokenRun).shots.single;
    expect(error.name, 'Missing()');
    expect(error.error, "Method not found: 'Missing'.");

    // The same compile error in another run is no change.
    final again = await shutter(root, ['shot', '--widget', 'Missing()']);
    final againRun = (loadYaml(again.stdout) as YamlMap)['run'] as String;
    final diff = await shutter(root, ['diff', brokenRun, againRun]);
    expect(diff.exitCode, 0, reason: diff.stdout + diff.stderr);
  });
}
