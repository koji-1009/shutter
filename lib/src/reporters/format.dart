import '../run/manifest.dart';
import 'yaml_scalar.dart';

/// `200` for integral values, `0.5` otherwise; `Infinity` and `NaN` as
/// they are.
String formatNumber(double value) =>
    value.isFinite ? jsonNumber(value).toString() : '$value';

/// `[200, 56]`.
String formatSize((double, double) size) =>
    '[${formatNumber(size.$1)}, ${formatNumber(size.$2)}]';

/// `{path: ..., sha256: ...}`.
String formatFile(RecordedFile file) =>
    '{path: ${yamlScalar(file.path)}, sha256: ${file.sha256}}';

/// The fields of [setup] a report writes, key to value as the report
/// writes it, in the order it writes them. Each prints differently from
/// its default, so a field is the default when it prints as
/// `const RunSetup()`'s does.
Map<String, String> setupFields(RunSetup setup) => {
  'shell': switch (setup.shell) {
    final shell? => formatFile(shell),
    null => 'default',
  },
  'image': setup.semantics ? 'semantics' : 'paint',
  'platform': setup.platform.name,
  'pixel_ratio': formatNumber(setup.pixelRatio),
  // Top and bottom.
  'safe_area': switch (setup.safeArea) {
    final insets? => formatSize(insets),
    null => 'none',
  },
  'brightness': setup.brightness.name,
  'text_scale': formatNumber(setup.textScale),
  'locale': switch (setup.locale) {
    // Quoted when YAML would read it otherwise: `no` (Norwegian) is false.
    final tag? => yamlScalar(tag),
    null => 'default',
  },
  'actions': '[${setup.actions.map(yamlScalar).join(', ')}]',
  'capture': setup.screen ? 'screen' : 'preview',
  // The default is the viewport the preview's size gives.
  'viewport': switch (setup.viewport) {
    final size? => formatSize(size),
    null => 'default',
  },
  'keyboard': switch (setup.keyboard) {
    final height? => formatNumber(height),
    null => 'none',
  },
  'keyboard_tint': switch (setup.keyboardTint) {
    final argb? => yamlScalar(colorHex(argb)),
    null => 'none',
  },
  'network_images': setup.networkImages.isEmpty
      ? 'none'
      : '{${[for (final MapEntry(:key, :value) in setup.networkImages.entries) '${yamlScalar(key)}: ${formatFile(value)}'].join(', ')}}',
};

/// The lines of the [setupFields] of a run's [setup] that are not the
/// default; the shell's always, `default` for the default shell.
void writeSetup(StringBuffer body, RunSetup setup) {
  final plain = setupFields(const RunSetup());
  for (final MapEntry(:key, :value) in setupFields(setup).entries) {
    if (key == 'shell' || value != plain[key]) body.writeln('$key: $value');
  }
}

/// `<key>: []` or `<key>:`, the list header of a report.
String listHeader(String key, int length) => length == 0 ? '$key: []' : '$key:';

/// The fields every report entry starts with: [shot]'s id, [status], and
/// what describes the shot.
void writeEntryHead(StringBuffer body, String status, Shot shot) {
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
void writeError(StringBuffer body, Shot shot) {
  if (shot.error case final error?) {
    body.writeln('    error: ${yamlScalar(error)}');
  }
  if (shot.at case final at?) body.writeln('    at: ${yamlScalar(at)}');
}
