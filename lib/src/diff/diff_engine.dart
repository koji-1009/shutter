import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import '../run/shot_run.dart';
import 'composite.dart';
import 'pixel_diff.dart';
import 'run_diff.dart';

/// The absent side of a one-sided entry: an image covering nothing, so the
/// union canvas is the other side's and every pixel of it differs.
final _absent = Rgba(0, 0, Uint8List(0));

/// Compares [before] and [after] by shot id. [dir] is the diff directory
/// the images go into: with [images], `<id>.png` marking the differing
/// pixels of every entry that has both of them and whose pixels differ;
/// with [composite], `<id>-composite.png` holding the before, diff and
/// after panels of every entry that has something to show, under the title
/// [titles] holds for its sheet (see [CompositeLayout.title]); [warnings]
/// say why a title is missing from, or does not fit, some sheets.
///
/// [onEntry] is called before each entry, with the event loop given a turn
/// first, so that it can throw to end the comparison.
Future<ShotDiff> diffRuns(
  ShotRun before,
  ShotRun after, {
  String? dir,
  bool images = false,
  CompositeDirection? composite,
  Map<(int, int), img.Image> titles = const {},
  List<String> warnings = const [],
  void Function()? onEntry,
}) async {
  final output = _Output(
    dir: dir,
    images: images,
    composite: composite,
    titles: titles,
  );
  final entries = <ShotDiffEntry>[];
  for (final (id, a, b) in _pairs(before, after)) {
    await Future<void>.delayed(Duration.zero);
    onEntry?.call();
    entries.add(_entry(id, _Side(a, _read(a)), _Side(b, _read(b)), output));
  }
  entries.sort((a, b) {
    final byStatus = a.status.index.compareTo(b.status.index);
    if (byStatus != 0) return byStatus;
    return bySource(a.shot, b.shot);
  });
  return ShotDiff(
    before: before.dir,
    after: after.dir,
    beforeSetup: before.setup,
    afterSetup: after.setup,
    dir: dir,
    entries: entries,
    warnings: warnings,
  );
}

/// The sheets `--composite` would write for these runs, so that a title
/// can be drawn to the width each of them has room for. Empty when no shot
/// id has an image on either side.
///
/// Sizes are read from the PNG headers, without decoding them. An entry
/// whose pixels turn out not to differ is included, because telling that
/// apart needs them; its sheet is then never written.
List<CompositeLayout> compositeLayouts(
  ShotRun before,
  ShotRun after, {
  required CompositeDirection direction,
}) {
  final layouts = <CompositeLayout>[];
  for (final (_, beforeShot, afterShot) in _pairs(before, after)) {
    final a = _read(beforeShot);
    final b = _read(afterShot);
    if (a == null && b == null) continue;
    // Identical files are identical pixels: no sheet, so no title to draw.
    if (a != null && b != null && _sameBytes(a, b)) continue;
    final sizeA = a == null ? null : _headerSize(a);
    final sizeB = b == null ? null : _headerSize(b);
    layouts.add(
      CompositeLayout((
        math.max(sizeA?.$1 ?? 0, sizeB?.$1 ?? 0),
        math.max(sizeA?.$2 ?? 0, sizeB?.$2 ?? 0),
      ), direction: direction),
    );
  }
  return layouts;
}

/// Each shot id of [before] and [after], with its shot in each run.
Iterable<(String, ShotResult?, ShotResult?)> _pairs(
  ShotRun before,
  ShotRun after,
) sync* {
  final beforeShots = {for (final s in before.shots) s.id: s};
  final afterShots = {for (final s in after.shots) s.id: s};
  for (final id in {...beforeShots.keys, ...afterShots.keys}) {
    yield (id, beforeShots[id], afterShots[id]);
  }
}

/// One side of an entry; its [image] is decoded the first time it is
/// needed.
class _Side(
  final ShotResult? shot,

  /// The bytes of [shot]'s PNG; null when it has none.
  final Uint8List? png,
) {
  late final Rgba? image = switch (png) {
    final png? => Rgba.decode(png),
    null => null,
  };
}

ShotDiffEntry _entry(String id, _Side before, _Side after, _Output output) {
  final pixels = switch ((before.png, after.png)) {
    // Identical files are identical pixels; skip decoding.
    (final a?, final b?) when _sameBytes(a, b) => const PixelDiff(
      differing: 0,
      total: 0,
    ),
    (_?, _?) => comparePixels(before.image!, after.image!),
    _ => null,
  };
  final status = _status(before, after, pixels);
  final (diffPng, compositePng) = output.write(id, before, after, pixels);
  final (beforeShot, afterShot) = (before.shot, after.shot);
  return ShotDiffEntry(
    status: status,
    shot: (afterShot ?? beforeShot)!,
    diffRatio: pixels?.ratio,
    beforeSize:
        status == DiffStatus.changed && beforeShot!.size != afterShot!.size
        ? beforeShot.size
        : null,
    beforePng: beforeShot?.png,
    afterPng: afterShot?.png,
    diffPng: diffPng,
    compositePng: compositePng,
  );
}

