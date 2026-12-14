import 'package:shutter/src/reporters/shot_reporter.dart';
import 'package:shutter/src/run/interaction.dart';
import 'package:shutter/src/run/logical_size.dart';
import 'package:shutter/src/run/setup.dart';
import 'package:shutter/src/run/shot_run.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../helpers.dart';

const dir = '/p/.dart_tool/shutter/runs/20260918T101530Z';

const manifest = ShotRun(
  id: '20260918T101530Z',
  dir: dir,
  shots: [
    ShotResult(
      id: 'a.0',
      status: ShotStatus.ok,
      name: 'A',
      file: 'lib/preview/a.dart',
      line: 8,
      size: LogicalSize(200, 56),
      brightness: 'dark',
      textScaleFactor: 1.5,
      png: '$dir/a.0.png',
    ),
    ShotResult(
      id: 'b.0',
      status: ShotStatus.error,
      name: 'b',
      file: 'lib/preview/b.dart',
      line: 3,
      error: 'A RenderFlex overflowed.',
      at: 'lib/ui/b.dart:4:2',
    ),
    ShotResult(
      id: 'c.0',
      status: ShotStatus.error,
      name: 'c.0',
      error: 'no location',
    ),
  ],
);

Future<String> render(ShotRun run) => collect((sink) => reportShots(run, sink));

void main() {
  test('YAML: errors first, absolute paths', () async {
    final text = await render(manifest);
    expect(text, '''
# shutter ai-report v1
run: $dir
shell: default
summary: {error: 2, ok: 1}
shots:
  - id: b.0
    status: error
    name: b
    file: lib/preview/b.dart:3
    error: "A RenderFlex overflowed."
    at: lib/ui/b.dart:4:2
  - id: c.0
    status: error
    name: c.0
    error: "no location"
  - id: a.0
    status: ok
    name: A
    file: lib/preview/a.dart:8
    size: [200, 56]
    brightness: dark
    text_scale_factor: 1.5
    png: $dir/a.0.png
''');
    final yaml = loadYaml(text) as YamlMap;
    expect(yaml['summary'], {'error': 2, 'ok': 1});
    expect(
      ((yaml['shots'] as YamlList).first as YamlMap)['error'],
      'A RenderFlex overflowed.',
    );
  });

  test('the actions and the capture after the shell', () async {
    final text = await render(
      const ShotRun(
        id: 'r',
        dir: dir,
        shots: [],
        setup: ShotSetup(
          actions: [
            ShotAction.tap(.text('Open')),
            ShotAction.press(.key('save')),
          ],
          capture: ScreenCapture(viewport: LogicalSize(390, 844)),
          keyboard: Keyboard(336, tint: 0xFF9E9E9E),
          networkImages: {
            'https://example.com/a.png': ShotFile('test/a.png', sha256: 'cd34'),
            'https://example.com/b?w=2': ShotFile('test/b.png', sha256: 'ef56'),
          },
          semantics: true,
          platform: ShotPlatform.ios,
          pixelRatio: 3,
          safeArea: SafeAreaInsets(top: 59, bottom: 34.5),
          brightness: ShotBrightness.dark,
          textScale: 1.3,
          locale: 'zh-Hant-TW',
        ),
      ),
    );
    expect(
      text,
      contains(
        'shell: default\n'
        'image: semantics\n'
        'platform: ios\n'
        'pixel_ratio: 3\n'
        'safe_area: [59, 34.5]\n'
        'brightness: dark\n'
        'text_scale: 1.3\n'
        'locale: zh-Hant-TW\n'
        'actions: ["tap text:Open", "press key:save"]\n'
        'capture: screen\n'
        'viewport: [390, 844]\n'
        'keyboard: 336\n'
        'keyboard_tint: "#FF9E9E9E"\n'
        'network_images: {https://example.com/a.png: '
        '{path: test/a.png, sha256: cd34}, "https://example.com/b?w=2": '
        '{path: test/b.png, sha256: ef56}}\n'
        'summary:',
      ),
    );
    final screenOnly = await render(
      const ShotRun(
        id: 'r',
        dir: dir,
        shots: [],
        setup: ShotSetup(capture: ScreenCapture()),
      ),
    );
    expect(screenOnly, contains('shell: default\ncapture: screen\nsummary:'));
  });

  test('no shots; the shell file with its sha256', () async {
    final text = await render(
      const ShotRun(
        id: 'r',
        dir: dir,
        shots: [],
        setup: ShotSetup(
          shell: ShotFile('.dart_tool/shutter/shell.dart', sha256: '9a0b'),
        ),
      ),
    );
    expect(loadYaml(text), {
      'run': dir,
      'shell': {'path': '.dart_tool/shutter/shell.dart', 'sha256': '9a0b'},
      'summary': {'error': 0, 'ok': 0},
      'shots': <Object?>[],
    });
  });
}
