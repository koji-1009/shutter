import 'package:path/path.dart' as p;
import 'package:shutter/src/diff/run_diff.dart';
import 'package:shutter/src/reporters/diff_reporter.dart';
import 'package:shutter/src/run/interaction.dart';
import 'package:shutter/src/run/logical_size.dart';
import 'package:shutter/src/run/setup.dart';
import 'package:shutter/src/run/shot_run.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../helpers.dart';

/// A diff of `/runs/r1` and `/runs/r2`, its images in [dir] when given.
ShotDiff sample({String? dir}) {
  String? image(String name) => dir == null ? null : p.join(dir, name);
  return ShotDiff(
    before: '/runs/r1',
    after: '/runs/r2',
    beforeSetup: const ShotSetup(),
    afterSetup: const ShotSetup(),
    dir: dir,
    entries: [
      const ShotDiffEntry(
        status: DiffStatus.changed,
        shot: ShotResult(
          id: 'e.0',
          status: ShotStatus.error,
          name: 'Overflow',
          file: 'lib/preview/e.dart',
          line: 4,
          size: LogicalSize(200, 48),
          error: 'A RenderFlex overflowed.',
          at: 'lib/ui/e.dart:1:2',
        ),
      ),
      ShotDiffEntry(
        status: DiffStatus.changed,
        shot: const ShotResult(
          id: 'c.0',
          status: ShotStatus.ok,
          name: 'Button',
          file: 'lib/preview/c.dart',
          line: 8,
          size: LogicalSize(200, 56),
          brightness: 'dark',
          textScaleFactor: 1.5,
        ),
        diffRatio: 0.043217,
        beforeSize: const LogicalSize(200, 48),
        beforePng: '/runs/r1/c.0.png',
        afterPng: '/runs/r2/c.0.png',
        diffPng: image('c.0.png'),
        compositePng: image('c.0-composite.png'),
      ),
      ShotDiffEntry(
        status: DiffStatus.added,
        shot: const ShotResult(id: 'a.0', status: ShotStatus.ok, name: 'New'),
        afterPng: '/runs/r2/a.0.png',
        compositePng: image('a.0-composite.png'),
      ),
      const ShotDiffEntry(
        status: DiffStatus.unchanged,
        shot: ShotResult(id: 'u.0', status: ShotStatus.ok, name: 'Same'),
        diffRatio: 0,
        beforePng: '/runs/r1/u.0.png',
        afterPng: '/runs/r2/u.0.png',
      ),
    ],
  );
}

/// The report of a diff of `a` and `b` shot with [before] and [after].
Future<String> setups(ShotSetup before, ShotSetup after) => collect(
  (sink) => reportDiff(
    ShotDiff(
      before: 'a',
      after: 'b',
      beforeSetup: before,
      afterSetup: after,
      entries: const [],
    ),
    sink,
  ),
);

