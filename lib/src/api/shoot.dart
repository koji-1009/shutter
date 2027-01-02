/// @docImport 'shot.dart';
library;

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../context.dart';
import '../engine/engine.dart';
import '../engine/progress.dart';
import '../engine/widget_shot.dart';
import '../interrupted.dart';
import '../numbers.dart';
import '../project/flutter_sdk.dart';
import '../project/project.dart';
import '../run/interaction.dart';
import '../run/locale_codes.dart';
import '../run/logical_size.dart';
import '../run/manifest.dart';
import '../run/setup.dart';
import '../run/shot_run.dart';
import '../run/timestamp_id.dart';
import '../scan/candidate.dart';
import '../scan/scanner.dart';
import '../shutter_exception.dart';
import 'shot_types.dart';

/// How long a run waits for each preview to settle unless told
/// otherwise.
const defaultSettle = Duration(milliseconds: 300);

/// Shoots [subject] with [setup] as [shot] does, in the project at or
/// above the working directory of [context], which relative paths are
/// relative to. Returns the new run, its manifest written. Throws a
/// [ShutterException], leaving the project as it was, when the run cannot
/// be shot. `shutter shot` reports the run; [shot] returns it.
Future<ShotRun> shoot(
  ShutterContext context,
  ShotSubject subject, {
  ShotSetup setup = const ShotSetup(),
  Duration settle = defaultSettle,
  void Function(ShotProgress event)? onProgress,
}) async {
  final checked = _check(subject, setup, settle);
  final imagePaths = {
    for (final MapEntry(key: url, value: file) in setup.networkImages.entries)
      url: _networkImageFile(context, url, file.path),
  };
  final project = context.project();
  requireFlutterTest(project);
  final shellPath = _shell(context, project, setup.shell?.path);
  final sdk = context.sdk();
  final (paths, widget) = _resolve(
    context,
    project,
    subject,
    widgetSize: checked.widgetSize,
  );
  final libraries = await _scan(project, sdk, paths, onProgress);
  // Hashed before rendering, so the record is the file that was shot.
  final recorded = ShotSetup(
    shell: shellPath == null ? null : _record(project, shellPath),
    actions: setup.actions,
    capture: setup.capture,
    keyboard: setup.keyboard,
    networkImages: {
      for (final MapEntry(key: url, value: path) in imagePaths.entries)
        url: _record(project, path),
    },
    semantics: setup.semantics,
    platform: setup.platform,
    pixelRatio: setup.pixelRatio,
    safeArea: setup.safeArea,
    brightness: setup.brightness,
    textScale: setup.textScale,
    locale: checked.locale,
  );
  final runDir = createTimestampDir(project.runsDir, context.clock());
  final engine = context.engineFactory(sdk);
  try {
    // The engine ends what it waits for at a signal; one that arrives in
    // between must not end this process before the cleanup.
    return await interruptible(context.signals, () async {
      final shots = await engine.capture(
        CaptureRequest(
          project: project,
          libraries: libraries,
          runDir: runDir,
          settleMs: settle.inMilliseconds,
          widget: widget,
          setup: recorded,
          onProgress: onProgress,
        ),
      );
      final run = ShotRun(
        id: p.basename(runDir),
        dir: runDir,
        shots: [...shots]..sort(bySource),
        setup: recorded,
      );
      writeRun(run);
      return run;
    }, stop: (_) {});
  } on Interrupted {
    // Without a manifest it is no run, and `prune` would leave it as one
    // still being shot.
    deleteTimestampDir(runDir);
    rethrow;
  }
}

/// [subject], [setup], and [settle] checked on their own, before
/// anything is read: the locale's language tag, and the widget's size
/// in the form the engine takes it. Throws a usage error for a value out
/// of range, or values that do not go together.
({String? locale, (double, double)? widgetSize}) _check(
  ShotSubject subject,
  ShotSetup setup,
  Duration settle,
) {
  final ShotSetup(
    :actions,
    :capture,
    :keyboard,
    :pixelRatio,
    :safeArea,
    :textScale,
    :locale,
    :semantics,
  ) = setup;
  if (settle.isNegative) {
    throw ShutterException.usage('settle must not be negative ($settle).');
  }
  if (!(pixelRatio > 0 && pixelRatio.isFinite)) {
    throw ShutterException.usage(
      'pixel ratio must be > 0 and finite (got ${formatNumber(pixelRatio)}).',
    );
  }
  if (safeArea case SafeAreaInsets(:final top, :final bottom)
      when !(top >= 0 && bottom >= 0 && top.isFinite && bottom.isFinite)) {
    throw ShutterException.usage(
      'safe area insets must be logical sizes ≥ 0 (got $safeArea).',
    );
  }
  if (!(textScale > 0 && textScale.isFinite)) {
    throw ShutterException.usage(
      'text scale must be > 0 and finite (got ${formatNumber(textScale)}).',
    );
  }
  final tag = locale == null ? null : languageTag(localeCodes(locale));
  _checkActions(actions);
  if (capture case ScreenCapture(:final viewport?)) {
    _size(viewport, 'viewport');
  }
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
    WidgetExpression(:final LogicalSize size) => _size(size, 'widget size'),
    _ => null,
  };
  return (locale: tag, widgetSize: widgetSize);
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
ShotFile _record(Project project, String path) => ShotFile(
  project.shown(path),
  sha256: sha256.convert(File(path).readAsBytesSync()).toString(),
);
