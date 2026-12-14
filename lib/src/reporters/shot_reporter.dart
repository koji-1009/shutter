import 'dart:io';

import '../run/shot_run.dart';
import 'format.dart';
import 'yaml_scalar.dart';

/// Writes the outcome of `shutter shot` for [run]: YAML starting with
/// `# shutter ai-report v1`, errors first, absolute paths.
void reportShots(ShotRun run, IOSink sink) {
  final errors = [
    for (final s in run.shots)
      if (s.status == ShotStatus.error) s,
  ];
  final oks = [
    for (final s in run.shots)
      if (s.status == ShotStatus.ok) s,
  ];
  final body = StringBuffer()
    ..writeln('# shutter ai-report v1')
    ..writeln('run: ${yamlScalar(run.dir)}');
  writeSetup(body, run.setup);
  body
    ..writeln('summary: {error: ${errors.length}, ok: ${oks.length}}')
    ..writeln(listHeader('shots', errors.length + oks.length));
  for (final shot in [...errors, ...oks]) {
    writeEntryHead(body, shot.status.name, shot);
    if (shot.png case final png?) {
      body.writeln('    png: ${yamlScalar(png)}');
    }
    writeError(body, shot);
  }
  sink.write(body);
}