void main() {
  test('YAML with absolute paths; the diff dir with --images', () async {
    final dir = tempDir();
    final text = await collect((sink) => reportDiff(sample(dir: dir), sink));
    expect(text, '''
# shutter ai-report v1
diff: $dir
before: /runs/r1
after: /runs/r2
summary: {changed: 2, added: 1, removed: 0, unchanged: 1}
entries:
  - id: e.0
    status: changed
    name: Overflow
    file: lib/preview/e.dart:4
    size: [200, 48]
    error: "A RenderFlex overflowed."
    at: lib/ui/e.dart:1:2
  - id: c.0
    status: changed
    name: Button
    file: lib/preview/c.dart:8
    size: [200, 56]
    brightness: dark
    text_scale_factor: 1.5
    before_size: [200, 48]
    diff_ratio: 0.04322
    before: /runs/r1/c.0.png
    after: /runs/r2/c.0.png
    diff: ${p.join(dir, 'c.0.png')}
    composite: ${p.join(dir, 'c.0-composite.png')}
  - id: a.0
    status: added
    name: New
    after: /runs/r2/a.0.png
    composite: ${p.join(dir, 'a.0-composite.png')}
  - id: u.0
    status: unchanged
    name: Same
    diff_ratio: 0.0
    before: /runs/r1/u.0.png
    after: /runs/r2/u.0.png
''');
    final yaml = loadYaml(text) as YamlMap;
    expect(
      ((yaml['entries'] as YamlList)[1] as YamlMap)['diff_ratio'],
      0.04322,
    );
  });

  test('without --images: no diff dir, no diff paths', () async {
    final text = await collect((sink) => reportDiff(sample(), sink));
    final yaml = loadYaml(text) as YamlMap;
    expect(yaml.containsKey('diff'), isFalse);
    expect(
      ((yaml['entries'] as YamlList)[1] as YamlMap).containsKey('diff'),
      isFalse,
    );
  });

  test('the shells of both runs, only when they differ', () async {
    Future<YamlMap> report(ShotFile? before, ShotFile? after) async => loadYaml(
      await setups(ShotSetup(shell: before), ShotSetup(shell: after)),
    ) as YamlMap;
    const project = ShotFile('lib/preview/shell.dart', sha256: '1f2e');
    const cached = ShotFile('.dart_tool/shutter/shell.dart', sha256: '9a0b');
    expect((await report(project, project)).containsKey('shell'), isFalse);
    expect((await report(null, null)).containsKey('shell'), isFalse);
    expect((await report(project, cached))['shell'], {
      'before': {'path': 'lib/preview/shell.dart', 'sha256': '1f2e'},
      'after': {'path': '.dart_tool/shutter/shell.dart', 'sha256': '9a0b'},
    });
    expect((await report(project, null))['shell'], {
      'before': {'path': 'lib/preview/shell.dart', 'sha256': '1f2e'},
      'after': 'default',
    });
  });

  test(
    'the image, platform, actions, capture, viewport, keyboard and its '
    'tint, and network images of both runs, each only when they differ',
    () async {
      Future<YamlMap> report(ShotSetup before, ShotSetup after) async =>
          loadYaml(await setups(before, after)) as YamlMap;
      const plain = ShotSetup();
      const pressed = ShotSetup(actions: [ShotAction.press(.text('OK'))]);
      const screen = ShotSetup(
        actions: [ShotAction.press(.text('OK'))],
        capture: ScreenCapture(viewport: LogicalSize(390, 844)),
      );
      final same = await report(pressed, pressed);
      for (final key in [
        'image',
        'platform',
        'pixel_ratio',
        'safe_area',
        'brightness',
        'text_scale',
        'locale',
        'actions',
        'capture',
        'viewport',
        'keyboard',
        'keyboard_tint',
        'network_images',
      ]) {
        expect(same.containsKey(key), isFalse, reason: key);
      }
      final pressedOnly = await report(plain, pressed);
      expect(pressedOnly['actions'], {
        'before': <Object?>[],
        'after': ['press text:OK'],
      });
      expect(pressedOnly.containsKey('capture'), isFalse);
      final captured = await report(pressed, screen);
      expect(captured.containsKey('actions'), isFalse);
      expect(captured['capture'], {'before': 'preview', 'after': 'screen'});
      expect(captured['viewport'], {
        'before': 'default',
        'after': [390, 844],
      });
      expect(captured.containsKey('keyboard'), isFalse);
      const typing = ShotSetup(keyboard: Keyboard(336));
      final keyboard = await report(plain, typing);
      expect(keyboard['keyboard'], {'before': 'none', 'after': 336});
      expect(keyboard.containsKey('keyboard_tint'), isFalse);
      expect(keyboard.containsKey('network_images'), isFalse);
      const tinted = ShotSetup(keyboard: Keyboard(336, tint: 0xFF9E9E9E));
      final tint = await report(typing, tinted);
      expect(tint.containsKey('keyboard'), isFalse);
      expect(tint['keyboard_tint'], {'before': 'none', 'after': '#FF9E9E9E'});
      const served = ShotSetup(
        networkImages: {
          'https://example.com/a.png': ShotFile('test/a.png', sha256: 'cd34'),
        },
      );
      final images = await report(plain, served);
      expect(images['network_images'], {
        'before': 'none',
        'after': {
          'https://example.com/a.png': {'path': 'test/a.png', 'sha256': 'cd34'},
        },
      });
      const tree = ShotSetup(semantics: true);
      final image = await report(plain, tree);
      expect(image['image'], {'before': 'paint', 'after': 'semantics'});
      expect(image.containsKey('platform'), isFalse);
      const ios = ShotSetup(platform: ShotPlatform.ios);
      final platform = await report(plain, ios);
      expect(platform['platform'], {'before': 'android', 'after': 'ios'});
      expect(platform.containsKey('image'), isFalse);
      expect(platform.containsKey('pixel_ratio'), isFalse);
      const dense = ShotSetup(pixelRatio: 2.625);
      final ratio = await report(plain, dense);
      expect(ratio['pixel_ratio'], {'before': 2, 'after': 2.625});
      expect(ratio.containsKey('platform'), isFalse);
      expect(ratio.containsKey('safe_area'), isFalse);
      const notched = ShotSetup(safeArea: SafeAreaInsets(top: 59, bottom: 34));
      final safeArea = await report(plain, notched);
      expect(safeArea['safe_area'], {
        'before': 'none',
        'after': [59, 34],
      });
      expect(safeArea.containsKey('pixel_ratio'), isFalse);
      expect(safeArea.containsKey('brightness'), isFalse);
      expect(safeArea.containsKey('text_scale'), isFalse);
      const darkLarge = ShotSetup(
        brightness: ShotBrightness.dark,
        textScale: 1.3,
      );
      final appearance = await report(plain, darkLarge);
      expect(appearance['brightness'], {'before': 'light', 'after': 'dark'});
      expect(appearance['text_scale'], {'before': 1, 'after': 1.3});
      expect(appearance.containsKey('safe_area'), isFalse);
      expect(appearance.containsKey('locale'), isFalse);
      const japanese = ShotSetup(locale: 'ja-JP');
      final locale = await report(plain, japanese);
      expect(locale['locale'], {'before': 'default', 'after': 'ja-JP'});
      expect(locale.containsKey('brightness'), isFalse);
      // Norwegian's `no` is quoted: a YAML 1.1 reader takes `no` for false.
      final norwegian = await setups(plain, const ShotSetup(locale: 'no'));
      expect(
        norwegian,
        contains('locale:\n  before: default\n  after: "no"\n'),
      );
    },
  );

  test('a change of one pixel in many keeps a nonzero ratio', () async {
    const one = ShotDiff(
      before: 'a',
      after: 'b',
      beforeSetup: ShotSetup(),
      afterSetup: ShotSetup(),
      entries: [
        ShotDiffEntry(
          status: DiffStatus.changed,
          shot: ShotResult(id: 'x.0', status: ShotStatus.ok, name: 'x'),
          diffRatio: 1 / 480000,
        ),
      ],
    );
    final text = await collect((sink) => reportDiff(one, sink));
    final entry = ((loadYaml(text) as YamlMap)['entries'] as YamlList).single;
    expect((entry as YamlMap)['diff_ratio'], closeTo(1 / 480000, 1e-9));
  });
}
