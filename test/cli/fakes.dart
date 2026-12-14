import 'dart:io';
import 'dart:typed_data';

import 'package:shutter/src/context.dart';
import 'package:shutter/src/engine/engine.dart';
import 'package:shutter/src/run/shot_run.dart';

import '../helpers.dart';

/// Engine returning [shots], writing [bytes] for each shot naming a PNG.
class FakeEngine implements Engine {
  FakeEngine(this.shots, {Uint8List? bytes}) : bytes = bytes ?? pngBytes;

  /// Their PNGs file names in the run directory.
  final List<ShotResult> shots;
  final Uint8List bytes;
  final requests = <CaptureRequest>[];

  @override
  Future<List<ShotResult>> capture(CaptureRequest request) async {
    requests.add(request);
    final captured = [for (final shot in shots) inRun(shot, request.runDir)];
    for (final shot in captured) {
      if (shot.png case final png?) File(png).writeAsBytesSync(bytes);
    }
    return captured;
  }
}

final pngBytes = png(4, 4);

/// A context on [root] with a fake SDK and [engine].
ShutterContext fakeContext(
  String root, {
  Engine? engine,
  String? sdk,
  Map<String, String>? environment,
}) {
  final sdkRoot = sdk ?? createSdk();
  return ShutterContext(
    workingDirectory: root,
    clock: () => DateTime.utc(2026, 9, 18, 10, 15, 30),
    environment: environment ?? {'FLUTTER_ROOT': sdkRoot},
    engineFactory: (sdk) => engine ?? FakeEngine(const []),
  );
}
