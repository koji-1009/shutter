import '../context.dart';
import '../engine/progress.dart';
import '../run/manifest.dart';
import '../run/setup.dart';
import '../shutter_exception.dart';
import 'results.dart';
import 'shoot.dart';
import 'shot_types.dart';

/// Shoots [subject] with [setup] in the Flutter project at or above
/// [projectDir] into a new run, as `shutter shot`, or `shutter semantics`
/// with [ShotSetup.semantics]. Relative paths, of preview files, imports,
/// and the files of [setup], are relative to [projectDir]; the current
/// directory plays no part.
///
/// A shot that fails to render is a [ShotStatus.error] in the returned
/// run. A run that cannot be shot throws a [ShutterException] instead,
/// leaving the project as it was: no Flutter SDK, arguments that do not
/// fit together, a missing file, or a project that cannot render.
///
/// - [settle]: pumped once before capture, and again, in 16 ms frames,
///   after each action.
/// - [onProgress]: told of what the run is doing as it does it.
Future<ShotRun> shot(
  String projectDir,
  ShotSubject subject, {
  ShotSetup setup = const ShotSetup(),
  Duration settle = defaultSettle,
  void Function(ShotProgress event)? onProgress,
}) => shoot(
  ShutterContext(workingDirectory: projectDir),
  subject,
  setup: setup,
  settle: settle,
  onProgress: onProgress,
).then(shotRun);
