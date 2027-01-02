/// @docImport '../shutter_exception.dart';
/// @docImport 'diff.dart';
library;

import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import '../context.dart';
import '../dart_literal.dart';
import '../diff/composite.dart';
import '../diff/diff_engine.dart';
import '../diff/run_diff.dart';
import '../engine/engine.dart';
import '../engine/widget_shot.dart';
import '../interrupted.dart';
import '../project/project.dart';
import '../run/run_store.dart';
import '../run/setup.dart';
import '../run/shot_run.dart';
import '../run/timestamp_id.dart';
import 'diff_types.dart';

/// Compares the runs [before] and [after] as [diff] does, in the project
/// at or above the working directory of [context]. Throws a
/// [ShutterException] when a run is not found, or a title is asked for
/// and there is no Flutter SDK to draw it. `shutter diff` reports the
/// comparison; [diff] returns it.
Future<ShotDiff> compare(
  ShutterContext context,
  String before,
  String after, {
  bool images = false,
  DiffComposite? composite,
}) async {
  final project = context.project();
  final workingDirectory = context.workingDirectory;
  final beforeRun = loadRun(
    project,
    before,
    workingDirectory: workingDirectory,
  );
  final afterRun = loadRun(project, after, workingDirectory: workingDirectory);
  final dir = images || composite != null
      ? createTimestampDir(project.diffsDir, context.clock())
      : null;
  ProcessSignal? received;
  try {
    return await interruptible(context.signals, () async {
      final (titles, warnings) = switch (composite) {
        DiffComposite(:final direction, title: final title?) => await _titles(
          context,
          project,
          beforeRun,
          afterRun,
          title,
          direction: direction,
          dir: dir!,
        ),
        _ => (const <(int, int), img.Image>{}, const <String>[]),
      };
      return await diffRuns(
        beforeRun,
        afterRun,
        dir: dir,
        images: images,
        composite: composite?.direction,
        titles: titles,
        warnings: warnings,
        onEntry: () {
          if (received case final signal?) throw Interrupted(signal);
        },
      );
    }, stop: (signal) => received = signal);
  } on Interrupted {
    if (dir != null) deleteTimestampDir(dir);
    rethrow;
  }
}

/// Renders [text] once for every size of sheet the diff of [before] and
/// [after] will write into [dir], to the room that sheet has between its
/// gutters and at the size of its captions, keyed by
/// [CompositeLayout.title]. Returns the titles, and why a title is missing
/// from, or does not fit, some sheets.
///
/// No title when no entry can take a sheet, so that a diff needing no
/// title needs no Flutter either; a render that failed leaves those
/// sheets untitled.
Future<(Map<(int, int), img.Image>, List<String>)> _titles(
  ShutterContext context,
  Project project,
  ShotRun before,
  ShotRun after,
  String text, {
  required CompositeDirection direction,
  required String dir,
}) async {
  final sheets = {
    for (final layout in compositeLayouts(before, after, direction: direction))
      layout.title,
  };
  if (sheets.isEmpty) {
    return (const <(int, int), img.Image>{}, const <String>[]);
  }
  requireFlutterTest(project);
  final sdk = context.sdk();
  final engine = context.engineFactory(sdk);
  final titles = <(int, int), img.Image>{};
  final warnings = <String>[];
  const setup = ShotSetup();
  final ratio = setup.pixelRatio;
  for (final sheet in sheets) {
    final (room, fontBase) = sheet;
    // Its own directory, because the engine leaves the shot's PNG and its
    // results behind, and keys the generated test on the directory's
    // name.
    final scratch = p.join(project.diffsDir, '.${p.basename(dir)}-$room');
    Directory(scratch).createSync(recursive: true);
    try {
      final shots = await engine.capture(
        CaptureRequest(
          project: project,
          libraries: const [],
          // The sheet is physical pixels and a shot is logical, at the
          // setup's device pixel ratio. The text is laid out in exactly
          // the room it will be drawn into, at the size of that sheet's
          // captions, so it is neither scaled nor re-wrapped afterwards;
          // an unbounded height lets it take the lines it needs.
          widget: WidgetShot(
            source:
                'Text(${dartString(text)}, style: TextStyle('
                'fontSize: ${fontBase / ratio}, color: Color(0xFF000000)))',
            imports: const ['package:flutter/widgets.dart'],
            size: (room / ratio, double.infinity),
          ),
          runDir: scratch,
          settleMs: 0,
        ),
      );
      final png = switch (shots) {
        [ShotResult(png: final png?), ...] => img.decodePng(
          File(png).readAsBytesSync(),
        ),
        _ => null,
      };
      if (png != null) {
        titles[sheet] = png;
        // The text was laid out in the room it will be drawn into, so its
        // glyphs are as tall as the lines it took: one line of them is
        // about the font's own size, two are more than half again.
        if (img.trim(png).height > fontBase * 1.5) {
          warnings.add(
            'The title does not fit one line on the ${room}px sheets; a '
            'shorter one would.',
          );
        }
      } else {
        warnings.add(
          'The title was not drawn for the ${room}px sheets: '
          '${shots.firstOrNull?.error ?? 'no image'}',
        );
      }
    } finally {
      Directory(scratch).deleteSync(recursive: true);
    }
  }
  return (titles, warnings);
}
