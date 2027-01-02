import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../fonts/font_cache.dart';
import '../fonts/google_fonts.dart';
import '../fonts/host_fonts.dart';
import '../project/flutter_sdk.dart';
import '../project/process_runner.dart';
import '../project/project.dart';
import '../run/manifest.dart';
import '../run/shot_run.dart';
import '../scan/candidate.dart';
import 'design.dart';
import 'engine.dart';
import 'generator.dart';
import 'progress.dart';
import 'test_output.dart';

/// Captures after the first that may add fonts: google_fonts files, or
/// host fonts for characters no fallback font draws. A font can surface
/// only once another loads (a style resolved later in the build), so one
/// retry is not always enough.
const _maxFontRounds = 3;

/// `flutter test` exits 79 when a suite registers no tests.
const _noTestsRan = 79;

/// One capture: the shots; per shot id, the google_fonts files that
/// failed to load; the text laid out; and the font files loaded, by
/// family.
typedef _Pass = ({
  List<ShotResult> shots,
  Map<String, Set<String>> missingFonts,
  List<LaidOutText> texts,
  Map<String, List<String>> fontFiles,
});

/// Engine v1: generates a `flutter_test` suite in a per-run directory,
/// `.dart_tool/shutter/test/<run-id>/`, runs it with `flutter test`, and
/// deletes the directory.
class FlutterTestEngine implements Engine {
  new({
    required this.sdk,
    ProcessRunner? processRunner,
    this.fetchFont,
    this.hostFallback = HostFallback.forHost,
  }) : _run = processRunner ?? runProcess;

  final FlutterSdk sdk;
  final ProcessRunner _run;

  /// Downloads missing google_fonts files; [fetchUrl] when null.
  final FontFetcher? fetchFont;

  /// The host fonts a project's text falls back to.
  final HostFallback Function(Project project) hostFallback;

  /// Captures; when google_fonts reports files missing from the cache,
  /// downloads them all, and when text holds characters no fallback font
  /// draws, adds host fonts drawing them; then captures again, until no
  /// font is added. Shots still missing a google_fonts file become errors
  /// naming it.
  @override
  Future<List<ShotResult>> capture(CaptureRequest request) async {
    final googleFonts = request.project.packageRoot('google_fonts');
    final cache = FontCache(request.project.googleFontsDir, fetch: fetchFont);
    final fetch = googleFonts == null
        ? null
        : _GoogleFontsFetch(googleFonts, cache);
    final design = DesignSupport.detect(request.project, sdk);
    final fallback = hostFallback(request.project);
    Future<_Pass> shoot(int round) {
      request.onProgress?.call(RenderStarted(round));
      return _capture(
        request,
        design,
        cache.list(),
        fallback.families(),
        googleFonts: googleFonts != null,
        round: round,
      );
    }

    var pass = await shoot(1);
    for (var round = 2; round <= _maxFontRounds + 1; round++) {
      var added = fallback.cover(pass.texts, pass.fontFiles);
      if (fetch != null) {
        added =
            await fetch.add({
              for (final keys in pass.missingFonts.values) ...keys,
            }, request.onProgress) ||
            added;
      }
      if (!added) break;
      pass = await shoot(round);
    }
    return [
      for (final shot in pass.shots)
        if (pass.missingFonts[shot.id]?.firstOrNull case final key?)
          _withError(
            shot,
            fetch?.failures[key] ??
                'google_fonts file $key could not be loaded',
          )
        else
          shot,
    ];
  }

  /// [shot] as an `error` shot pointing at its preview, keeping
  /// everything else.
  ShotResult _withError(ShotResult shot, String error) => ShotResult(
    id: shot.id,
    status: ShotStatus.error,
    file: shot.file,
    line: shot.line,
    name: shot.name,
    size: shot.size,
    brightness: shot.brightness,
    textScaleFactor: shot.textScaleFactor,
    png: shot.png,
    error: error,
    at: shot.location,
  );

  /// One capture, the [round]th. Returns the shots; per shot id, the
  /// google_fonts files (hashes) that failed to load; the text laid out;
  /// and the font files loaded. When the generated test does not compile,
  /// every shot is an error carrying the first compiler error.
  Future<_Pass> _capture(
    CaptureRequest request,
    DesignSupport design,
    List<CachedFont> fonts,
    Map<String, List<String>> fallbackFonts, {
    required bool googleFonts,
    required int round,
  }) async {
    final project = request.project;
    final testPath = writeGeneratedTest(
      GeneratorConfig(
        request: request,
        materialFontsDir: sdk.materialFontsDir,
        design: design,
        googleFonts: googleFonts,
        fonts: fonts,
        fallbackFonts: fallbackFonts,
      ),
    );
    final onProgress = request.onProgress;
    final testNames = <int, String>{};
    final ProcessResult result;
    try {
      result = await _run(
        sdk.executable(),
        [
          'test',
          p.relative(testPath, from: project.root),
          '--reporter',
          'json',
          if (File(project.packageConfigPath).existsSync()) '--no-pub',
        ],
        workingDirectory: project.root,
        onStdoutLine: onProgress == null
            ? null
            : (line) {
                if (finishedShot(line, testNames) case final id?) {
                  onProgress(ShotRendered(round, id));
                }
              },
      );
    } finally {
      Directory(p.dirname(testPath)).deleteSync(recursive: true);
    }
    final results = _readResults(request.runDir);
    final failed =
        results.shots.isEmpty &&
        result.exitCode != 0 &&
        result.exitCode != _noTestsRan;
    return (
      shots: [
        for (final library in request.libraries)
          for (final c in library.candidates)
            if (c.error case final error?) _candidateError(c, error),
        if (failed)
          ..._failedShots(
            request,
            _failure(
              testOutput('${result.stdout}', '${result.stderr}'),
              root: project.root,
              generatedDir: p.dirname(testPath),
            ),
          )
        else
          ...results.shots,
      ],
      missingFonts: results.missingFonts,
      texts: results.texts,
      fontFiles: results.fontFiles,
    );
  }

