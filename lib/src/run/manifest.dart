import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../numbers.dart';
import 'interaction.dart';
import 'logical_size.dart';
import 'setup.dart';
import 'shot_run.dart';

/// File name of a run's manifest.
const manifestFileName = 'manifest.json';

/// The run in [dir], as its `manifest.json` records it.
ShotRun readRun(String dir) {
  final json = jsonDecode(
    File(p.join(dir, manifestFileName)).readAsStringSync(),
  ) as Map<String, Object?>;
  return ShotRun(
    id: json['run'] as String,
    dir: dir,
    shots: [
      for (final shot in json['shots'] as List<Object?>)
        shotFromJson(shot as Map<String, Object?>, dir: dir),
    ],
    setup: _setupFromJson(json),
  );
}

/// Writes the `manifest.json` of [run] into its directory, as indented
/// JSON.
void writeRun(ShotRun run) {
  final json = {
    'run': run.id,
    ..._setupToJson(run.setup),
    'shots': [for (final shot in run.shots) _shotToJson(shot, dir: run.dir)],
  };
  File(
    p.join(run.dir, manifestFileName),
  ).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(json)}\n');
}

/// The shot [json] records, as the manifest and the harness write it: its
/// PNG a file name inside the run directory [dir].
ShotResult shotFromJson(Map<String, Object?> json, {required String dir}) =>
    ShotResult(
      id: json['id'] as String,
      status: ShotStatus.values.byName(json['status'] as String),
      file: json['file'] as String?,
      line: json['line'] as int?,
      name: json['name'] as String,
      size: switch (json['size']) {
        [final num w, final num h] => LogicalSize(w.toDouble(), h.toDouble()),
        _ => null,
      },
      brightness: json['brightness'] as String?,
      textScaleFactor: (json['text_scale_factor'] as num?)?.toDouble(),
      png: switch (json['png']) {
        final String png => p.join(dir, png),
        _ => null,
      },
      error: json['error'] as String?,
      at: json['at'] as String?,
    );

Map<String, Object?> _shotToJson(ShotResult shot, {required String dir}) => {
  'id': shot.id,
  'status': shot.status.name,
  'file': ?shot.file,
  'line': ?shot.line,
  'name': shot.name,
  if (shot.size case LogicalSize(:final width, :final height)?)
    'size': [jsonNumber(width), jsonNumber(height)],
  'brightness': ?shot.brightness,
  'text_scale_factor': ?shot.textScaleFactor,
  if (shot.png case final png?) 'png': p.relative(png, from: dir),
  'error': ?shot.error,
  'at': ?shot.at,
};

/// [argb] as `#AARRGGBB`.
String colorHex(int argb) =>
    '#${argb.toRadixString(16).padLeft(8, '0').toUpperCase()}';

/// The setup a manifest's [json] records; a field it omits is the
/// default.
ShotSetup _setupFromJson(Map<String, Object?> json) {
  const plain = ShotSetup();
  return ShotSetup(
    shell: _file(json['shell']),
    actions: [
      for (final label in (json['actions'] as List<Object?>?) ?? const [])
        parseAction(label as String)!,
    ],
    capture: json['capture'] == const ScreenCapture().name
        ? ScreenCapture(
            viewport: switch (json['viewport']) {
              [final num w, final num h] => LogicalSize(
                w.toDouble(),
                h.toDouble(),
              ),
              _ => null,
            },
          )
        : const PreviewCapture(),
    keyboard: switch (json['keyboard']) {
      final num height => Keyboard(
        height.toDouble(),
        tint: switch (json['keyboard_tint']) {
          final String hex => int.parse(hex.substring(1), radix: 16),
          _ => null,
        },
      ),
      _ => null,
    },
    networkImages: {
      for (final MapEntry(:key, :value)
          in ((json['network_images'] as Map<String, Object?>?) ?? {}).entries)
        key: ?_file(value),
    },
    semantics: json['image'] == imageName(semantics: true),
    platform: switch (json['platform']) {
      final String name => ShotPlatform.values.byName(name),
      _ => plain.platform,
    },
    pixelRatio: (json['pixel_ratio'] as num?)?.toDouble() ?? plain.pixelRatio,
    safeArea: switch (json['safe_area']) {
      [final num top, final num bottom] => SafeAreaInsets(
        top: top.toDouble(),
        bottom: bottom.toDouble(),
      ),
      _ => null,
    },
    brightness: switch (json['brightness']) {
      final String name => ShotBrightness.values.byName(name),
      _ => plain.brightness,
    },
    textScale: (json['text_scale'] as num?)?.toDouble() ?? plain.textScale,
    locale: json['locale'] as String?,
  );
}

/// The manifest fields of [setup], in the manifest's order; a field that
/// is the default is omitted.
Map<String, Object?> _setupToJson(ShotSetup setup) {
  const plain = ShotSetup();
  return {
    if (setup.semantics) 'image': imageName(semantics: true),
    if (setup.shell case final shell?) 'shell': _fileJson(shell),
    if (setup.platform != plain.platform) 'platform': setup.platform.name,
    if (setup.pixelRatio != plain.pixelRatio)
      'pixel_ratio': jsonNumber(setup.pixelRatio),
    if (setup.safeArea case SafeAreaInsets(:final top, :final bottom)?)
      'safe_area': [jsonNumber(top), jsonNumber(bottom)],
    if (setup.brightness != plain.brightness)
      'brightness': setup.brightness.name,
    if (setup.textScale != plain.textScale)
      'text_scale': jsonNumber(setup.textScale),
    'locale': ?setup.locale,
    if (setup.actions.isNotEmpty)
      'actions': [for (final action in setup.actions) action.label],
    if (setup.capture case final ScreenCapture capture) ...{
      'capture': capture.name,
      if (capture.viewport case LogicalSize(:final width, :final height)?)
        'viewport': [jsonNumber(width), jsonNumber(height)],
    },
    if (setup.keyboard case Keyboard(:final height, :final tint)?) ...{
      'keyboard': jsonNumber(height),
      if (tint != null) 'keyboard_tint': colorHex(tint),
    },
    if (setup.networkImages.isNotEmpty)
      'network_images': {
        for (final MapEntry(:key, :value) in setup.networkImages.entries)
          key: _fileJson(value),
      },
  };
}

ShotFile? _file(Object? json) => switch (json) {
  {'path': final String path, 'sha256': final String sha256} => ShotFile(
    path,
    sha256: sha256,
  ),
  _ => null,
};

Map<String, Object?> _fileJson(ShotFile file) => {
  'path': file.path,
  'sha256': ?file.sha256,
};
