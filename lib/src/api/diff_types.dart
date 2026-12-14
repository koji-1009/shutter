/// The types [diff] takes and returns.
/// @docImport 'diff.dart';
library;

import 'package:collection/collection.dart';

import '../diff/composite.dart';
import '../diff/run_diff.dart';
import '../run/logical_size.dart';
import '../run/setup.dart';
import 'shot_types.dart';

/// The sheets [diff] writes, as `shutter diff --composite`: one image per
/// entry that has something to show, holding its before, diff, and after
/// panels.
final class const DiffComposite({
  /// How the three panels are laid out.
  final CompositeDirection direction = CompositeDirection.auto,

  /// Text drawn above the panels of every sheet. Flutter renders it, so
  /// any script the host has a font for works, and it needs a Flutter
  /// SDK.
  final String? title,
}) {
  @override
  bool operator ==(Object other) =>
      other is DiffComposite &&
      other.direction == direction &&
      other.title == title;

  @override
  int get hashCode => Object.hash(direction, title);

  @override
  String toString() =>
      'DiffComposite(${['direction: ${direction.name}', if (title != null) 'title: $title'].join(', ')})';
}

/// The outcome of [diff]: the two runs and each shot id across them.
final class const ShotDiff({
  /// Absolute paths of the run directories.
  required final String before,
  required final String after,

  /// What each run was shot with, as its manifest records it.
  required final ShotSetup beforeSetup,
  required final ShotSetup afterSetup,

  /// Absolute path of the directory the images went into; none when
  /// neither images nor a composite were asked for.
  final String? dir,

  /// Changed first, then added, removed, and unchanged; each in source
  /// order.
  required final List<ShotDiffEntry> entries,

  /// Why the title is missing from, or does not fit, some sheets.
  final List<String> warnings = const [],
}) {
  /// Whether any entry is not [DiffStatus.unchanged]; `shutter diff` exits
  /// 1 then.
  bool get hasChanges =>
      entries.any((entry) => entry.status != DiffStatus.unchanged);

  @override
  bool operator ==(Object other) =>
      other is ShotDiff &&
      other.before == before &&
      other.after == after &&
      other.beforeSetup == beforeSetup &&
      other.afterSetup == afterSetup &&
      other.dir == dir &&
      const ListEquality<ShotDiffEntry>().equals(other.entries, entries) &&
      const ListEquality<String>().equals(other.warnings, warnings);

  @override
  int get hashCode => Object.hash(
    before,
    after,
    beforeSetup,
    afterSetup,
    dir,
    const ListEquality<ShotDiffEntry>().hash(entries),
    const ListEquality<String>().hash(warnings),
  );

  @override
  String toString() =>
      'ShotDiff(${['before: $before', 'after: $after', 'beforeSetup: $beforeSetup', 'afterSetup: $afterSetup', if (dir != null) 'dir: $dir', 'entries: $entries', 'warnings: $warnings'].join(', ')})';
}

/// One shot id of a [ShotDiff].
final class const ShotDiffEntry({
  required final DiffStatus status,

  /// The after shot, or the before shot of a [DiffStatus.removed] one.
  required final ShotResult shot,

  /// Share of the pixels that differ, on the canvas both images cover;
  /// none when one side has no image.
  final double? diffRatio,

  /// The before shot's size, on a [DiffStatus.changed] entry whose size
  /// changed.
  final LogicalSize? beforeSize,

  /// Absolute paths of the before and after PNGs.
  final String? beforePng,
  final String? afterPng,

  /// Absolute path of the image marking the differing pixels in red, with
  /// images, on an entry with both images whose pixels differ.
  final String? diffPng,

  /// Absolute path of the sheet, with a [DiffComposite].
  final String? compositePng,
}) {
  @override
  bool operator ==(Object other) =>
      other is ShotDiffEntry &&
      other.status == status &&
      other.shot == shot &&
      other.diffRatio == diffRatio &&
      other.beforeSize == beforeSize &&
      other.beforePng == beforePng &&
      other.afterPng == afterPng &&
      other.diffPng == diffPng &&
      other.compositePng == compositePng;

  @override
  int get hashCode => Object.hash(
    status,
    shot,
    diffRatio,
    beforeSize,
    beforePng,
    afterPng,
    diffPng,
    compositePng,
  );

  @override
  String toString() =>
      'ShotDiffEntry(${['status: ${status.name}', 'shot: $shot', if (diffRatio != null) 'diffRatio: $diffRatio', if (beforeSize != null) 'beforeSize: $beforeSize', if (beforePng != null) 'beforePng: $beforePng', if (afterPng != null) 'afterPng: $afterPng', if (diffPng != null) 'diffPng: $diffPng', if (compositePng != null) 'compositePng: $compositePng'].join(', ')})';
}
