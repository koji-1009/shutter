import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shutter/src/dart_literal.dart';
import 'package:shutter/src/engine/design.dart';
import 'package:shutter/src/engine/engine.dart';
import 'package:shutter/src/engine/generator.dart';
import 'package:shutter/src/engine/harness_text.dart';
import 'package:shutter/src/engine/widget_shot.dart';
import 'package:shutter/src/fonts/font_cache.dart';
import 'package:shutter/src/fonts/google_fonts.dart';
import 'package:shutter/src/project/project.dart';
import 'package:shutter/src/run/interaction.dart';
import 'package:shutter/src/run/logical_size.dart';
import 'package:shutter/src/run/setup.dart';
import 'package:shutter/src/scan/candidate.dart';
import 'package:test/test.dart';

import '../helpers.dart';

Candidate candidate(String symbol, {String? error, int line = 1}) => Candidate(
  file: 'lib/a.dart',
  line: line,
  column: 1,
  symbol: symbol,
  annotationIndex: 0,
  annotation: r"const $i0.Preview(name: 'x')",
  target: '\$i1.$symbol',
  error: error,
);

SourceLibrary library(
  List<Candidate> candidates, {
  String file = 'lib/a.dart',
}) => SourceLibrary(
  file: file,
  imports: [
    r"import 'package:flutter/widget_previews.dart' as $i0;",
    r"import 'package:app/a.dart' as $i1;",
  ],
  candidates: candidates,
);

GeneratorConfig config(
  Project project, {
  List<SourceLibrary> libraries = const [],
  WidgetShot? widget,
  String? shell,
  bool googleFonts = false,
  List<CachedFont> fonts = const [],
}) => GeneratorConfig(
  request: CaptureRequest(
    project: project,
    libraries: libraries,
    runDir: '/runs/r1',
    settleMs: 300,
    widget: widget,
    setup: ShotSetup(
      shell: shell == null ? null : ShotFile(project.shown(shell), sha256: ''),
    ),
  ),
  materialFontsDir: '/sdk/fonts',
  design: const DesignSupport(available: [], shell: null),
  googleFonts: googleFonts,
  fonts: fonts,
);

