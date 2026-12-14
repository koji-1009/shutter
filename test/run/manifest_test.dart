import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shutter/src/run/interaction.dart';
import 'package:shutter/src/run/logical_size.dart';
import 'package:shutter/src/run/manifest.dart';
import 'package:shutter/src/run/setup.dart';
import 'package:shutter/src/run/shot_run.dart';
import 'package:test/test.dart';

import '../helpers.dart';

void main() {
  late String dir;

  setUp(() => dir = tempDir());

  /// `manifest.json` in [dir], as written.
  Map<String, Object?> written() =>
      jsonDecode(File(p.join(dir, manifestFileName)).readAsStringSync())
          as Map<String, Object?>;

  /// Writes a run of [shots] shot with [setup] into [dir] and reads it
  /// back.
  ShotRun roundTrip({
    List<ShotResult> shots = const [],
    ShotSetup setup = const ShotSetup(),
  }) {
    final run = ShotRun(id: 'r', dir: dir, shots: shots, setup: setup);
    writeRun(run);
    final back = readRun(dir);
    expect(back, run);
    return back;
  }

  test('shots round-trip, their PNGs file names in the manifest and '
      'integral sizes as ints', () {
    final full = ShotResult(
      id: 'a.0',
      status: ShotStatus.error,
      name: 'A',
      file: 'lib/a.dart',
      line: 3,
      size: const LogicalSize(200, 56.5),
      brightness: 'dark',
      textScaleFactor: 1.5,
      png: p.join(dir, 'a.0.png'),
      error: 'boom',
      at: 'lib/b.dart:1:2',
    );
    const bare = ShotResult(id: 'b.0', status: ShotStatus.ok, name: 'b');
    final back = roundTrip(shots: [full, bare]);
    final [fullJson, bareJson] = written()['shots']! as List<Object?>;
    // `200 == 200.0` in Dart, so compare the encoded text.
    expect(
      jsonEncode(fullJson),
      '{"id":"a.0","status":"error","file":"lib/a.dart","line":3,'
      '"name":"A","size":[200,56.5],"brightness":"dark",'
      '"text_scale_factor":1.5,"png":"a.0.png","error":"boom",'
      '"at":"lib/b.dart:1:2"}',
    );
    expect(bareJson, {'id': 'b.0', 'status': 'ok', 'name': 'b'});
    expect(back.shots.first.location, 'lib/a.dart:3');
    expect(back.shots.last.location, isNull);
    expect(back.hasErrors, isTrue);
    expect(written().keys, ['run', 'shots']);
  });

  test('the shell file round-trips; the default shell writes none', () {
    final back = roundTrip(
      setup: const ShotSetup(
        shell: ShotFile('.dart_tool/shutter/shell.dart', sha256: 'ab12'),
      ),
    );
    expect(
      back.setup.shell,
      const ShotFile('.dart_tool/shutter/shell.dart', sha256: 'ab12'),
    );
    expect(written().keys, ['run', 'shell', 'shots']);
    expect(roundTrip().setup.shell, isNull);
  });

  test('every setting round-trips; a plain run writes none', () {
    const setup = ShotSetup(
      actions: [
        ShotAction.tap(.text('Open')),
        ShotAction.enter(.key('name'), 'Koji'),
        ShotAction.press(.key('save')),
      ],
      capture: ScreenCapture(viewport: LogicalSize(390, 844.5)),
      keyboard: Keyboard(336, tint: 0x809E9E9E),
      networkImages: {
        'https://example.com/a.png': ShotFile('test/a.png', sha256: 'cd34'),
      },
      semantics: true,
      platform: ShotPlatform.ios,
      pixelRatio: 2.625,
      safeArea: SafeAreaInsets(top: 59, bottom: 34.5),
      brightness: ShotBrightness.dark,
      textScale: 1.3,
      locale: 'ja-JP',
    );
    roundTrip(setup: setup);
    final json = written();
    expect(json['actions'], [
      'tap text:Open',
      'enter key:name=Koji',
      'press key:save',
    ]);
    expect(json.keys, [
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
    expect(json['keyboard_tint'], '#809E9E9E');
    expect(jsonEncode(json['viewport']), '[390,844.5]');
    expect(jsonEncode(json['keyboard']), '336');
    expect(json['image'], 'semantics');
    expect(json['capture'], 'screen');
    expect(json['platform'], 'ios');
    expect(json['pixel_ratio'], 2.625);
    expect(jsonEncode(json['safe_area']), '[59,34.5]');
    expect(json['brightness'], 'dark');
    expect(json['text_scale'], 1.3);

    expect(roundTrip().setup, const ShotSetup());
    expect(written().keys, ['run', 'shots']);

    // The screen without a viewport, a keyboard without a tint.
    roundTrip(
      setup: const ShotSetup(capture: ScreenCapture(), keyboard: Keyboard(300)),
    );
    expect(written().keys, ['run', 'capture', 'keyboard', 'shots']);
  });
}
