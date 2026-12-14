import 'package:path/path.dart' as p;

import '../diff/run_diff.dart';
import '../run/logical_size.dart';
import '../run/manifest.dart';
import '../run/run_store.dart';
import 'diff_types.dart';
import 'shot_types.dart';

/// [run] as [shot] returns it.
ShotRun shotRun(StoredRun run) => ShotRun(
  id: run.manifest.run,
  dir: run.dir,
  shots: [
    for (final shot in run.manifest.shots)
      shotResult(shot, png: run.pngPath(shot)),
  ],
);

/// [shot] as a [ShotResult], its PNG at the absolute path [png].
ShotResult shotResult(Shot shot, {required String? png}) => ShotResult(
  id: shot.id,
  status: shot.status,
  name: shot.name,
  file: shot.file,
  line: shot.line,
  size: logicalSize(shot.size),
  brightness: shot.brightness,
  textScaleFactor: shot.textScaleFactor,
  png: png,
  error: shot.error,
  at: shot.at,
);

/// [size], `(width, height)`, as a [LogicalSize].
LogicalSize? logicalSize((double, double)? size) => switch (size) {
  (final width, final height)? => LogicalSize(width, height),
  null => null,
};

/// [compared] as [diff] returns it.
ShotDiff shotDiff(
  ({RunDiff diff, String? dir, List<String> warnings}) compared,
) {
  final (:diff, :dir, :warnings) = compared;
  String? under(String? base, String? name) =>
      base == null || name == null ? null : p.join(base, name);
  return ShotDiff(
    before: diff.before,
    after: diff.after,
    beforeSetup: diff.beforeSetup,
    afterSetup: diff.afterSetup,
    dir: dir,
    entries: [
      for (final entry in diff.entries)
        ShotDiffEntry(
          status: entry.status,
          shot: shotResult(
            entry.shot,
            png: entry.status == DiffStatus.removed
                ? under(diff.before, entry.beforePng)
                : under(diff.after, entry.afterPng),
          ),
          diffRatio: entry.diffRatio,
          beforeSize: logicalSize(entry.beforeSize),
          beforePng: under(diff.before, entry.beforePng),
          afterPng: under(diff.after, entry.afterPng),
          diffPng: under(dir, entry.diffPng),
          compositePng: under(dir, entry.compositePng),
        ),
    ],
    warnings: warnings,
  );
}
