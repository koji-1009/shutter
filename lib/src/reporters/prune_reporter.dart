import 'dart:io';

import '../run/run_store.dart';
import 'format.dart';
import 'yaml_scalar.dart';

/// Writes the outcome of `shutter prune`: YAML starting with
/// `# shutter ai-report v1`, the run directories removed and kept, oldest
/// first.
void reportPrune(PruneResult result, IOSink sink) {
  final body = StringBuffer()..writeln('# shutter ai-report v1');
  for (final (key, dirs) in [
    ('removed', result.removed),
    ('kept', result.kept),
  ]) {
    body.writeln(listHeader(key, dirs.length));
    for (final dir in dirs) {
      body.writeln('  - ${yamlScalar(dir)}');
    }
  }
  sink.write(body);
}
