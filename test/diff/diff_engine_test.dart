import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:shutter/src/diff/composite.dart';
import 'package:shutter/src/diff/diff_engine.dart';
import 'package:shutter/src/diff/run_diff.dart';
import 'package:shutter/src/run/interaction.dart';
import 'package:shutter/src/run/logical_size.dart';
import 'package:shutter/src/run/setup.dart';
import 'package:shutter/src/run/shot_run.dart';
import 'package:test/test.dart';

import '../helpers.dart';

/// Run [name] in a new directory, holding [shots] (see [inRun]) and the
/// files [pngs], shot with [setup].
ShotRun run(
  String name,
  List<ShotResult> shots,
  Map<String, List<int>> pngs, {
  ShotSetup setup = const ShotSetup(),
}) {
  final dir = p.join(tempDir(), name);
  Directory(dir).createSync();
  for (final MapEntry(:key, :value) in pngs.entries) {
    File(p.join(dir, key)).writeAsBytesSync(value);
  }
  return ShotRun(
    id: name,
    dir: dir,
    shots: [for (final shot in shots) inRun(shot, dir)],
    setup: setup,
  );
}

ShotResult ok(
  String id, {
  String? file,
  int? line,
  LogicalSize size = const LogicalSize(1, 1),
}) => ShotResult(
  id: id,
  status: ShotStatus.ok,
  png: '$id.png',
  name: id,
  file: file,
  line: line,
  size: size,
);

