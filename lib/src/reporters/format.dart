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

/// `{path: ..., sha256: ...}`, or `default` for the default shell.
String formatShell(ShellFile? shell) => switch (shell) {
  final shell? => formatFile(shell),
  null => 'default',
};

/// `"#FF9E9E9E"`, or `none` for a run shot without `--keyboard-tint`.
String formatKeyboardTint(int? tint) => switch (tint) {
  final argb? => yamlScalar(colorHex(argb)),
  null => 'none',
};

/// `{<url>: {path: ..., sha256: ...}}`, or `none` for a run shot without
/// `--network-image`.
String formatNetworkImages(Map<String, RecordedFile> images) {
  if (images.isEmpty) return 'none';
  final entries = [
    for (final MapEntry(:key, :value) in images.entries)
      '${yamlScalar(key)}: ${formatFile(value)}',
  ];
  return '{${entries.join(', ')}}';
}

/// `["tap text:Save", "press key:ok"]`.
String formatActions(List<String> actions) =>
    '[${actions.map(yamlScalar).join(', ')}]';

/// `screen` or `preview`.
String formatCapture(bool screen) => screen ? 'screen' : 'preview';

/// `[390, 844]`, or `default` for the viewport the preview's size gives.
String formatViewport((double, double)? viewport) => switch (viewport) {
  final size? => formatSize(size),
  null => 'default',
};

/// `336`, or `none` for a run shot without `--keyboard`.
String formatKeyboard(double? keyboard) => switch (keyboard) {
  final height? => formatNumber(height),
  null => 'none',
};

/// `[59, 34]`, top and bottom, or `none` for a run shot without
/// `--safe-area`.
String formatSafeArea((double, double)? safeArea) => switch (safeArea) {
  final insets? => formatSize(insets),
  null => 'none',
};

/// `ja-JP`, or `default` for a run shot without `--locale`.
String formatLocale(String? locale) => switch (locale) {
  // Quoted when YAML would read it otherwise: `no` (Norwegian) is false.
  final tag? => yamlScalar(tag),
  null => 'default',
};

/// `semantics` for a run of `shutter semantics`, else `paint`.
String formatImage(bool semantics) => semantics ? 'semantics' : 'paint';

/// One field of a run's setup in a report: its key, its value as the
/// report writes it, and whether that is the setup's default.
typedef SetupField = ({String key, String value, bool isDefault});

/// The fields of [setup] a report writes, in the order it writes them.
List<SetupField> setupFields(RunSetup setup) => [
  (
    key: 'image',
    value: formatImage(setup.semantics),
    isDefault: !setup.semantics,
  ),
  (
    key: 'platform',
    value: setup.platform.name,
    isDefault: setup.platform == ShotPlatform.android,
  ),
  (
    key: 'pixel_ratio',
    value: formatNumber(setup.pixelRatio),
    isDefault: setup.pixelRatio == defaultPixelRatio,
  ),
  (
    key: 'safe_area',
    value: formatSafeArea(setup.safeArea),
    isDefault: setup.safeArea == null,
  ),
  (
    key: 'brightness',
    value: setup.brightness.name,
    isDefault: setup.brightness == ShotBrightness.light,
  ),
  (
    key: 'text_scale',
    value: formatNumber(setup.textScale),
    isDefault: setup.textScale == 1,
  ),
  (
    key: 'locale',
    value: formatLocale(setup.locale),
    isDefault: setup.locale == null,
  ),
  (
    key: 'actions',
    value: formatActions(setup.actions),
    isDefault: setup.actions.isEmpty,
  ),
  (
    key: 'capture',
    value: formatCapture(setup.screen),
    isDefault: !setup.screen,
  ),
  (
    key: 'viewport',
    value: formatViewport(setup.viewport),
    isDefault: setup.viewport == null,
  ),
  (
    key: 'keyboard',
    value: formatKeyboard(setup.keyboard),
    isDefault: setup.keyboard == null,
  ),
  (
    key: 'keyboard_tint',
    value: formatKeyboardTint(setup.keyboardTint),
    isDefault: setup.keyboardTint == null,
  ),
  (
    key: 'network_images',
    value: formatNetworkImages(setup.networkImages),
    isDefault: setup.networkImages.isEmpty,
  ),
];

/// The lines of the [setupFields] of a run's [setup] that are not the
/// default.
void writeSetup(StringBuffer body, RunSetup setup) {
  for (final (:key, :value, :isDefault) in setupFields(setup)) {
    if (!isDefault) body.writeln('$key: $value');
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
