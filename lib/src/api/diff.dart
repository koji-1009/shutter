/// @docImport '../run/shot_run.dart';
/// @docImport '../shutter_exception.dart';
library;

import '../context.dart';
import '../diff/run_diff.dart';
import 'compare.dart';
import 'diff_types.dart';

/// Compares two runs of the Flutter project at or above [projectDir]
/// pixel by pixel, by shot id, as `shutter diff` does. [before] and
/// [after] each name a run: a run directory (relative to [projectDir], or
/// absolute) such as [ShotRun.dir], a run id, `latest`, or `latest~N` for
/// the run N before it.
///
/// With [images], an image marking the differing pixels of each entry with
/// both images whose pixels differ is written; with [composite], a sheet
/// for each entry that has something to show. Both go into a new directory
/// under `.dart_tool/shutter/diffs/`.
///
/// Changes are the result, not an error. Throws a [ShutterException] when
/// a run is not found, or a [DiffComposite.title] is asked for and there
/// is no Flutter SDK to draw it.
Future<ShotDiff> diff(
  String projectDir,
  String before,
  String after, {
  bool images = false,
  DiffComposite? composite,
}) => compare(
  ShutterContext(workingDirectory: projectDir),
  before,
  after,
  images: images,
  composite: composite,
);
