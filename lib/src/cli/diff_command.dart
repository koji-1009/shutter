import 'package:args/command_runner.dart';
import 'package:io/io.dart' show ExitCode;

import '../api/compare.dart';
import '../api/diff_types.dart';
import '../context.dart';
import '../diff/composite.dart';
import '../reporters/diff_reporter.dart';
import '../shutter_exception.dart';
import 'io_sinks.dart';

/// `shutter diff <run-a> <run-b>` — compares two runs pixel-wise.
class DiffCommand(final ShutterContext context) extends Command<int> {
  this {
    argParser
      ..addFlag(
        'images',
        negatable: false,
        help:
            'Also write an image marking the differing pixels in red for '
            'each entry with both images whose pixels differ, under '
            '.dart_tool/shutter/diffs/.',
      )
      ..addFlag(
        'composite',
        negatable: false,
        help:
            'Also write one image per entry whose pixels differ or that has '
            'an image on one side only, holding its before, diff and after '
            'panels.',
      )
      ..addOption(
        'direction',
        help:
            'How --composite lays the three panels out; auto puts a '
            'portrait shot side by side and a landscape one stacked.',
        allowed: [
          for (final direction in CompositeDirection.values) direction.name,
        ],
        defaultsTo: const DiffComposite().direction.name,
      )
      ..addOption(
        'title',
        help:
            'Text drawn above the panels of every --composite image. '
            'Rendered by Flutter, so any script the host has a font for '
            'works; needs a Flutter SDK.',
      );
  }

  @override
  String get name => 'diff';

  @override
  String get description =>
      'Compare two runs (a directory, an id, latest, or latest~N); '
      'exit 0 unchanged, 1 changed.';

  @override
  String get invocation => 'shutter diff <run-a> <run-b>';

  @override
  Future<int> run() async {
    final args = argResults!;
    if (args.rest.length != 2) {
      throw ShutterException.usage('expected two runs: <run-a> <run-b>.');
    }
    final [a, b] = args.rest;
    final composite = args.flag('composite');
    final title = args.option('title');
    if (!composite && (title != null || args.wasParsed('direction'))) {
      throw ShutterException.usage('--direction and --title need --composite.');
    }
    final diff = await compare(
      context,
      a,
      b,
      images: args.flag('images'),
      composite: composite
          ? DiffComposite(
              direction: CompositeDirection.values.byName(
                args.option('direction')!,
              ),
              title: title,
            )
          : null,
    );
    diff.warnings.forEach(ShutterIO.stderrSink.writeln);
    reportDiff(diff, ShutterIO.stdoutSink);
    return diff.hasChanges ? 1 : ExitCode.success.code;
  }
}
