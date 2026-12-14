import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../cli/context.dart';
import '../engine/engine.dart';
import '../engine/interaction.dart';
import '../engine/progress.dart';
import '../engine/widget_shot.dart';
import '../project/flutter_sdk.dart';
import '../project/project.dart';
import '../reporters/format.dart';
import '../run/manifest.dart';
import '../run/run_store.dart';
import '../run/timestamp_id.dart';
import '../scan/candidate.dart';
import '../scan/scanner.dart';
import '../shutter_exception.dart';
import 'locale_codes.dart';
import 'shot.dart';

/// What [shoot] shoots a subject with: the arguments of [shot] besides
/// the project directory and the subject, as [shot] documents them.
class const ShotOptions({
  final Duration settle = const Duration(milliseconds: 300),
  final String? shell,
  final List<ShotAction> actions = const [],
  final ShotCapture capture = const PreviewCapture(),
  final Keyboard? keyboard,
  final Map<String, String> networkImages = const {},
  final ShotPlatform platform = ShotPlatform.android,
  final double pixelRatio = defaultPixelRatio,
  final SafeAreaInsets? safeArea,
  final ShotBrightness brightness = ShotBrightness.light,
  final double textScale = 1,
  final String? locale,
  final bool semantics = false,
  final void Function(ShotProgress event)? onProgress,
});

/// Shoots [subject] with [options] as [shot] does, in the project at or
/// above the working directory of [context], which relative paths are
/// relative to. Returns the new run, its manifest written. Throws a
/// [ShutterException], leaving the project as it was, when the run cannot
/// be shot. `shutter shot` reports the run; [shot] returns it as a
/// [ShotRun].
Future<StoredRun> shoot(
  ShutterContext context,
  ShotSubject subject, [
  ShotOptions options = const ShotOptions(),
]) async {
  final checked = _check(subject, options);
  final imagePaths = {
    for (final MapEntry(key: url, value: file) in options.networkImages.entries)
      url: _networkImageFile(context, url, file),
  };
  final project = context.project();
  requireFlutterTest(project);
  final shellPath = _shell(context, project, options.shell);
  final sdk = context.sdk();
  final (paths, widget) = _resolve(
    context,
    project,
    subject,
    widgetSize: checked.widgetSize,
  );
  final libraries = await _scan(project, sdk, paths, options.onProgress);
  // Hashed before rendering, so the record is the file that was shot.
  final shellRecord = shellPath == null ? null : _record(project, shellPath);
  final setup = RunSetup(
    actions: [for (final action in options.actions) action.label],
    screen: options.capture is ScreenCapture,
    viewport: checked.viewport,
    keyboard: options.keyboard?.height,
    keyboardTint: options.keyboard?.tint,
    networkImages: {
      for (final MapEntry(key: url, value: path) in imagePaths.entries)
        url: _record(project, path),
    },
    semantics: options.semantics,
    platform: options.platform,
    pixelRatio: options.pixelRatio,
    safeArea: checked.safeArea,
    brightness: options.brightness,
    textScale: options.textScale,
    locale: switch (checked.locale) {
      final codes? => languageTag(codes),
      null => null,
    },
  );
  final runDir = createTimestampDir(project.runsDir, context.clock());
  final engine = context.engineFactory(sdk);
  final shots = await engine.capture(
    CaptureRequest(
      project: project,
      libraries: libraries,
      runDir: runDir,
      settleMs: options.settle.inMilliseconds,
      widget: widget,
      shell: shellPath,
      setup: setup,
      actions: options.actions,
      networkImages: imagePaths,
      locale: checked.locale,
      onProgress: options.onProgress,
    ),
  );
  final manifest = RunManifest(
    run: p.basename(runDir),
    shots: [...shots]..sort(Shot.bySource),
    shell: shellRecord,
    setup: setup,
  )..write(runDir);
  return StoredRun(runDir, manifest);
}

