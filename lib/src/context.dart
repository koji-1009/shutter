import 'dart:io';

import 'package:path/path.dart' as p;

import 'engine/engine.dart';
import 'engine/flutter_test_engine.dart';
import 'fonts/font_cache.dart';
import 'project/flutter_sdk.dart';
import 'project/process_runner.dart';
import 'project/project.dart';

/// Builds the engine for a located SDK.
typedef EngineFactory = Engine Function(FlutterSdk sdk);

/// Everything a command reads from the outside world. Production uses
/// the defaults; tests substitute a directory, a clock, an environment,
/// and a fake engine.
///
/// The command line gives the [signals] that end it, which stop what it is
/// doing, `flutter test` included, and have it clean up. The library
/// gives none: they are the host program's to handle.
class ShutterContext {
  new({
    String? workingDirectory,
    DateTime Function()? clock,
    Map<String, String>? environment,
    EngineFactory? engineFactory,
    this.signals = const [],
  }) : workingDirectory = workingDirectory ?? Directory.current.path,
       clock = clock ?? DateTime.now,
       environment = environment ?? Platform.environment,
       engineFactory =
           engineFactory ??
           ((sdk) => FlutterTestEngine(
             sdk: sdk,
             processRunner: forwarding(signals),
             fetchFont: (url) => fetchUrl(url, signals: signals),
           ));

  final String workingDirectory;
  final DateTime Function() clock;
  final Map<String, String> environment;
  final EngineFactory engineFactory;
  final List<Stream<ProcessSignal>> signals;

  Project project() => Project.find(workingDirectory);

  FlutterSdk sdk() => FlutterSdk.require(environment: environment);

  /// Absolute, normalised path of [path], relative to [workingDirectory]
  /// unless absolute.
  String resolve(String path) => p.normalize(p.join(workingDirectory, path));
}
