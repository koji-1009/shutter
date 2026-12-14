import '../numbers.dart';
import '../run/logical_size.dart';
import '../run/manifest.dart';
import '../run/setup.dart';
import '../run/shot_run.dart';
import 'yaml_scalar.dart';

/// `[200, 56]`.
String formatSize(LogicalSize size) =>
    '[${formatNumber(size.width)}, ${formatNumber(size.height)}]';

/// `{path: ..., sha256: ...}`.
String formatFile(ShotFile file) =>
    '{path: ${yamlScalar(file.path)}, sha256: ${file.sha256}}';

/// The fields of [setup] a report writes, key to value as the report
/// writes it, in the order it writes them. A field is the default when
/// it prints as `const ShotSetup()`'s does.
Map<String, String> setupFields(ShotSetup setup) => {
  'shell': switch (setup.shell) {
    final shell? => formatFile(shell),
    null => 'default',
  },
  'image': setup.semantics ? 'semantics' : 'paint',
  'platform': setup.platform.name,
  'pixel_ratio': formatNumber(setup.pixelRatio),
  'safe_area': switch (setup.safeArea) {
    SafeAreaInsets(:final top, :final bottom)? =>
      '[${formatNumber(top)}, ${formatNumber(bottom)}]',
    null => 'none',
  },
  'brightness': setup.brightness.name,
  'text_scale': formatNumber(setup.textScale),
  'locale': switch (setup.locale) {
    // Quoted when YAML would read it otherwise: `no` (Norwegian) is false.
    final tag? => yamlScalar(tag),
    null => 'default',
  },
  'actions':
      '[${[for (final action in setup.actions) yamlScalar(action.label)].join(', ')}]',
  'capture': setup.capture is ScreenCapture ? 'screen' : 'preview',
  // The default is the viewport the preview's size gives.
  'viewport': switch (setup.capture) {
    ScreenCapture(:final viewport?) => formatSize(viewport),
    _ => 'default',
  },
  'keyboard': switch (setup.keyboard) {
    Keyboard(:final height)? => formatNumber(height),
    null => 'none',
  },
  'keyboard_tint': switch (setup.keyboard?.tint) {
    final argb? => yamlScalar(colorHex(argb)),
    null => 'none',
  },
  'network_images': setup.networkImages.isEmpty
      ? 'none'
      : '{${[for (final MapEntry(:key, :value) in setup.networkImages.entries) '${yamlScalar(key)}: ${formatFile(value)}'].join(', ')}}',
};

/// The lines of the [setupFields] of a run's [setup] that are not the
/// default; the shell's always, `default` for the default shell.
void writeSetup(StringBuffer body, ShotSetup setup) {
  final plain = setupFields(const ShotSetup());
  for (final MapEntry(:key, :value) in setupFields(setup).entries) {
    if (key == 'shell' || value != plain[key]) body.writeln('$key: $value');
  }
}

/// `<key>: []` or `<key>:`, the list header of a report.
String listHeader(String key, int length) => length == 0 ? '$key: []' : '$key:';

/// The fields every report entry starts with: [shot]'s id, [status], and
/// what describes the shot.
void writeEntryHead(StringBuffer body, String status, ShotResult shot) {
  body
    ..writeln('  - id: ${yamlScalar(shot.id)}')
    ..writeln('    status: $status')
    ..writeln('    name: ${yamlScalar(shot.name)}');
  if (shot.location case final location?) {
    body.writeln('    file: ${yamlScalar(location)}');
  }
  if (shot.size case final size?) {
    body.writeln('    size: ${formatSize(size)}');
  }
  if (shot.brightness case final brightness?) {
    body.writeln('    brightness: $brightness');
  }
  if (shot.textScaleFactor case final scale?) {
    body.writeln('    text_scale_factor: ${formatNumber(scale)}');
  }
}

/// `error` / `at` of [shot].
void writeError(StringBuffer body, ShotResult shot) {
  if (shot.error case final error?) {
    body.writeln('    error: ${yamlScalar(error)}');
  }
  if (shot.at case final at?) body.writeln('    at: ${yamlScalar(at)}');
}
