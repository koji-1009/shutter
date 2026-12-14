@Tags(['e2e'])
library;

import 'package:shutter/src/run/logical_size.dart';
import 'package:shutter/src/run/shot_run.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../helpers.dart';
import 'e2e_helpers.dart';

void main() {
  final shared = sharedExample('actions');

  test('actions change the shot; a target that matches none or two is an '
      'error', () async {
    final root = await shared();
    Future<(String, Map<String, ShotResult>)> shoot(List<String> args) =>
        shootIn(root, args);
    writeFiles(root, {
      'lib/preview/button_state_preview.dart': '''
import 'package:material_ui/material_ui.dart';
import 'package:flutter/widget_previews.dart';

@Preview(name: 'State / button', size: Size(200, 80))
Widget button() => Center(
  child: ElevatedButton(onPressed: () {}, child: const Text('Save')),
);

@Preview(name: 'State / two buttons', size: Size(200, 80))
Widget twoButtons() => Row(
  children: [
    TextButton(onPressed: () {}, child: const Text('Save')),
    TextButton(onPressed: () {}, child: const Text('Save')),
  ],
);
''',
    });
    const buttons = 'lib/preview/button_state_preview.dart';
    final (plain, _) = await shoot([buttons]);
    // The two Save buttons match text:Save twice and type:ElevatedButton
    // not at all.
    for (final (action, twoError) in [
      (['--press', 'text:Save'], 'press text:Save: 2 widgets match; name one'),
      (
        ['--hover', 'type:ElevatedButton'],
        'hover type:ElevatedButton: no widget matches',
      ),
      (
        ['--focus', 'type:ElevatedButton'],
        'focus type:ElevatedButton: no widget matches',
      ),
    ]) {
      final (run, shots) = await shoot([buttons, ...action]);
      final button = shots['State / button']!;
      expect(button.status, ShotStatus.ok, reason: '$action ${button.error}');
      expect(button.size, const LogicalSize(200, 80));
      final two = shots['State / two buttons']!;
      expect(two.error, twoError);
      expect(two.png, isNull);
      expect(two.at, startsWith('lib/preview/button_state_preview.dart:'));
      final diff = await shutter(root, ['diff', plain, run]);
      final report = loadYaml(diff.stdout) as YamlMap;
      expect(report['actions'], {
        'before': <Object?>[],
        'after': ['${action[0].substring(2)} ${action[1]}'],
      });
      final entry = (report['entries'] as YamlList).cast<YamlMap>().singleWhere(
        (e) => e['name'] == 'State / button',
      );
      expect(entry['status'], 'changed', reason: '$action');
    }
  });

  test('taps run in order: the second finds what the first expanded', () async {
    final root = await shared();
    Future<(String, Map<String, ShotResult>)> shoot(List<String> args) =>
        shootIn(root, args);
    writeFiles(root, {
      'lib/preview/tile_state_preview.dart': '''
import 'package:material_ui/material_ui.dart';
import 'package:flutter/widget_previews.dart';

@Preview(name: 'State / tile', size: Size(240, 200))
Widget tile() => const Material(
  child: ExpansionTile(title: Text('More'), children: [_Agree()]),
);

class _Agree extends StatefulWidget {
  const _Agree();

  @override
  State<_Agree> createState() => _AgreeState();
}

class _AgreeState extends State<_Agree> {
  bool agreed = false;

  @override
  Widget build(BuildContext context) => Checkbox(
    value: agreed,
    onChanged: (value) => setState(() => agreed = value!),
  );
}
''',
    });
    const tile = 'lib/preview/tile_state_preview.dart';
    final (expanded, _) = await shoot([tile, '--tap', 'text:More']);
    final (checked, checkedShots) = await shoot([
      tile,
      '--tap',
      'text:More',
      '--tap',
      'type:Checkbox',
    ]);
    final agreed = checkedShots['State / tile']!;
    expect(agreed.status, ShotStatus.ok, reason: agreed.error);
    expect((await shutter(root, ['diff', expanded, checked])).exitCode, 1);
    final (_, reversed) = await shoot([
      tile,
      '--tap',
      'type:Checkbox',
      '--tap',
      'text:More',
    ]);
    expect(
      reversed['State / tile']!.error,
      'tap type:Checkbox: no widget matches',
    );
  });

  test('a target the actions cannot reach is an error; a pushed page covers '
      'the preview', () async {
    final root = await shared();
    Future<(String, Map<String, ShotResult>)> shoot(List<String> args) =>
        shootIn(root, args);
    writeFiles(root, {
      'lib/preview/route_preview.dart': routePreview,
      'lib/preview/unreachable_preview.dart': '''
import 'package:material_ui/material_ui.dart';
import 'package:flutter/widget_previews.dart';

@Preview(name: 'Ignored', size: Size(200, 80))
Widget ignored() => IgnorePointer(
  child: Center(
    child: ElevatedButton(onPressed: () {}, child: const Text('Hidden')),
  ),
);

@Preview(name: 'Plain', size: Size(200, 80))
Widget plain() => const Text('Plain');
''',
    });
    const unreachable = 'lib/preview/unreachable_preview.dart';
    final (_, ignored) = await shoot([unreachable, '--tap', 'text:Hidden']);
    expect(
      ignored['Ignored']!.error,
      startsWith('tap text:Hidden: a pointer at its centre does not reach it'),
    );
    expect(ignored['Ignored']!.at, 'lib/preview/unreachable_preview.dart:4');
    final (_, unfocusable) = await shoot([
      unreachable,
      '--focus',
      'text:Plain',
    ]);
    expect(
      unfocusable['Plain']!.error,
      'focus text:Plain: the widget cannot take focus',
    );

    // A tap that pushes a page covers the preview.
    const route = ['lib/preview/route_preview.dart', '--tap', 'text:Go'];
    final (_, covered) = await shoot(route);
    expect(covered['Route']!.png, isNull);
    expect(
      covered['Route']!.error,
      startsWith('the preview is no longer painted after the actions'),
    );
  });

  test('--enter types into a field, in order with the taps', () async {
    final root = await shared();
    Future<(String, Map<String, ShotResult>)> shoot(List<String> args) =>
        shootIn(root, args);
    writeFiles(root, {
      'lib/preview/form_preview.dart': '''
import 'package:material_ui/material_ui.dart';
import 'package:flutter/widget_previews.dart';

@Preview(name: 'Form', size: Size(240, 160))
Widget form() => const Material(child: _Greeting());

class _Greeting extends StatefulWidget {
  const _Greeting();

  @override
  State<_Greeting> createState() => _GreetingState();
}

class _GreetingState extends State<_Greeting> {
  final controller = TextEditingController();
  String? shown;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextField(key: const ValueKey('name'), controller: controller),
      TextButton(
        onPressed: () => setState(
          () => shown = controller.text.isEmpty
              ? 'Name is empty'
              : 'Hello, \${controller.text}',
        ),
        child: const Text('Submit'),
      ),
      if (shown case final shown?) Text(shown),
    ],
  );
}
''',
    });
    const form = 'lib/preview/form_preview.dart';
    final (blank, _) = await shoot([form]);
    final (typed, typedShots) = await shoot([form, '--enter', 'key:name=Koji']);
    expect(typedShots['Form']!.status, ShotStatus.ok);
    expect((await shutter(root, ['diff', blank, typed])).exitCode, 1);
    final (enterFirst, _) = await shoot([
      form,
      '--enter',
      'key:name=Koji',
      '--tap',
      'text:Submit',
      '--settle',
      '700',
    ]);
    final (tapFirst, _) = await shoot([
      form,
      '--tap',
      'text:Submit',
      '--enter',
      'key:name=Koji',
      '--settle',
      '700',
    ]);
    expect((await shutter(root, ['diff', enterFirst, tapFirst])).exitCode, 1);
    final (_, noField) = await shoot([form, '--enter', 'text:Submit=x']);
    expect(
      noField['Form']!.error,
      'enter text:Submit=x: the widget holds no text field',
    );
  });

  test('--enter names a field without a key by its label', () async {
    final root = await shared();
    Future<(String, Map<String, ShotResult>)> shoot(List<String> args) =>
        shootIn(root, args);
    // The example's LoginForm, as the app has it.
    const login = [
      '--widget',
      'const LoginForm()',
      '--import',
      'lib/ui/login_form.dart',
      '--size',
      '390x400',
    ];
    final (empty, _) = await shoot(login);
    final (filled, filledShots) = await shoot([
      ...login,
      '--enter',
      'label:Email=example@example.com',
      '--enter',
      'label:Password=secret',
    ]);
    final signIn = filledShots.values.single;
    expect(signIn.status, ShotStatus.ok, reason: signIn.error);
    expect((await shutter(root, ['diff', empty, filled])).exitCode, 1);
  });
}