/// An error is part of what was shot: the same error and the same image
/// on both sides is no change; a new, fixed, or different error is one.
DiffStatus _status(_Side before, _Side after, PixelDiff? pixels) =>
    switch ((before.shot, after.shot)) {
      (null, _) => DiffStatus.added,
      (_, null) => DiffStatus.removed,
      (final b?, final a?)
          when b.status != a.status ||
              b.error != a.error ||
              (before.png == null) != (after.png == null) ||
              (pixels?.differing ?? 0) > 0 =>
        DiffStatus.changed,
      _ => DiffStatus.unchanged,
    };

/// What [diffRuns] writes for each entry, and where.
class const _Output({
  /// The diff directory; none writes nothing.
  required final String? dir,

  /// Write `<id>.png`, marking the differing pixels.
  required final bool images,

  /// Write `<id>-composite.png`, laid out this way.
  required final CompositeDirection? composite,

  /// The title drawn for each sheet, by [CompositeLayout.title].
  required final Map<(int, int), img.Image> titles,
}) {
  /// Writes the images of entry [id]. Returns the paths of the diff image
  /// and the sheet written.
  (String?, String?) write(
    String id,
    _Side before,
    _Side after,
    PixelDiff? pixels,
  ) {
    // What a sheet can show: differing pixels, or an image on one side
    // only. A shot the code no longer has, or no longer renders, is the
    // change. A one-sided entry has no diff image, only a sheet.
    final oneSided = (before.png == null) != (after.png == null);
    final dir = this.dir;
    if (dir == null ||
        !(oneSided || (pixels?.differing ?? 0) > 0) ||
        (oneSided && composite == null)) {
      return (null, null);
    }
    final (beforeImage, afterImage) = (before.image, after.image);
    final marked = diffImage(beforeImage ?? _absent, afterImage ?? _absent);
    String? diffPng;
    String? compositePng;
    if (images && beforeImage != null && afterImage != null) {
      diffPng = p.join(dir, '$id.png');
      File(diffPng).writeAsBytesSync(img.encodePng(marked));
    }
    if (composite case final direction?) {
      compositePng = p.join(dir, '$id-composite.png');
      File(compositePng).writeAsBytesSync(
        img.encodePng(
          _sheet(
            beforeImage,
            marked,
            afterImage,
            pixels: pixels,
            direction: direction,
            titles: titles,
          ),
        ),
      );
    }
    return (diffPng, compositePng);
  }
}

/// One entry's sheet. [pixels] is null on a one-sided entry, where every
/// pixel of the union canvas differs.
img.Image _sheet(
  Rgba? before,
  img.Image marked,
  Rgba? after, {
  required PixelDiff? pixels,
  required CompositeDirection direction,
  required Map<(int, int), img.Image> titles,
}) {
  final area = marked.width * marked.height;
  final counted = pixels ?? PixelDiff(differing: area, total: area);
  final panel = (marked.width, marked.height);
  // The title was drawn to the room this sheet has, so it goes on as it
  // is; the gutters and the caption size are known before it is rendered.
  final base = CompositeLayout(panel, direction: direction);
  final drawn = titles[base.title];
  // Only worth the room when the two sides disagree about it.
  final sizesDiffer =
      (before?.width ?? 0) != (after?.width ?? 0) ||
      (before?.height ?? 0) != (after?.height ?? 0);
  String caption(String name, Rgba? image) => switch (image) {
    null => '$name none',
    final image when sizesDiffer => '$name ${image.width}x${image.height}',
    _ => name,
  };
  return compositeDiff(
    before: before,
    diff: marked,
    after: after,
    layout: CompositeLayout(
      panel,
      direction: direction,
      titleHeight: drawn?.height ?? 0,
    ),
    captions: (
      caption('before', before),
      // The pixel count is the fact to keep when the panel is too narrow
      // to say both.
      base.fittingCaption([
        'diff ${_percent(counted.ratio)}, ${counted.differing}px',
        'diff ${counted.differing}px',
        'diff',
      ]),
      caption('after', after),
    ),
    title: drawn,
  );
}

/// A share as a percentage with four significant digits, so that a change
/// of a few pixels never reads 0, as in the report.
String _percent(double ratio) =>
    '${double.parse((ratio * 100).toStringAsPrecision(4))}%';

/// Bytes of [shot]'s PNG; null when it has none.
Uint8List? _read(ShotResult? shot) {
  final path = shot?.png;
  if (path == null || !File(path).existsSync()) return null;
  return File(path).readAsBytesSync();
}

/// Pixel size [png] declares, without decoding it: the IHDR chunk comes
/// first, and holds the width and height as the two 32-bit words after the
/// 8-byte signature, the chunk's length and its type.
(int, int) _headerSize(Uint8List png) {
  if (png.length < 24) throw const FormatException('not a PNG');
  final header = ByteData.sublistView(png, 0, 24);
  return (header.getUint32(16), header.getUint32(20));
}

bool _sameBytes(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
