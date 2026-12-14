import 'package:shutter/src/diff/run_diff.dart';
import 'package:shutter/src/run/setup.dart';
import 'package:shutter/src/run/shot_run.dart';
import 'package:test/test.dart';

void main() {
  ShotDiff diff(List<DiffStatus> statuses) => ShotDiff(
    before: '/r',
    after: '/s',
    beforeSetup: const ShotSetup(),
    afterSetup: const ShotSetup(),
    entries: [
      for (final (i, s) in statuses.indexed)
        ShotDiffEntry(
          status: s,
          shot: ShotResult(id: '$i', status: ShotStatus.ok, name: '$i'),
        ),
    ],
  );

  test('changes: any entry that is not unchanged', () {
    expect(diff([]).hasChanges, isFalse);
    expect(diff([DiffStatus.unchanged]).hasChanges, isFalse);
    expect(diff([DiffStatus.unchanged, DiffStatus.added]).hasChanges, isTrue);
  });
}