/// [subject] and [options] checked on their own, before anything is
/// read: the safe area insets, the locale codes, the viewport, and the
/// widget's size, in the form the engine takes them. Throws a usage error
/// for a value out of range, or values that do not go together.
({
  (double, double)? safeArea,
  (String, String?, String?)? locale,
  (double, double)? viewport,
  (double, double)? widgetSize,
})
_check(ShotSubject subject, ShotOptions options) {
  final ShotOptions(
    :settle,
    :actions,
    :capture,
    :keyboard,
    :pixelRatio,
    :safeArea,
    :textScale,
    :locale,
    :semantics,
  ) = options;
  if (settle.isNegative) {
    throw ShutterException.usage('settle must not be negative ($settle).');
  }
  if (!(pixelRatio > 0 && pixelRatio.isFinite)) {
    throw ShutterException.usage(
      'pixel ratio must be > 0 and finite (got ${formatNumber(pixelRatio)}).',
    );
  }
  final insets = switch (safeArea) {
    SafeAreaInsets(:final top, :final bottom)
        when top >= 0 && bottom >= 0 && top.isFinite && bottom.isFinite =>
      (top, bottom),
    final safeArea? => throw ShutterException.usage(
      'safe area insets must be logical sizes ≥ 0 (got $safeArea).',
    ),
    null => null,
  };
  if (!(textScale > 0 && textScale.isFinite)) {
    throw ShutterException.usage(
      'text scale must be > 0 and finite (got ${formatNumber(textScale)}).',
    );
  }
  final codes = locale == null ? null : localeCodes(locale);
  _checkActions(actions);
  final viewport = switch (capture) {
    ScreenCapture(:final viewport?) => _size(viewport, 'viewport'),
    _ => null,
  };
  if (keyboard != null) _checkKeyboard(keyboard, semantics: semantics);
  final widgetSize = switch (subject) {
    PreviewFiles(:final files) when files.isEmpty =>
      throw ShutterException.usage('PreviewFiles names no file.'),
    // A width alone: the height the widget's own, as in a list.
    WidgetExpression(size: LogicalSize(:final width, height: double.infinity))
        when width > 0 && width.isFinite =>
      (width, double.infinity),
    WidgetExpression(
      size: final LogicalSize size && LogicalSize(height: double.infinity),
    ) =>
      throw ShutterException.usage(
        'widget width must be > 0 and finite (got $size).',
      ),
    WidgetExpression(size: final LogicalSize size) => _size(
      size,
      'widget size',
    ),
    _ => null,
  };
  return (
    safeArea: insets,
    locale: codes,
    viewport: viewport,
    widgetSize: widgetSize,
  );
}

/// The preview files [subject] names, or the widget it is, its imports
/// resolved: each a file under `lib/` that must exist, relative to the
/// working directory of [context]. [widgetSize] is the checked size of a
/// widget expression.
(List<String>, WidgetShot?) _resolve(
  ShutterContext context,
  Project project,
  ShotSubject subject, {
  required (double, double)? widgetSize,
}) => switch (subject) {
  PreviewFiles(:final files) => (
    [
      for (final file in files)
        _libFile(context, project, file, 'preview file'),
    ],
    null,
  ),
  WidgetExpression(:final expression, :final imports, :final size) => (
    const <String>[],
    WidgetShot(
      source: expression,
      imports: [
        'package:flutter/widgets.dart',
        for (final import in imports)
          import.startsWith('package:')
              ? import
              : project.packageUri(
                  _libFile(context, project, import, 'import'),
                ),
      ],
      size: widgetSize,
      unbounded: size is UnboundedSize,
    ),
  ),
};

/// The libraries of the preview files at [paths], telling [onProgress]
/// the scan started. Throws when a file holds no preview.
Future<List<SourceLibrary>> _scan(
  Project project,
  FlutterSdk sdk,
  List<String> paths,
  void Function(ShotProgress event)? onProgress,
) async {
  if (paths.isNotEmpty) {
    onProgress?.call(ScanStarted([...paths.map(project.relative)]));
  }
  final libraries = await Scanner(
    project,
    sdkPath: sdk.dartSdkPath,
  ).scan(paths);
  final found = {
    for (final library in libraries)
      for (final c in library.candidates) c.file,
  };
  for (final path in paths) {
    if (!found.contains(project.relative(path))) {
      throw ShutterException.noInput(
        '${project.relative(path)} has no @Preview.',
      );
    }
  }
  return libraries;
}

