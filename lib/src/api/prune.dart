import '../project/project.dart';
import '../run/run_store.dart';
import '../shutter_exception.dart';

/// Deletes every run under `.dart_tool/shutter/runs/` of the Flutter
/// project at or above [projectDir] but the newest [keep], as `shutter
/// prune --keep`, whoever shot them. A run still being shot is neither
/// counted nor deleted. Throws a [ShutterException] when [keep] is
/// negative or no project is found.
PruneResult prune(String projectDir, {required int keep}) {
  if (keep < 0) {
    throw ShutterException.usage('keep must not be negative ($keep).');
  }
  return pruneRuns(Project.find(projectDir), keep);
}
