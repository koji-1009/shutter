import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shutter/src/cli/agent_text.dart';
import 'package:shutter/src/cli/init_command.dart';
import 'package:shutter/src/cli/manual_text.dart';
import 'package:shutter/src/cli/runner.dart';
import 'package:shutter/src/cli/text_command.dart';
import 'package:shutter/src/context.dart';
import 'package:shutter/src/engine/flutter_test_engine.dart';
import 'package:shutter/src/interrupted.dart';
import 'package:shutter/src/project/flutter_sdk.dart';
import 'package:test/test.dart';

import '../helpers.dart';
import 'fakes.dart';

void main() {
  group('doctor', () {
    test('all checks pass', () async {
      final root = createProject(files: {'lib/preview/shell.dart': ''});
      final result = await runCli(['doctor'], fakeContext(root));
      expect(result.exitCode, 0);
      expect(result.stdout, contains('[OK]   Flutter 3.47.4 at '));
      expect(result.stdout, contains('[OK]   font cache: '));
      expect(result.stdout, contains('[OK]   project app at $root'));
      expect(result.stdout, contains('[OK]   shell lib/preview/shell.dart'));
    });

    test('warnings keep exit 0', () async {
      final root = createProject();
      final result = await runCli([
        'doctor',
      ], fakeContext(root, sdk: createSdk(version: null, fonts: false)));
      expect(result.exitCode, 0);
      expect(result.stdout, contains('[WARN] Flutter SDK at '));
      expect(result.stdout, contains('       run `flutter --version` once'));
      expect(result.stdout, contains('[WARN] font cache missing: '));
      expect(result.stdout, contains('[WARN] no shell.dart'));
      expect(result.stdout, contains('       run `shutter init`'));
    });

    test('failures exit 1', () async {
      final old = await runCli([
        'doctor',
      ], fakeContext(createProject(), sdk: createSdk(version: '3.46.0')));
      expect(old.exitCode, 1);
      expect(old.stdout, contains('shutter needs 3.47.0 or newer'));

      final missing = await runCli([
        'doctor',
      ], fakeContext(tempDir(), environment: const {}));
      expect(missing.exitCode, 1);
      expect(missing.stdout, contains('[FAIL] Flutter SDK not found'));
      expect(missing.stdout, contains('[FAIL] no pubspec.yaml found'));
    });

    test('--shell checks the named file instead', () async {
      final root = createProject(files: {'.dart_tool/shutter/shell.dart': ''});
      final found = await runCli([
        'doctor',
        '--shell',
        '.dart_tool/shutter/shell.dart',
      ], fakeContext(root));
      expect(found.exitCode, 0);
      expect(
        found.stdout,
        contains('[OK]   shell .dart_tool/shutter/shell.dart'),
      );
      final missing = await runCli([
        'doctor',
        '--shell',
        'nope.dart',
      ], fakeContext(root));
      expect(missing.exitCode, 1);
      expect(missing.stdout, contains('[FAIL] shell nope.dart does not exist'));
      expect(
        missing.stdout,
        contains('       run `shutter init --shell nope.dart`'),
      );
    });

    test('an empty font directory is a warning', () async {
      final sdk = createSdk(fonts: false);
      Directory(p.join(sdk, 'bin', 'cache', 'artifacts', 'material_fonts'))
          .createSync(recursive: true);
      final result = await runCli([
        'doctor',
      ], fakeContext(createProject(), sdk: sdk));
      expect(result.stdout, contains('[WARN] font cache missing'));
    });
  });

  test('init writes the shell once', () async {
    final root = createProject();
    final first = await runCli(['init'], fakeContext(root));
    expect(first.exitCode, 0);
    expect(first.stdout, 'wrote    lib/preview/shell.dart\n');
    expect(
      File(p.join(root, 'lib', 'preview', 'shell.dart')).readAsStringSync(),
      shellTemplate(const {}),
    );
    writeFiles(root, {'lib/preview/shell.dart': '// mine'});
    final second = await runCli(['init'], fakeContext(root));
    expect(second.exitCode, 0);
    expect(second.stdout, 'kept     lib/preview/shell.dart (already exists)\n');
    expect(
      File(p.join(root, 'lib', 'preview', 'shell.dart')).readAsStringSync(),
      '// mine',
    );
  });

  test('init --shell writes the shell there, outside lib/ too', () async {
    final root = createProject();
    final inside = await runCli([
      'init',
      '--shell',
      '.dart_tool/shutter/shell.dart',
    ], fakeContext(root));
    expect(inside.stdout, 'wrote    .dart_tool/shutter/shell.dart\n');
    expect(
      File(p.join(root, '.dart_tool', 'shutter', 'shell.dart')).existsSync(),
      isTrue,
    );
    expect(Directory(p.join(root, 'lib', 'preview')).existsSync(), isFalse);
    final outside = p.join(tempDir(), 'shell.dart');
    final result = await runCli([
      'init',
      '--shell',
      outside,
    ], fakeContext(root));
    expect(result.stdout, 'wrote    $outside\n');
  });

  test('the shell template follows the design package the project uses', () {
    final legacy = shellTemplate(const {});
    expect(legacy, startsWith("import 'package:flutter/material.dart';"));
    expect(legacy, contains('home: Material(child: child)'));
    final material = shellTemplate(const {'material_ui', 'cupertino_ui'});
    expect(
      material,
      startsWith("import 'package:material_ui/material_ui.dart';"),
    );
    expect(material, contains('MaterialApp('));
    final cupertino = shellTemplate(const {'cupertino_ui'});
    expect(
      cupertino,
      startsWith("import 'package:cupertino_ui/cupertino_ui.dart';"),
    );
    expect(cupertino, contains('CupertinoApp('));
  });

  group('agent and manual', () {
    test('all prints the shipped texts', () async {
      final root = createProject();
      expect(
        (await runCli(['agent', 'all'], fakeContext(root))).stdout,
        agentText,
      );
      expect(
        (await runCli(['manual', 'all'], fakeContext(root))).stdout,
        manualText,
      );
    });

    test('no argument prints the core', () async {
      final root = createProject();
      final agent = await runCli(['agent'], fakeContext(root));
      expect(agent.exitCode, 0);
      expect(agent.stdout, TextSections(agentText).core);
      expect(agent.stdout, startsWith('# shutter — agent playbook\n'));
      expect(agent.stdout, isNot(contains('\n## ')));
      final manual = await runCli(['manual'], fakeContext(root));
      expect(manual.stdout, TextSections(manualText).core);
      expect(manual.stdout, startsWith('# shutter manual\n'));
    });

    test('a topic named twice prints once', () async {
      final result = await runCli([
        'agent',
        'network',
        'network',
      ], fakeContext(createProject()));
      expect(result.stdout, TextSections(agentText).section('network'));
    });

    test('all takes no other topic', () async {
      final result = await runCli([
        'agent',
        'all',
        'patterns',
      ], fakeContext(createProject()));
      expect(result.exitCode, 64);
      expect(result.stderr, contains('`all` takes no other topic.'));
    });

    test('a topic prints its section, several in the order named', () async {
      final root = createProject();
      final one = await runCli(['agent', 'patterns'], fakeContext(root));
      expect(one.stdout, startsWith('## Patterns\n'));
      expect(one.stdout, isNot(contains('## States')));
      final two = await runCli([
        'manual',
        'locale',
        'platform',
      ], fakeContext(root));
      expect(two.stdout, startsWith('## Locale\n'));
      expect(two.stdout, contains('\n\n## Platform\n'));
    });

    test('an unknown topic is a usage error listing the topics', () async {
      final result = await runCli([
        'agent',
        'nope',
      ], fakeContext(createProject()));
      expect(result.exitCode, 64);
      expect(result.stderr, contains('no topic nope in `shutter agent`.'));
      expect(result.stderr, contains('shutter agent [<topic>... | all]'));
      expect(result.stderr, contains('Topics: patterns, states, refactor'));
      final manual = await runCli([
        'manual',
        'nope',
      ], fakeContext(createProject()));
      expect(manual.stderr, contains('no section nope in `shutter manual`.'));
      expect(manual.stderr, contains('Sections: what-shutter-shoots, '));
    });
  });

  test('usage mentions the agent playbook', () async {
    final result = await runCli(['--help'], fakeContext(createProject()));
    expect(result.stdout, contains('AI agents: run `shutter agent` first'));
  });

  test('usage shows the positional arguments', () {
    final runner = buildCommandRunner(fakeContext(createProject()));
    expect(
      runner.commands['diff']!.usage,
      contains('shutter diff <run-a> <run-b>'),
    );
    expect(
      runner.commands['shot']!.usage,
      contains('shutter shot <preview-file>...'),
    );
    expect(
      runner.commands['semantics']!.usage,
      contains(
        'shutter semantics <preview-file>... | '
        'shutter semantics --widget <expression>',
      ),
    );
  });

  test('default context reads the real process state', () {
    final context = ShutterContext();
    expect(context.workingDirectory, Directory.current.path);
    expect(context.clock().isUtc, isFalse);
    expect(context.environment, Platform.environment);
    expect(context.engineFactory(FlutterSdk('/sdk')), isA<FlutterTestEngine>());
  });

  test('the default engine downloads fonts until a signal', () async {
    final context = ShutterContext(
      signals: [Stream.value(ProcessSignal.sigterm)],
    );
    final engine =
        context.engineFactory(FlutterSdk('/sdk')) as FlutterTestEngine;
    await expectLater(
      // Nothing listens there, so no request leaves the machine.
      engine.fetchFont!(Uri.parse('http://127.0.0.1:1/')),
      throwsA(isA<Interrupted>()),
    );
  });
}