void main() {
  test('helperSource leaves out candidates with an error; null when none '
      'is left', () {
    final source = helperSource(
      library([candidate('a'), candidate('B.new'), candidate('c', error: 'x')]),
    )!;
    // Unprefixed, so a prefixed `dart:core` import does not hide `List`.
    expect(source, contains("import 'dart:core';\n"));
    expect(source, contains(r'target: $i1.a,'));
    expect(source, contains(r'target: $i1.B.new,'));
    expect(source, isNot(contains(r'target: $i1.c,')));
    expect(helperSource(library([candidate('a', error: 'x')])), isNull);
  });

  test('mainSource wraps in the requested shell, by package: URI under '
      'lib/ and by file URI elsewhere, and registers cached fonts', () {
    final project = Project.load(createProject());
    final withShell = mainSource([
      'l1',
    ], config(project, shell: p.join(project.root, 'lib/preview/shell.dart')));
    expect(
      withShell,
      contains(r"import 'package:app/preview/shell.dart' as $shell;"),
    );
    expect(withShell, contains(r'shell: $shell.shell,'));
    expect(withShell, contains(r'...$s0.entries(),'));
    final cached = p.join(project.root, '.dart_tool', 'shutter', 'shell.dart');
    expect(
      mainSource(const [], config(project, shell: cached)),
      contains("import '${Uri.file(cached)}' as \$shell;"),
    );
    final bare = mainSource(const [], config(Project.load(createProject())));
    expect(bare, isNot(contains('shell:')));
    expect(bare, isNot(contains('fonts: [')));

    final withFonts = mainSource(
      const [],
      config(
        Project.load(createProject()),
        googleFonts: true,
        fonts: const [
          CachedFont(
            '/cache/abc.ttf',
            GoogleFontFile(
              family: 'Lobster',
              weight: 400,
              italic: false,
              hash: 'abc',
              length: 1,
            ),
          ),
        ],
      ),
    );
    expect(withFonts, contains('googleFonts: true,'));
    expect(withFonts, contains("asset: 'Lobster-Regular.ttf',"));
  });

  test('mainSource passes the actions and the capture to the harness; '
      'none by default', () {
    final project = Project.load(createProject());
    final source = mainSource(
      const [],
      GeneratorConfig(
        request: CaptureRequest(
          project: project,
          libraries: const [],
          runDir: '/runs/r1',
          settleMs: 300,
          setup: const ShotSetup(
            actions: [
              ShotAction.tap(.text(r"it's $1")),
              ShotAction.enter(.key('name'), "O'Hara"),
              ShotAction.focus(.label('Email')),
            ],
            capture: ScreenCapture(viewport: LogicalSize(390, 844.5)),
            keyboard: Keyboard(336, tint: 0x809E9E9E),
            semantics: true,
            platform: ShotPlatform.ios,
            pixelRatio: 3,
            safeArea: SafeAreaInsets(top: 59, bottom: 34.5),
            brightness: ShotBrightness.dark,
            textScale: 1.3,
            // A project-relative path is served from the project.
            networkImages: {
              r'https://example.com/$a.png': ShotFile('test/a.png', sha256: ''),
            },
            locale: 'zh-Hant-TW',
          ),
        ),
        materialFontsDir: '/sdk/fonts',
        design: const DesignSupport(available: [], shell: null),
        googleFonts: false,
        fonts: const [],
      ),
    );
    expect(
      source,
      contains(
        '      actions: [\n'
        "        \$shutter.ShutterAction(.tap, .text, 'it\\'s \\\$1'),\n"
        "        \$shutter.ShutterAction(.enter, .key, 'name', "
        "text: 'O\\'Hara'),\n"
        "        \$shutter.ShutterAction(.focus, .label, 'Email'),\n"
        '      ],\n'
        '      screen: true,\n'
        '      viewport: (390.0, 844.5),\n'
        '      keyboard: 336.0,\n'
        '      keyboardTint: 0x809E9E9E,\n'
        '      networkImages: {\n'
        "        'https://example.com/\\\$a.png': "
        "${dartString(p.join(project.root, 'test', 'a.png'))},\n"
        '      },\n'
        '      semantics: true,\n'
        '      platform: .iOS,\n'
        '      pixelRatio: 3.0,\n'
        '      safeArea: (59.0, 34.5),\n'
        '      brightness: .dark,\n'
        '      textScale: 1.3,\n'
        "      locale: ('zh', 'Hant', 'TW'),\n",
      ),
    );
    final plain = mainSource(const [], config(project));
    expect(plain, isNot(contains('actions:')));
    expect(plain, isNot(contains('screen:')));
    expect(plain, isNot(contains('viewport:')));
    expect(plain, isNot(contains('keyboard')));
    expect(plain, isNot(contains('networkImages:')));
    expect(plain, isNot(contains('semantics:')));
    expect(plain, isNot(contains('safeArea:')));
    expect(plain, isNot(contains('locale:')));
    // ShotSetup's defaults, which the harness does not repeat.
    expect(
      plain,
      contains(
        '      platform: .android,\n'
        '      pixelRatio: 2.0,\n'
        '      brightness: .light,\n'
        '      textScale: 1.0,\n',
      ),
    );
    final japanese = mainSource(
      const [],
      GeneratorConfig(
        request: CaptureRequest(
          project: project,
          libraries: const [],
          runDir: '/runs/r1',
          settleMs: 300,
          setup: const ShotSetup(locale: 'ja-JP'),
        ),
        materialFontsDir: '/sdk/fonts',
        design: const DesignSupport(available: [], shell: null),
        googleFonts: false,
        fonts: const [],
      ),
    );
    expect(japanese, contains("      locale: ('ja', null, 'JP'),\n"));
  });

  test('a --widget helper imports unprefixed, escapes the expression in the '
      'name, and ids by expression and imports', () {
    const sized = WidgetShot(
      source: r'Text("$x")',
      imports: ['package:app/a.dart'],
      size: (200, 56.5),
    );
    final source = sized.helperSource();
    expect(source, contains("import 'package:app/a.dart';\n"));
    expect(
      source,
      contains(
        r'''Preview(name: 'Text("\$x")', size: $ui.Size(200.0, 56.5))''',
      ),
    );
    expect(source, contains(r'target: () => Text("$x"),'));
    const other = WidgetShot(
      source: r'Text("$x")',
      imports: ['package:app/b.dart'],
    );
    expect(other.staticId, isNot(sized.staticId));
    // Infinity has no literal, and the harness reads a non-finite
    // dimension as unset, so the widget is shot at its own height.
    const tall = WidgetShot(
      source: 'Text("x")',
      imports: [],
      size: (200, double.infinity),
    );
    expect(
      tall.helperSource(),
      contains(r'size: $ui.Size(200.0, double.infinity)'),
    );
    expect(tall.helperSource(), isNot(contains('unbounded:')));
    // --size unbounded: no size, and the entry lifts the width bound too.
    const unbounded = WidgetShot(
      source: 'Text("x")',
      imports: [],
      unbounded: true,
    );
    final unboundedSource = unbounded.helperSource();
    expect(unboundedSource, contains("Preview(name: 'Text(\"x\")')"));
    expect(unboundedSource, contains('    unbounded: true,\n'));
  });

  test('writeGeneratedTest adds the --widget helper', () {
    final project = Project.load(createProject());
    final path = writeGeneratedTest(
      config(
        project,
        widget: const WidgetShot(source: 'A()', imports: []),
      ),
    );
    expect(
      File(p.join(p.dirname(path), 'sources', 'widget.dart')).existsSync(),
      isTrue,
    );
    expect(
      File(path).readAsStringSync(),
      contains(r"import 'sources/widget.dart' as $s0;"),
    );
  });

  test('writeGeneratedTest writes .dart_tool/shutter/test/<run-id>/ afresh '
      'and leaves other runs alone', () {
    final project = Project.load(createProject());
    writeFiles(project.root, {
      '.dart_tool/shutter/test/r1/stale.dart': '',
      '.dart_tool/shutter/test/r0/other.dart': '',
    });
    final path = writeGeneratedTest(
      config(
        project,
        libraries: [
          library([candidate('a')]),
          library([candidate('b', error: 'x')], file: 'lib/b.dart'),
        ],
      ),
    );
    final dir = p.join(project.testDir, 'r1');
    expect(path, p.join(dir, 'shutter_test.dart'));
    expect(
      File(p.join(project.testDir, 'r0', 'other.dart')).existsSync(),
      isTrue,
    );
    final files = Directory(dir)
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => p.relative(f.path, from: dir))
        .toSet();
    expect(files, {
      'shutter_test.dart',
      'shutter_harness.dart',
      'shutter_design.dart',
      p.join('sources', 'l0.dart'),
    });
    expect(
      File(p.join(dir, 'shutter_harness.dart')).readAsStringSync(),
      harnessText,
    );
  });
}