  /// Why a `flutter test` that captured nothing failed: its first
  /// compiler error, else the end of its [output].
  String _failure(
    String output, {
    required String root,
    required String generatedDir,
  }) =>
      firstCompileError(output, root: root, generatedDir: generatedDir) ??
      lastLines(output);

  /// An error shot carrying [message] for every candidate the generated
  /// test holds, and for the widget.
  List<ShotResult> _failedShots(CaptureRequest request, String message) => [
    for (final library in request.libraries)
      for (final c in library.candidates)
        if (c.error == null) _candidateError(c, message),
    if (request.widget case final widget?)
      ShotResult(
        id: '${widget.staticId}.0',
        status: ShotStatus.error,
        name: widget.source,
        error: message,
      ),
  ];

  ShotResult _candidateError(Candidate c, String error) => ShotResult(
    id: '${c.staticId}.0',
    status: ShotStatus.error,
    file: c.file,
    line: c.line,
    name: c.symbol,
    error: error,
    at: '${c.file}:${c.line}:${c.column}',
  );

  /// Reads and removes `<runDir>/.results/`: each shot, its
  /// `missing_fonts` and its `text`, and the font files the harness loaded
  /// (`fonts.loaded`). A shot the harness planned (`<id>.planned`) but
  /// never finished (`<id>.json`) is reported with the planned error.
  _Pass _readResults(String runDir) {
    final shots = <ShotResult>[];
    final missingFonts = <String, Set<String>>{};
    final texts = <LaidOutText>[];
    final fontFiles = <String, List<String>>{};
    final results = <String, Map<String, Object?>>{};
    final planned = <String, Map<String, Object?>>{};
    final dir = Directory(p.join(runDir, '.results'));
    if (dir.existsSync()) {
      for (final file in dir.listSync().whereType<File>()) {
        final extension = p.extension(file.path);
        if (!const {'.json', '.planned', '.loaded'}.contains(extension)) {
          continue;
        }
        final json =
            jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
        switch (extension) {
          case '.json':
            results[json['id']! as String] = json;
          case '.planned':
            planned[json['id']! as String] = json;
          default:
            for (final MapEntry(:key, :value) in json.entries) {
              fontFiles[key] = (value! as List<Object?>).cast<String>();
            }
        }
      }
      dir.deleteSync(recursive: true);
    }
    for (final json in {...planned, ...results}.values) {
      final shot = shotFromJson(json, dir: runDir);
      shots.add(shot);
      if (json['missing_fonts'] case final List<Object?> hashes) {
        missingFonts[shot.id] = hashes.cast<String>().toSet();
      }
      if (json['text'] case final List<Object?> text) {
        for (final style in text.cast<Map<String, Object?>>()) {
          texts.add((
            families: (style['families']! as List<Object?>).cast<String>(),
            codePoints: (style['code_points']! as List<Object?>)
                .cast<int>()
                .toSet(),
          ));
        }
      }
    }
    return (
      shots: shots,
      missingFonts: missingFonts,
      texts: texts,
      fontFiles: fontFiles,
    );
  }
}

/// The google_fonts files one capture downloads into [cache], from the
/// google_fonts package at [package], and why the others could not be.
class _GoogleFontsFetch(final String package, final FontCache cache) {
  /// Each file the package knows, by hash and by `<Family>-<Variant>`
  /// asset name, which is the key when the project disallows runtime
  /// fetching. Read on the first download.
  final _known = <String, GoogleFontFile>{};

  /// Why each file that could not be added was not, by key.
  final failures = <String, String>{};

  /// Downloads the files [keys] name that were not tried yet, telling
  /// [onProgress] of those it downloads. Returns whether any was added.
  Future<bool> add(
    Set<String> keys,
    void Function(ShotProgress event)? onProgress,
  ) async {
    final pending = keys.difference(failures.keys.toSet());
    if (pending.isEmpty) return false;
    if (_known.isEmpty) {
      for (final font in scanGoogleFonts(package).values) {
        _known[font.hash] = font;
        _known[p.basenameWithoutExtension(font.assetName)] = font;
      }
    }
    final downloads = {
      for (final key in pending)
        if (_known[key] case final font?) font.assetName,
    };
    if (downloads.isNotEmpty) {
      onProgress?.call(FontsDownloading([...downloads]));
    }
    var added = false;
    Future<void> fetch(String key) async {
      final font = _known[key];
      if (font == null) {
        failures[key] =
            'google_fonts file $key is unknown to the google_fonts '
            'package at $package';
        return;
      }
      final reason = await cache.add(font);
      if (reason == null) {
        added = true;
      } else {
        failures[key] =
            'google_fonts ${font.assetName} is not cached and could '
            'not be downloaded: $reason';
      }
    }

    await Future.wait(pending.map(fetch));
    return added;
  }
}
