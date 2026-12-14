import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shutter/src/context.dart';
import 'package:shutter/src/project/flutter_sdk.dart';
import 'package:shutter/src/run/manifest.dart';
import 'package:shutter/src/run/shot_run.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../helpers.dart';

/// Copies `example/` (sources only) into `.dart_tool/shutter_e2e/<name>/`
/// and resolves its dependencies; [name] is the copy's alone, among every
/// test file's.
///
/// The copy outlives the run, and the next copy of the same name keeps its
/// `build/` and `.dart_tool/`: `flutter test` compiles only what changed
/// since instead of all of Flutter, and google_fonts files are not
/// downloaded again. Every other file, and shutter's runs, go.
Future<String> exampleCopy(String name) async {
  final dir = Directory(p.join('.dart_tool', 'shutter_e2e', name))
    ..createSync(recursive: true);
  for (final entity in dir.listSync()) {
    if (const {'build', '.dart_tool'}.contains(p.basename(entity.path))) {
      continue;
    }
    entity.deleteSync(recursive: true);
  }
  final root = dir.resolveSymbolicLinksSync();
  final shutterDir = Directory(p.join(root, '.dart_tool', 'shutter'));
  if (shutterDir.existsSync()) {
    for (final entity in shutterDir.listSync()) {
      if (p.basename(entity.path) != 'fonts') {
        entity.deleteSync(recursive: true);
      }
    }
  }
  for (final entity in Directory('example').listSync(recursive: true)) {
    final rel = p.relative(entity.path, from: 'example');
    if (entity is! File ||
        rel.startsWith('.dart_tool') ||
        rel.startsWith('build')) {
      continue;
    }
    File(p.join(root, rel))
      ..createSync(recursive: true)
      ..writeAsBytesSync(entity.readAsBytesSync());
  }
  final pubGet = await Process.run(flutter, [
    'pub',
    'get',
  ], workingDirectory: root);
  expect(pubGet.exitCode, 0, reason: '${pubGet.stdout}${pubGet.stderr}');
  return root;
}

/// A copy of `example/`, the [exampleCopy] named [name], for the tests of
/// one file: each adds files under names of its own, and a test that
/// changes what is there puts it back with [changeFiles]. The analysis of
/// its previews then carries over from test to test. The returned function
/// makes the copy when a test first asks for it.
Future<String> Function() sharedExample(String name) {
  Future<String>? copy;
  return () => copy ??= exampleCopy(name);
}

/// Writes [files] (relative path → content, null to delete the file) under
/// [root], and puts back what each path held when the test ends.
void changeFiles(String root, Map<String, String?> files) {
  for (final MapEntry(key: path, value: content) in files.entries) {
    final file = File(p.join(root, path));
    final before = file.existsSync() ? file.readAsBytesSync() : null;
    addTearDown(() {
      if (before != null) {
        file.writeAsBytesSync(before);
      } else if (file.existsSync()) {
        file.deleteSync();
      }
    });
    if (content == null) {
      file.deleteSync();
    } else {
      file
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
    }
  }
}

final String flutter = FlutterSdk.require(environment: Platform.environment)
    .executable();

Future<CliResult> shutter(String root, List<String> args) =>
    runCli(args, ShutterContext(workingDirectory: root));

String lastRun(String root) => (Directory(
  p.join(root, '.dart_tool', 'shutter', 'runs'),
).listSync().map((d) => d.path).toList()..sort()).last;

/// Shoots [args] in [root]: the run directory and its shots by name.
Future<(String, Map<String, ShotResult>)> shootIn(
  String root,
  List<String> args,
) async {
  final result = await shutter(root, ['shot', ...args]);
  final report = loadYaml(result.stdout);
  expect(report, isA<YamlMap>(), reason: result.stdout + result.stderr);
  final run = (report as YamlMap)['run'] as String;
  return (run, {for (final s in readRun(run).shots) s.name: s});
}

/// A button that pushes a page.
const routePreview = '''
import 'package:material_ui/material_ui.dart';
import 'package:flutter/widget_previews.dart';

@Preview(name: 'Route', size: Size(200, 100))
Widget route() => Builder(
  builder: (context) => ElevatedButton(
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Next page')),
      ),
    ),
    child: const Text('Go'),
  ),
);
''';
