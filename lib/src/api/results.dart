import 'package:path/path.dart' as p;

import '../diff/run_diff.dart';
import '../run/manifest.dart';
import '../run/run_store.dart';
import 'diff.dart';
import 'shot.dart';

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
    beforeSetup: _setup(diff.beforeShell, diff.beforeSetup),
    afterSetup: _setup(diff.afterShell, diff.afterSetup),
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

ShotSetup _setup(ShellFile? shell, RunSetup setup) => ShotSetup(
  shell: _file(shell),
  actions: setup.actions,
  capture: setup.screen
      ? ScreenCapture(viewport: logicalSize(setup.viewport))
      : const PreviewCapture(),
  keyboard: switch (setup.keyboard) {
    final height? => Keyboard(height, tint: setup.keyboardTint),
    null => null,
  },
  networkImages: {
    for (final MapEntry(key: url, value: file) in setup.networkImages.entries)
      url: _file(file)!,
  },
  semantics: setup.semantics,
  platform: setup.platform,
  pixelRatio: setup.pixelRatio,
  safeArea: switch (setup.safeArea) {
    (final top, final bottom)? => SafeAreaInsets(top: top, bottom: bottom),
    null => null,
  },
  brightness: setup.brightness,
  textScale: setup.textScale,
  locale: setup.locale,
);

ShotFile? _file(RecordedFile? file) => switch (file) {
  (:final path, :final sha256)? => ShotFile(path: path, sha256: sha256),
  null => null,
};
