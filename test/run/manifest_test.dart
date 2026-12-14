import 'dart:convert';

import 'package:shutter/src/run/manifest.dart';
import 'package:test/test.dart';

import '../helpers.dart';

void main() {
  const full = Shot(
    id: 'a.0',
    status: ShotStatus.error,
    name: 'A',
    file: 'lib/a.dart',
    line: 3,
    size: (200, 56.5),
    brightness: 'dark',
    textScaleFactor: 1.5,
    png: 'a.0.png',
    error: 'boom',
    at: 'lib/b.dart:1:2',
  );

  test('Shot JSON round trip, integral sizes as ints', () {
    final json = full.toJson();
    // `200 == 200.0` in Dart, so compare the encoded text.
    expect(jsonEncode(json['size']), '[200,56.5]');
    expect(jsonEncode(Shot.fromJson(json).toJson()), jsonEncode(json));
    const bare = Shot(id: 'b.0', status: ShotStatus.ok, name: 'b');
    expect(bare.toJson(), {'id': 'b.0', 'status': 'ok', 'name': 'b'});
    final back = Shot.fromJson(bare.toJson());
    expect(back.size, isNull);
    expect(back.location, isNull);
  });

  test('withError points at the preview and keeps everything else', () {
    final e = full.withError('font missing');
    expect(e.toJson(), {
      ...full.toJson(),
      'error': 'font missing',
      'at': 'lib/a.dart:3',
    });
  });

  test('RunManifest write / read round trip, error count, exit code', () {
    final dir = tempDir();
    const manifest = RunManifest(
      run: '20260918T101530Z',
      shots: [
        full,
        Shot(id: 'b.0', status: ShotStatus.ok, name: 'b'),
      ],
    );
    manifest.write(dir);
    final back = RunManifest.read(dir);
    expect(jsonEncode(back.toJson()), jsonEncode(manifest.toJson()));
    expect(back.toJson().keys, ['run', 'shots']);
    expect(back.exitCode, 2);
    expect(const RunManifest(run: 'r', shots: []).exitCode, 0);
  });

  test('the shell file round-trips; the default shell writes none', () {
    final dir = tempDir();
    const RunManifest(
      run: 'r',
      shots: [],
      setup: RunSetup(
        shell: (path: '.dart_tool/shutter/shell.dart', sha256: 'ab12'),
      ),
    ).write(dir);
    final back = RunManifest.read(dir);
    expect(back.setup.shell, (
      path: '.dart_tool/shutter/shell.dart',
      sha256: 'ab12',
    ));
    expect(back.toJson().keys, ['run', 'shell', 'shots']);
    expect(
      RunManifest.fromJson(const {'run': 'r', 'shots': []}).setup.shell,
      isNull,
    );
  });

  test('the actions and the capture round-trip; a plain run writes none', () {
    final dir = tempDir();
    const RunManifest(
      run: 'r',
      shots: [],
      setup: RunSetup(
        actions: ['tap text:Open', 'press key:save'],
        screen: true,
        viewport: (390, 844.5),
        keyboard: 336,
        keyboardTint: 0x809E9E9E,
        networkImages: {
          'https://example.com/a.png': (path: 'test/a.png', sha256: 'cd34'),
        },
        semantics: true,
        platform: ShotPlatform.ios,
        pixelRatio: 2.625,
        safeArea: (59, 34.5),
        brightness: ShotBrightness.dark,
        textScale: 1.3,
        locale: 'ja-JP',
      ),
    ).write(dir);
    final back = RunManifest.read(dir);
    final setup = back.setup;
    expect(setup.actions, ['tap text:Open', 'press key:save']);
    expect((setup.screen, setup.viewport), (true, (390.0, 844.5)));
    expect(setup.keyboard, 336.0);
    expect(setup.keyboardTint, 0x809E9E9E);
    expect(setup.networkImages, {
      'https://example.com/a.png': (path: 'test/a.png', sha256: 'cd34'),
    });
    expect(setup.semantics, isTrue);
    expect(setup.platform, ShotPlatform.ios);
    expect(setup.pixelRatio, 2.625);
    expect(setup.safeArea, (59.0, 34.5));
    expect((setup.brightness, setup.textScale), (ShotBrightness.dark, 1.3));
    expect(setup.locale, 'ja-JP');
    expect(back.toJson().keys, [
      'run',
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
      'shots',
    ]);
    expect(back.toJson()['keyboard_tint'], '#809E9E9E');
    expect(jsonEncode(back.toJson()['viewport']), '[390,844.5]');
    expect(jsonEncode(back.toJson()['keyboard']), '336');
    expect(back.toJson()['image'], 'semantics');
    expect(back.toJson()['platform'], 'ios');
    expect(back.toJson()['pixel_ratio'], 2.625);
    expect(jsonEncode(back.toJson()['safe_area']), '[59,34.5]');
    expect(back.toJson()['brightness'], 'dark');
    expect(back.toJson()['text_scale'], 1.3);
    final plain = RunManifest.fromJson(const {'run': 'r', 'shots': []});
    expect(plain.toJson().keys, ['run', 'shots']);
    expect(plain.setup.actions, isEmpty);
    expect((plain.setup.screen, plain.setup.viewport), (false, null));
    expect(plain.setup.keyboard, isNull);
    expect(plain.setup.keyboardTint, isNull);
    expect(plain.setup.networkImages, isEmpty);
    expect(plain.setup.semantics, isFalse);
    expect(plain.setup.platform, ShotPlatform.android);
    expect(plain.setup.pixelRatio, defaultPixelRatio);
    expect(plain.setup.safeArea, isNull);
    expect(
      (plain.setup.brightness, plain.setup.textScale),
      (ShotBrightness.light, 1),
    );
    expect(plain.setup.locale, isNull);
  });
}