/// Throws unless each action names its widget, and at most one is held,
/// last.
void _checkActions(List<ShotAction> actions) {
  for (final action in actions) {
    if (action.target.value.isEmpty) {
      throw ShutterException.usage(
        '${action.label}: the action names no widget.',
      );
    }
  }
  final held = actions.where((action) => action.kind.held).length;
  if (held > 1 || (held == 1 && !actions.last.kind.held)) {
    throw ShutterException.usage(
      'Give at most one press, hover, or focus action, last: its state '
      'lasts through the capture.',
    );
  }
}

/// [size] as the engine takes it, when both dimensions are > 0 and
/// finite. [what] names it in errors.
(double, double) _size(LogicalSize size, String what) {
  if (size.width > 0 &&
      size.height > 0 &&
      size.width.isFinite &&
      size.height.isFinite) {
    return (size.width, size.height);
  }
  throw ShutterException.usage(
    '$what must be > 0 and finite in both dimensions (got $size).',
  );
}

/// Throws unless [keyboard] is > 0 and finite high, with a tint that is
/// an ARGB color and not asked of the semantics tree.
void _checkKeyboard(Keyboard keyboard, {required bool semantics}) {
  if (!(keyboard.height > 0 && keyboard.height.isFinite)) {
    throw ShutterException.usage(
      'keyboard height must be a logical size > 0 (got ${keyboard.height}).',
    );
  }
  if (keyboard.tint case final tint? when tint < 0 || tint > 0xFFFFFFFF) {
    throw ShutterException.usage(
      'keyboard tint must be an ARGB color, 0x00000000 to 0xFFFFFFFF '
      '(got 0x${tint.toRadixString(16)}).',
    );
  }
  if (semantics && keyboard.tint != null) {
    throw ShutterException.usage(
      'semantics draws no keyboard tint: the keyboard is not in the '
      'semantics tree.',
    );
  }
}

/// Absolute path of the file served for the `http` or `https` [url],
/// [file] resolved by [context], which must exist.
String _networkImageFile(ShutterContext context, String url, String file) {
  final uri = Uri.tryParse(url);
  if (uri == null ||
      !(uri.isScheme('http') || uri.isScheme('https')) ||
      uri.host.isEmpty) {
    throw ShutterException.usage(
      'network image URL $url must be http or https, with a host.',
    );
  }
  if (file.isEmpty) {
    throw ShutterException.usage('network image $url names no file.');
  }
  final path = context.resolve(file);
  if (!File(path).existsSync()) {
    throw ShutterException.noInput('network image file $file does not exist.');
  }
  return path;
}

/// The shell file to use: [shell], resolved by [context], which must
/// exist, else `<preview dir>/shell.dart` when present, else null.
String? _shell(ShutterContext context, Project project, String? shell) {
  if (shell == null) return project.shellPath;
  final path = context.resolve(shell);
  if (!File(path).existsSync()) {
    throw ShutterException.noInput('shell $shell does not exist.');
  }
  return path;
}

/// Absolute path of [path], resolved by [context], which must be a file
/// under `lib/`. [what] names it in errors.
String _libFile(
  ShutterContext context,
  Project project,
  String path,
  String what,
) {
  final resolved = context.resolve(path);
  if (!File(resolved).existsSync()) {
    throw ShutterException.noInput('$what $path does not exist.');
  }
  if (!p.isWithin(project.libDir, resolved)) {
    throw ShutterException.usage('$what must be under lib/ ($path).');
  }
  return resolved;
}

/// The manifest record of the file at [path], such as the shell file.
RecordedFile _record(Project project, String path) => (
  path: project.shown(path),
  sha256: sha256.convert(File(path).readAsBytesSync()).toString(),
);
