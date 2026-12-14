/// @docImport '../api/prune.dart';
library;

import 'dart:io';

import 'package:collection/collection.dart';
import 'package:path/path.dart' as p;

import '../project/project.dart';
import '../shutter_exception.dart';
import 'manifest.dart';
import 'shot_run.dart';

/// The outcome of [prune]: absolute paths of the run directories, oldest
/// first.
final class const PruneResult({
  required final List<String> removed,
  required final List<String> kept,
}) {
  @override
  bool operator ==(Object other) =>
      other is PruneResult &&
      const ListEquality<String>().equals(other.removed, removed) &&
      const ListEquality<String>().equals(other.kept, kept);

  @override
  int get hashCode => Object.hash(
    const ListEquality<String>().hash(removed),
    const ListEquality<String>().hash(kept),
  );

  @override
  String toString() => 'PruneResult(removed: $removed, kept: $kept)';
}

/// `latest`, or `latest~N` for the run N before it.
final _latest = RegExp(r'^latest(?:~(\d{1,9}))?$');

/// Loads the run named by [argument]: `latest` / `latest~N`, a directory
/// containing `manifest.json` (relative to [workingDirectory], or
/// absolute), or a run id under `.dart_tool/shutter/runs/`.
ShotRun loadRun(
  Project project,
  String argument, {
  required String workingDirectory,
}) {
  if (_latest.firstMatch(argument) case final match?) {
    final ids = _runIds(project);
    final back = int.parse(match.group(1) ?? '0');
    if (back >= ids.length) {
      throw ShutterException.noInput(
        'no run "$argument": ${ids.length} runs under ${project.runsDir}.',
      );
    }
    return readRun(p.join(project.runsDir, ids[ids.length - 1 - back]));
  }
  for (final dir in [
    p.normalize(p.join(workingDirectory, argument)),
    p.normalize(p.join(project.runsDir, argument)),
  ]) {
    if (File(p.join(dir, manifestFileName)).existsSync()) {
      return readRun(dir);
    }
  }
  throw ShutterException.noInput(
    'no run "$argument" (looked for a directory with manifest.json, '
    'and for an id under ${project.runsDir}).',
  );
}

/// Deletes every run under `.dart_tool/shutter/runs/` but the newest
/// [keep], counted as `latest` counts them, with the hidden file that
/// claimed each id. A run whose manifest is not written yet, still being
/// shot, is neither counted nor deleted.
PruneResult pruneRuns(Project project, int keep) {
  final ids = _runIds(project);
  final cut = ids.length > keep ? ids.length - keep : 0;
  final removed = [for (final id in ids.take(cut)) p.join(project.runsDir, id)];
  for (final dir in removed) {
    Directory(dir).deleteSync(recursive: true);
    final claim = File(p.join(project.runsDir, '.${p.basename(dir)}'));
    if (claim.existsSync()) claim.deleteSync();
  }
  return PruneResult(
    removed: removed,
    kept: [for (final id in ids.skip(cut)) p.join(project.runsDir, id)],
  );
}

/// Ids of the runs under `.dart_tool/shutter/runs/` whose manifest is
/// written, oldest first: by time, then by the `-N` suffix.
List<String> _runIds(Project project) {
  final runs = Directory(project.runsDir);
  if (!runs.existsSync()) return const [];
  return [
    for (final entity in runs.listSync())
      if (entity is Directory &&
          File(p.join(entity.path, manifestFileName)).existsSync())
        p.basename(entity.path),
  ]..sort((a, b) {
    final (baseA, suffixA) = _splitId(a);
    final (baseB, suffixB) = _splitId(b);
    final byBase = baseA.compareTo(baseB);
    return byBase != 0 ? byBase : suffixA.compareTo(suffixB);
  });
}

/// A run id as its time and its suffix (1 without one).
(String, int) _splitId(String id) {
  final dash = id.lastIndexOf('-');
  final suffix = dash < 0 ? null : int.tryParse(id.substring(dash + 1));
  return suffix == null ? (id, 1) : (id.substring(0, dash), suffix);
}
