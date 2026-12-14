import 'dart:io';

import 'package:path/path.dart' as p;

import '../dart_literal.dart';
import '../fonts/font_cache.dart';
import '../run/interaction.dart';
import '../run/locale_codes.dart';
import '../run/logical_size.dart';
import '../run/setup.dart';
import '../scan/candidate.dart';
import 'design.dart';
import 'engine.dart';
import 'generated_source.dart';
import 'harness_text.dart';

/// Settings baked into the generated test.
class const GeneratorConfig({
  required final CaptureRequest request,

  /// Where the Flutter SDK caches Roboto and MaterialIcons.
  required final String materialFontsDir,

  /// Design libraries for the default shell and the theme font fallback.
  required final DesignSupport design,

  /// The project depends on google_fonts.
  required final bool googleFonts,

  /// Cached google_fonts files to register and serve as assets.
  required final List<CachedFont> fonts,

  /// Host font files by family, in fallback order.
  final Map<String, List<String>> fallbackFonts = const {},
});

/// Name of the helper library shooting [CaptureRequest.widget].
const _widgetHelper = 'widget';

/// Writes `.dart_tool/shutter/test/<run-id>/`: the harness, the design library
/// adapters, one helper library per source library (and one for the
/// `--widget`), and `shutter_test.dart` tying them together. Each run has
/// its own directory, so concurrent shots do not overwrite each other's
/// code.
/// Candidates with an [Candidate.error] are left out.
///
/// Returns the path of `shutter_test.dart`.
String writeGeneratedTest(GeneratorConfig config) {
  final request = config.request;
  final dir = p.join(request.project.testDir, p.basename(request.runDir));
  if (Directory(dir).existsSync()) Directory(dir).deleteSync(recursive: true);
  Directory(p.join(dir, 'sources')).createSync(recursive: true);
  File(p.join(dir, 'shutter_harness.dart')).writeAsStringSync(harnessText);
  File(p.join(dir, 'shutter_design.dart'))
      .writeAsStringSync(designSource(config.design));

  final helpers = <String>[];
  for (final (i, library) in request.libraries.indexed) {
    final source = helperSource(library);
    if (source == null) continue;
    File(p.join(dir, 'sources', 'l$i.dart')).writeAsStringSync(source);
    helpers.add('l$i');
  }
  if (request.widget case final widget?) {
    File(p.join(dir, 'sources', '$_widgetHelper.dart'))
        .writeAsStringSync(widget.helperSource());
    helpers.add(_widgetHelper);
  }

  final testPath = p.join(dir, 'shutter_test.dart');
  File(testPath).writeAsStringSync(mainSource(helpers, config));
  return testPath;
}

/// Source of the helper library for [library]: the prefixed imports its
/// candidates reach names through, and `entries()`. Null when no
/// candidate can be shot.
String? helperSource(SourceLibrary library) {
  final candidates = [
    for (final c in library.candidates)
      if (c.error == null) c,
  ];
  if (candidates.isEmpty) return null;
  return helperLibrary(
    source: library.file,
    imports: library.imports,
    entries: [
      for (final c in candidates)
        {
          'id': "'${c.staticId}'",
          'file': dartString(c.file),
          'line': '${c.line}',
          'symbol': dartString(c.symbol),
          'annotation': '() => ${c.annotation}',
          'target': c.target,
        },
    ],
  );
}

