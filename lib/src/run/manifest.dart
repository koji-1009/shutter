import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../numbers.dart';
import 'interaction.dart';
import 'logical_size.dart';
import 'setup.dart';

/// File name of a run's manifest.
const manifestFileName = 'manifest.json';

/// Outcome of one shot.
enum ShotStatus { ok, error }

/// One captured (or failed) preview inside a run.
class const Shot({
  /// `<static>.<runtime>`; see `doc/manual.md` ("Ids").
  required final String id,
  required final ShotStatus status,

  /// `Preview.name`, else the declaration (`fn`, `Class.method`), else
  /// the `--widget` expression.
  required final String name,

  /// Project-relative path and 1-based line of the annotation.
  final String? file,
  final int? line,

  /// Logical size of the captured image.
  final (double, double)? size,

  /// `light` / `dark` when the preview sets `brightness`.
  final String? brightness,
  final double? textScaleFactor,

  /// File name of the PNG inside the run directory. Present on `error`
  /// shots too when rendering got far enough to paint.
  final String? png,

  /// First line of the first error.
  final String? error,

  /// `path:line:column` inside the project where the error points.
  final String? at,
}) {
  factory Shot.fromJson(Map<String, Object?> json) => Shot(
    id: json['id'] as String,
    status: ShotStatus.values.byName(json['status'] as String),
    file: json['file'] as String?,
    line: json['line'] as int?,
    name: json['name'] as String,
    size: switch (json['size']) {
      [final num w, final num h] => (w.toDouble(), h.toDouble()),
      _ => null,
    },
    brightness: json['brightness'] as String?,
    textScaleFactor: (json['text_scale_factor'] as num?)?.toDouble(),
    png: json['png'] as String?,
    error: json['error'] as String?,
    at: json['at'] as String?,
  );

  /// `file:line`, or just the file.
  String? get location =>
      file == null ? null : (line == null ? file : '$file:$line');

  /// This shot as an `error` shot pointing at its preview, keeping
  /// everything else.
  Shot withError(String error) => Shot(
    id: id,
    status: ShotStatus.error,
    file: file,
    line: line,
    name: name,
    size: size,
    brightness: brightness,
    textScaleFactor: textScaleFactor,
    png: png,
    error: error,
    at: location,
  );

  /// Source order: file, line, then id.
  static int bySource(Shot a, Shot b) {
    final byFile = (a.file ?? '').compareTo(b.file ?? '');
    if (byFile != 0) return byFile;
    final byLine = (a.line ?? 0).compareTo(b.line ?? 0);
    return byLine != 0 ? byLine : a.id.compareTo(b.id);
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'status': status.name,
    'file': ?file,
    'line': ?line,
    'name': name,
    if (size case (final w, final h)?) 'size': [jsonNumber(w), jsonNumber(h)],
    'brightness': ?brightness,
    'text_scale_factor': ?textScaleFactor,
    'png': ?png,
    'error': ?error,
    'at': ?at,
  };
}

/// [argb] as `#AARRGGBB`.
String colorHex(int argb) =>
    '#${argb.toRadixString(16).padLeft(8, '0').toUpperCase()}';

/// `manifest.json` of one run directory.
class const RunManifest({
  /// Run id (`YYYYMMDDTHHMMSSZ`, suffixed on collision).
  required final String run,
  required final List<Shot> shots,

  /// What the run did besides rendering, its files with their sha256.
  final ShotSetup setup = const ShotSetup(),
}) {
  factory RunManifest.fromJson(Map<String, Object?> json) => RunManifest(
    run: json['run'] as String,
    shots: [
      for (final shot in json['shots'] as List<Object?>)
        Shot.fromJson(shot as Map<String, Object?>),
    ],
    setup: _setupFromJson(json),
  );

  /// Reads `<dir>/manifest.json`.
  factory RunManifest.read(String dir) => RunManifest.fromJson(
    jsonDecode(File(p.join(dir, manifestFileName)).readAsStringSync())
        as Map<String, Object?>,
  );

  /// 0 when every shot is ok, 2 when any is an `error`.
  int get exitCode => shots.any((s) => s.status == ShotStatus.error) ? 2 : 0;

  Map<String, Object?> toJson() => {
    'run': run,
    ..._setupToJson(setup),
    'shots': [for (final shot in shots) shot.toJson()],
  };

  /// Writes `<dir>/manifest.json` as indented JSON.
  void write(String dir) => File(
    p.join(dir, manifestFileName),
  ).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(this)}\n');
}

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
    capture: json['capture'] == 'screen'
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
    semantics: json['image'] == 'semantics',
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
    if (setup.semantics) 'image': 'semantics',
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
    if (setup.capture case ScreenCapture(:final viewport)) ...{
      'capture': 'screen',
      if (viewport case LogicalSize(:final width, :final height)?)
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