void main() {
  test("carries each run's shell and setup, and the diff directory and "
      'warnings it is given', () async {
    const setup = ShotSetup(
      shell: ShotFile('lib/preview/shell.dart', sha256: '1f2e'),
      actions: [ShotAction.press(ShotTarget.text('OK'))],
      capture: ScreenCapture(viewport: LogicalSize(390, 844)),
    );
    final pressed = run('pressed', const [], const {}, setup: setup);
    final dir = tempDir();
    final diff = await diffRuns(
      run('plain', const [], const {}),
      pressed,
      dir: dir,
      warnings: const ['w'],
    );
    expect(diff.beforeSetup, const ShotSetup());
    expect(diff.afterSetup, setup);
    expect(diff.dir, dir);
    expect(diff.warnings, ['w']);
    expect(diff.hasChanges, isFalse);
  });

  test('classifies every id; --images writes diff images', () async {
    final black = png(4, 4);
    final white = png(4, 4, [255, 255, 255, 255]);
    final tall = png(4, 5);
    final a = run(
      'a',
      [
        ok('same', file: 'lib/b.dart', line: 2),
        ok('same2', file: 'lib/b.dart', line: 2),
        ok('same3', file: 'lib/a.dart', line: 9),
        ok('changed'),
        ok('resized'),
        ok('removed'),
        const ShotResult(
          id: 'err',
          status: ShotStatus.error,
          name: 'err',
          error: 'old',
        ),
        ok('broke'),
        const ShotResult(id: 'nopng', status: ShotStatus.ok, name: 'nopng'),
        const ShotResult(
          id: 'stuck',
          status: ShotStatus.error,
          name: 'stuck',
          png: 'stuck.png',
          error: 'same',
          at: 'lib/x.dart:1:2',
        ),
        const ShotResult(
          id: 'worse',
          status: ShotStatus.error,
          name: 'worse',
          error: 'overflow 1',
        ),
      ],
      {
        'same.png': black,
        'same2.png': black,
        'same3.png': black,
        'changed.png': black,
        'resized.png': black,
        'removed.png': black,
        'broke.png': black,
        'stuck.png': black,
      },
    );
    final b = run(
      'b',
      [
        ok('same', file: 'lib/b.dart', line: 2),
        ok('same2', file: 'lib/b.dart', line: 2),
        ok('same3', file: 'lib/a.dart', line: 9),
        ok('changed'),
        ok('resized', size: const LogicalSize(1, 1.25)),
        ok('added'),
        const ShotResult(
          id: 'err',
          status: ShotStatus.ok,
          name: 'err',
          png: 'err.png',
        ),
        const ShotResult(
          id: 'broke',
          status: ShotStatus.error,
          name: 'broke',
          png: 'broke.png',
          error: 'new',
          at: 'lib/x.dart:1:2',
        ),
        const ShotResult(
          id: 'nopng',
          status: ShotStatus.ok,
          name: 'nopng',
          png: 'nopng.png',
        ),
        const ShotResult(
          id: 'stuck',
          status: ShotStatus.error,
          name: 'stuck',
          png: 'stuck.png',
          error: 'same',
          at: 'lib/x.dart:1:2',
        ),
        const ShotResult(
          id: 'worse',
          status: ShotStatus.error,
          name: 'worse',
          error: 'overflow 2',
        ),
      ],
      {
        'same.png': black,
        'same2.png': black,
        'same3.png': black,
        'changed.png': white,
        'resized.png': tall,
        'added.png': black,
        'err.png': black,
        'broke.png': black,
        'nopng.png': black,
        'stuck.png': black,
      },
    );
    final diff = await diffRuns(a, b);
    final statuses = {for (final e in diff.entries) e.shot.id: e.status};
    expect(statuses, {
      'broke': DiffStatus.changed,
      'err': DiffStatus.changed,
      'worse': DiffStatus.changed,
      'stuck': DiffStatus.unchanged,
      'changed': DiffStatus.changed,
      'nopng': DiffStatus.changed,
      'resized': DiffStatus.changed,
      'added': DiffStatus.added,
      'removed': DiffStatus.removed,
      'same3': DiffStatus.unchanged,
      'same': DiffStatus.unchanged,
      'same2': DiffStatus.unchanged,
    });
    expect(diff.entries.map((e) => e.shot.id).toList(), [
      'broke',
      'changed',
      'err',
      'nopng',
      'resized',
      'worse',
      'added',
      'removed',
      'stuck',
      'same3',
      'same',
      'same2',
    ]);
    final broke = diff.entries.singleWhere((e) => e.shot.id == 'broke');
    expect(broke.shot.error, 'new');
    expect(broke.shot.at, 'lib/x.dart:1:2');
    final fixed = diff.entries.singleWhere((e) => e.shot.id == 'err');
    expect(fixed.shot.error, isNull);
    final changed = diff.entries.singleWhere((e) => e.shot.id == 'changed');
    expect(changed.diffRatio, 1);
    expect(changed.shot.name, 'changed');
    expect(changed.beforePng, p.join(a.dir, 'changed.png'));
    expect(changed.afterPng, p.join(b.dir, 'changed.png'));
    expect(changed.diffPng, isNull);
    // The before size only when it changed.
    expect(changed.beforeSize, isNull);
    final resized = diff.entries.singleWhere((e) => e.shot.id == 'resized');
    expect(
      (resized.shot.size, resized.beforeSize),
      (const LogicalSize(1, 1.25), const LogicalSize(1, 1)),
    );
    final added = diff.entries.singleWhere((e) => e.shot.id == 'added');
    expect(
      [added.beforePng, added.afterPng],
      [null, p.join(b.dir, 'added.png')],
    );
    expect(added.diffRatio, isNull);
    final removed = diff.entries.singleWhere((e) => e.shot.id == 'removed');
    expect(
      [removed.beforePng, removed.afterPng],
      [p.join(a.dir, 'removed.png'), null],
    );
    expect(removed.shot.png, p.join(a.dir, 'removed.png'));
    final same = diff.entries.singleWhere((e) => e.shot.id == 'same');
    expect(same.diffRatio, 0);

    // With images: a diff image for each changed entry that has both
    // sides' pixels.
    final withImages = tempDir();
    final imaged = await diffRuns(a, b, dir: withImages, images: true);
    expect(
      {
        for (final e in imaged.entries)
          if (e.diffPng != null) e.shot.id,
      },
      {'changed', 'resized'},
    );
    final changedImage = imaged.entries.firstWhere(
      (e) => e.shot.id == 'changed',
    );
    expect(changedImage.diffPng, p.join(withImages, 'changed.png'));
    expect(File(changedImage.diffPng!).existsSync(), isTrue);
    expect((diff.before, diff.after), (a.dir, b.dir));
    expect(diff.hasChanges, isTrue);
  });

  test('a PNG named in the manifest but missing on disk is no image', () async {
    final a = run('a', [ok('x')], {'x.png': png(2, 2)});
    final b = run('b', [ok('x')], {});
    final entry = (await diffRuns(a, b)).entries.single;
    expect(entry.status, DiffStatus.changed);
    expect(entry.diffRatio, isNull);
  });

  test('a composite for every entry with something to show, one side or '
      'both', () async {
    final a = run(
      'a',
      [ok('changed'), ok('removed'), ok('same')],
      {
        'changed.png': png(2, 2),
        'removed.png': png(2, 2),
        'same.png': png(2, 2),
      },
    );
    final b = run(
      'b',
      [ok('changed'), ok('added'), ok('same')],
      {
        'changed.png': png(2, 2, [255, 255, 255, 255]),
        'added.png': png(2, 2),
        'same.png': png(2, 2),
      },
    );
    final dir = tempDir();
    final diff = await diffRuns(
      a,
      b,
      dir: dir,
      composite: CompositeDirection.horizontal,
    );
    expect(
      {
        for (final e in diff.entries)
          if (e.compositePng != null) e.shot.id,
      },
      {'changed', 'added', 'removed'},
    );
    for (final id in ['changed', 'added', 'removed']) {
      final sheet = img.decodePng(
        File(p.join(dir, '$id-composite.png')).readAsBytesSync(),
      )!;
      // Three 2x2 panels, their gutters, and one caption band.
      expect(sheet.width, 3 * 2 + 4 * 16);
      expect(sheet.height, img.arial24.lineHeight + 16 + 2 + 2 * 16);
    }
    // Nothing to show, nothing written.
    expect(File(p.join(dir, 'same-composite.png')).existsSync(), isFalse);
  });

  test('the sheets a title has to be drawn for; identical runs need '
      'none', () {
    final wide = png(40, 10);
    final tall = png(10, 40);
    final a = run('a', [ok('w'), ok('t')], {'w.png': wide, 't.png': tall});
    final b = run(
      'b',
      [ok('w'), ok('t')],
      {
        'w.png': png(40, 10, [255, 255, 255, 255]),
        't.png': png(10, 40, [255, 255, 255, 255]),
      },
    );
    // The wide pair stacks (40 + 2 gutters), the tall pair sits side by
    // side (3 x 10 + 4 gutters); both leave the gutters to the title.
    final layouts = compositeLayouts(a, b, direction: CompositeDirection.auto);
    expect(
      {for (final layout in layouts) layout.title},
      {(40, img.arial24.base), (62, img.arial24.base)},
    );
    expect(compositeLayouts(a, a, direction: CompositeDirection.auto), isEmpty);
    expect(
      compositeLayouts(
        run('e', const [], const {}),
        run('f', const [], const {}),
        direction: CompositeDirection.auto,
      ),
      isEmpty,
    );
  });

  test('a sheet takes the title drawn for its own size, and none when '
      'there is none for it', () async {
    final a = run('a', [ok('x')], {'x.png': png(2, 2)});
    final b = run(
      'b',
      [ok('x')],
      {
        'x.png': png(2, 2, [255, 255, 255, 255]),
      },
    );
    final layout = CompositeLayout((2, 2));
    Future<int> height(Map<(int, int), img.Image> titles) async {
      final dir = tempDir();
      await diffRuns(
        a,
        b,
        dir: dir,
        composite: CompositeDirection.auto,
        titles: titles,
      );
      return img
          .decodePng(File(p.join(dir, 'x-composite.png')).readAsBytesSync())!
          .height;
    }

    final title = img.Image(width: 38, height: 20, numChannels: 4);
    expect(layout.title, (38, img.arial24.base));
    expect(
      await height({layout.title: title}),
      layout.height + layout.gutter + 20,
    );
    // A title drawn for sheets of another size is not this sheet's.
    expect(await height({(100, img.arial24.base): title}), layout.height);
    expect(await height(const {}), layout.height);
  });

  test('bytes that are not a PNG have no header size', () {
    final a = run(
      'a',
      [ok('x')],
      {
        'x.png': const [1, 2, 3, 4],
      },
    );
    final b = run('b', [ok('x')], {'x.png': png(2, 2)});
    expect(
      () => compositeLayouts(a, b, direction: CompositeDirection.auto),
      throwsFormatException,
    );
  });

  test('one differing pixel is a change', () async {
    final pixel = img.Image(width: 100, height: 100, numChannels: 4);
    img.fill(pixel, color: img.ColorRgba8(0, 0, 0, 255));
    pixel.setPixelRgba(5, 5, 255, 0, 0, 255);
    final a = run('a', [ok('x')], {'x.png': png(100, 100)});
    final b = run('b', [ok('x')], {'x.png': img.encodePng(pixel)});
    final diff = await diffRuns(a, b);
    expect(diff.entries.single.status, DiffStatus.changed);
    expect(diff.entries.single.diffRatio, 0.0001);
  });
}