/// Source of `shutter_test.dart`.
String mainSource(List<String> helpers, GeneratorConfig config) {
  final request = config.request;
  final setup = request.setup;
  final project = request.project;
  final shell = switch (setup.shell) {
    final shell? => project.absolute(shell.path),
    null => null,
  };
  final buffer = StringBuffer(generatedHeader)..writeln();
  if (shell != null) {
    // A shell outside lib/ (say under .dart_tool/) has no package: URI.
    final uri = p.isWithin(project.libDir, shell)
        ? project.packageUri(shell)
        : Uri.file(shell).toString();
    buffer.writeln("import '$uri' as \$shell;");
  }
  buffer
    ..writeln(r"import 'shutter_design.dart' as $design;")
    ..writeln(r"import 'shutter_harness.dart' as $shutter;");
  for (final (i, helper) in helpers.indexed) {
    buffer.writeln("import 'sources/$helper.dart' as \$s$i;");
  }
  buffer
    ..writeln()
    ..writeln('void main() {')
    ..writeln(r'  $shutter.run(')
    ..writeln(r'    config: const $shutter.ShutterConfig(')
    ..writeln('      runDir: ${dartString(request.runDir)},')
    ..writeln('      projectRoot: ${dartString(project.root)},')
    ..writeln('      packageName: ${dartString(project.name)},')
    ..writeln('      materialFontsDir: ${dartString(config.materialFontsDir)},')
    ..writeln('      settleMs: ${request.settleMs},')
    ..writeln('      googleFonts: ${config.googleFonts},');
  if (setup.actions.isNotEmpty) {
    buffer.writeln('      actions: [');
    for (final action in setup.actions) {
      buffer.writeln('        ${_actionSource(action)},');
    }
    buffer.writeln('      ],');
  }
  if (setup.capture case ScreenCapture(:final viewport)) {
    buffer.writeln('      screen: true,');
    if (viewport case LogicalSize(:final width, :final height)?) {
      buffer.writeln('      viewport: ($width, $height),');
    }
  }
  if (setup.keyboard case Keyboard(:final height, :final tint)?) {
    buffer.writeln('      keyboard: $height,');
    if (tint != null) {
      buffer.writeln('      keyboardTint: ${colorLiteral(tint)},');
    }
  }
  if (setup.networkImages.isNotEmpty) {
    buffer.writeln('      networkImages: {');
    for (final MapEntry(:key, :value) in setup.networkImages.entries) {
      final path = project.absolute(value.path);
      buffer.writeln('        ${dartString(key)}: ${dartString(path)},');
    }
    buffer.writeln('      },');
  }
  const plain = ShotSetup();
  if (setup.semantics) buffer.writeln('      semantics: true,');
  if (setup.platform != plain.platform) {
    buffer.writeln('      platform: .${setup.platform.targetPlatform},');
  }
  if (setup.pixelRatio != plain.pixelRatio) {
    buffer.writeln('      pixelRatio: ${setup.pixelRatio},');
  }
  if (setup.safeArea case SafeAreaInsets(:final top, :final bottom)?) {
    buffer.writeln('      safeArea: ($top, $bottom),');
  }
  if (setup.brightness != plain.brightness) {
    buffer.writeln('      brightness: .${setup.brightness.name},');
  }
  if (setup.textScale != plain.textScale) {
    buffer.writeln('      textScale: ${setup.textScale},');
  }
  if (setup.locale case final tag?) {
    final (language, script, country) = localeCodes(tag);
    final codes = [
      for (final code in [language, script, country])
        code == null ? 'null' : dartString(code),
    ];
    buffer.writeln('      locale: (${codes.join(', ')}),');
  }
  if (config.fallbackFonts.isNotEmpty) {
    buffer.writeln('      fallbackFonts: {');
    for (final MapEntry(:key, :value) in config.fallbackFonts.entries) {
      buffer.writeln(
        '        ${dartString(key)}: [${value.map(dartString).join(', ')}],',
      );
    }
    buffer.writeln('      },');
  }
  buffer
    ..writeln('    ),')
    ..writeln(r'    defaultShell: $design.defaultShell,')
    ..writeln(r'    themeFallback: $design.themeFallback,');
  if (shell != null) buffer.writeln(r'    shell: $shell.shell,');
  if (config.fonts.isNotEmpty) {
    buffer.writeln('    fonts: [');
    for (final cached in config.fonts) {
      buffer
        ..writeln(r'      $shutter.ShutterFont(')
        ..writeln(
          '        family: ${dartString(cached.font.registeredFamily)},',
        )
        ..writeln('        asset: ${dartString(cached.font.assetName)},')
        ..writeln('        path: ${dartString(cached.path)},')
        ..writeln('      ),');
    }
    buffer.writeln('    ],');
  }
  buffer.writeln('    entries: [');
  for (var i = 0; i < helpers.length; i++) {
    buffer.writeln('      ...\$s$i.entries(),');
  }
  buffer
    ..writeln('    ],')
    ..writeln('  );')
    ..writeln('}');
  return buffer.toString();
}

/// The harness's `ShutterAction` for [action], as Dart source.
String _actionSource(ShotAction action) {
  final text = switch (action.text) {
    final text? => ', text: ${dartString(text)}',
    null => '',
  };
  final ShotTarget(:by, :value) = action.target;
  return '\$shutter.ShutterAction(.${action.kind.name}, .${by.name}, '
      '${dartString(value)}$text)';
}
