import 'dart:async';
import 'dart:io';

import 'package:shutter/src/interrupted.dart';
import 'package:test/test.dart';

void main() {
  test('exits as a shell reports the signal', () {
    expect(const Interrupted(ProcessSignal.sigint).exitCode, 130);
    const terminated = Interrupted(ProcessSignal.sigterm);
    expect(terminated.exitCode, 143);
    expect('$terminated', 'interrupted by SIGTERM');
  });

  test('SIGTERM is watched except on Windows', () {
    expect(terminationSignals(isWindows: false), hasLength(2));
    expect(terminationSignals(isWindows: true), hasLength(1));
  });

  group('interruptible', () {
    Future<int> run(
      Future<int> Function() body, [
      List<Stream<ProcessSignal>> signals = const [],
    ]) => interruptible(signals, body, stop: (_) {});

    test(
      'without a signal, gives the value or the error of its body',
      () async {
        expect(await run(() async => 1), 1);
        await expectLater(
          run(() async => throw const FormatException('x')),
          throwsFormatException,
        );
      },
    );

    test('after a signal, throws it once the body has ended, whichever way, '
        'and listens no longer', () async {
      for (final fails in [false, true]) {
        final signals = StreamController<ProcessSignal>();
        addTearDown(signals.close);
        final stopped = Completer<void>();
        var ended = false;
        signals.add(ProcessSignal.sigterm);
        await expectLater(
          interruptible([signals.stream], () async {
            await stopped.future;
            ended = true;
            if (fails) throw const FormatException('x');
          }, stop: (_) => stopped.complete()),
          throwsA(isA<Interrupted>()),
        );
        expect(ended, isTrue);
        expect(signals.hasListener, isFalse);
      }
    });

    test("a signal sent during the body's last synchronous work "
        'counts', () async {
      for (final fails in [false, true]) {
        await expectLater(
          run(() async {
            Process.killPid(pid, ProcessSignal.sigusr1);
            sleep(const Duration(milliseconds: 50));
            if (fails) throw const FormatException('x');
            return 1;
          }, [ProcessSignal.sigusr1.watch()]),
          throwsA(isA<Interrupted>()),
          reason: 'fails: $fails',
        );
      }
    }, testOn: '!windows');
  });
}
