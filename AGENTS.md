# Agent Guidelines

Conventions for AI coding agents (Claude Code, Cursor, Codex, etc.) and human contributors working on this repository. Operational rules first; rationale second. If a rule lives elsewhere (CHANGELOG, README, `doc/manual.md`, `doc/agent.md`), link rather than duplicate.

## Repository layout

* `bin/shutter.dart` — minimal CLI entrypoint; defers to `lib/src/entry_point.dart`.
* `lib/shutter.dart` — the public library: `shot`, `diff`, `doctor`, and `prune` as functions, for Dart tools that shoot without starting a process. Everything else under `lib/src/` is private to the package.
* `lib/src/api/` — the library's functions (`shot.dart`, `diff.dart`, `doctor.dart`, `prune.dart`) and the types `shot` and `diff` take (`shot_types.dart`, `diff_types.dart`), which import none of the functions; `shoot.dart`, the run that `shutter shot` and `shot` share: it checks the `ShotSetup`, which `shutter shot` builds from its options, and shoots; and `compare.dart`, the comparison `shutter diff` and `diff` share. What they return is the run and diff layers' own model, which the commands report.
* `lib/src/entry_point.dart` — `runApp` (guarded zone) and `runShutter` (exception → sysexits mapping). Tests drive `runShutter` with a `ShutterContext`.
* `lib/src/context.dart` — `ShutterContext`, which carries the working directory, clock, environment, and engine factory, so the library's functions and the commands run in tests without Flutter.
* `lib/src/interrupted.dart` — `interruptible`, which ends work at the signals the command line gives its `ShutterContext` and throws `Interrupted`, for the callers to clean up; work that outlasts a moment while a run or diff directory is unfinished goes through it.
* `lib/src/shutter_exception.dart` — expected failures with their sysexits code; `lib/src/version.dart` — `packageVersion`, generated from `pubspec.yaml` by `dart run build_version@2.2.1`; `lib/src/dart_literal.dart` — Dart string and color literals for generated code; `lib/src/numbers.dart` — numbers as the manifest and the reports write them.
* `lib/src/cli/` — `CommandRunner` plus one file per subcommand. `shot_options.dart` parses `shot`'s arguments; `shot_command.dart` is `semantics` too. `agent_text.dart` and `manual_text.dart` are const mirrors of `doc/agent.md` and `doc/manual.md`; `test/cli/text_parity_test.dart` enforces byte equality. `text_command.dart` prints a mirror's core (the text before its first `## ` heading), the sections named by their heading's slug, or `all`; `test/cli/text_command_test.dart` checks each core's index against the headings and its size.
* `lib/src/project/` — project root and pubspec fields, preview-dir convention, Flutter SDK lookup, and the seam the engine runs processes through.
* `lib/src/scan/` — the previews of the preview files `shot` is given, with the analyzer's resolution: which annotations are previews, and each name they use rewritten through an import prefix. `analysis.dart` keeps the analysis between scans of the same project. Tests resolve against a stub `package:flutter` (`test/helpers.dart`) and the Dart SDK running them.
* `lib/src/engine/` — the only swappable layer. `Engine` is the interface, telling of its progress with the events in `progress.dart`; `FlutterTestEngine` generates `.dart_tool/shutter/test/<run-id>/` (`generator.dart`, `design.dart`, `widget_shot.dart`, with the header and helper library they share in `generated_source.dart`), runs `flutter test`, and reads its output (`test_output.dart`). `harness_text.dart` is the Flutter-side runtime, shipped as a const string so target projects gain no dependency.
* `lib/src/fonts/` — the google_fonts file list the project resolves, and the download cache under `.dart_tool/shutter/fonts/google_fonts/`; the host fonts every run falls back to (`host_font_list.dart`), the host's fonts and what each draws (`cmap.dart`, indexed under `.dart_tool/shutter/fonts/host/`), and the fonts picked for a run's text (`host_fonts.dart`).
* `lib/src/run/` — run ids; `shot_run.dart`, `ShotRun` and its `ShotResult`s, with absolute paths; `manifest.dart`, a `ShotRun` read from and written to `manifest.json`; run lookup and pruning (`run_store.dart`); `setup.dart`, `ShotSetup`, what a run is shot with: the one declaration of each setting and its default, which `shot`, `shutter shot`'s options, the engine, the manifest, the reports, and `diff` share; `interaction.dart`, the actions; `logical_size.dart`, the sizes; `locale_codes.dart`, the language tag of `--locale`, read as `dart:ui`'s `Locale` reads it.
* `lib/src/diff/` — pixel comparison and classification into a `ShotDiff` (`run_diff.dart`). Pure Dart (`package:image`).
* `lib/src/reporters/` — the YAML output of `shot` and `diff`.
* `example/` — Flutter app with previews; the e2e tests copy it under `.dart_tool/shutter_e2e/` and shoot it. Each copy keeps its `build/` and `.dart_tool/` from one run to the next, so `flutter test` compiles only what changed; delete the directory to start cold.
* `skills/shutter-*/SKILL.md` — agent skills shipped with the package ([package skills](https://dart.dev/tools/pub/package-skills)). They say when to use shutter and defer to `shutter agent`; keep the playbook in `doc/agent.md`, not here. `test/skills_test.dart` checks names and frontmatter.
* `test/` mirrors `lib/src/`; `test/e2e/` is tagged `e2e` and needs a Flutter SDK.

## Workflow before every commit

Run, in this order, and address every finding:

```bash
dart format .
dart run dapper .
dart analyze
dart test
dart pub run coverage:test_with_coverage   # 100% line coverage required
dart test -P e2e                           # needs Flutter; drives example/
```

* `dart analyze` — strict lints are on; fix info-level findings too.
* 100% line coverage on `lib/` is a correctness signal: an uncovered line is read as dead code to delete, not a gap to paper over. The coverage run excludes `e2e`, so every line must be reachable from unit tests with fakes.
* The harness (`harness_text.dart`) is not measured by coverage; the e2e tests compile it, run it, and `flutter analyze` the generated files.

## Code style

* snake_case filenames in `lib/src/`; no leading-underscore filenames.
* Match the surrounding code's voice and comment density.
* Dart 3.13 features (primary constructors, records, patterns, dot shorthand, null-aware elements) are welcome where they read clearly. Target projects are Flutter 3.47+ (Dart 3.13+), so this holds for the harness and generated code too.
* Classes whose constructor only stores its parameters use a primary constructor, with each field's doc comment on its parameter.
* No tombstone comments when removing code; the "why" lives in the commit body.

## Documentation conventions

* README, AGENTS, CHANGELOG, and everything under `doc/` are English-only.
* One markdown bullet or sentence per source line. Don't soft-wrap mid-sentence.
* README is "back of the box". Operator detail goes to `doc/manual.md` (mirrored as `shutter manual`); the agent walkthrough goes to `doc/agent.md` (mirrored as `shutter agent`). After editing either, run `dart run dapper .` and copy the result into its `*_text.dart` mirror.
* In `doc/agent.md` and `doc/manual.md`, every `## ` heading outside fenced code starts a section the command prints on its own, and the core lists each one in a bullet that opens with its slug in backticks and a colon; the core uses no `## ` heading of its own.
* Don't reference `tmp/` paths from tracked files.

## Changing the harness

`lib/src/engine/harness_text.dart` is Flutter code inside a raw string. It must not contain `'''`. After editing it, run `dart test -P e2e`: it renders `example/`, checks classifications, error locations, and PNG sizes, and runs `flutter analyze` on the generated files.

## Commits

* Conventional Commits 1.0.0 — `<type>[scope]: <description>`.
* One commit per logical unit; don't bundle reformatting with feature work.
* Sign commits when your git is configured for signing.
* Keep commit messages and PR bodies free of pre-merge hygiene stamps (test counts, coverage percentages).
* AI-authored commits carry a `Co-Authored-By: <model name> <noreply@anthropic.com>` footer naming the model the session actually runs.

## Release flow

1. Bump `version:` in `pubspec.yaml`, then run `dart run build_version@2.2.1` to regenerate `lib/src/version.dart`; CI's `dart run build_version@2.2.1 --check` fails when they drift.
2. Add a `## X.Y.Z` section to `CHANGELOG.md`.
3. Run `dart pub publish --dry-run` and check the archive contents against `.pubignore`.
4. The release commit is `chore(release): X.Y.Z` on a `release/vX.Y.Z` branch, merged via PR.

## Scratch space

`./tmp/` is gitignored. Put plans, intermediate artefacts, and debug scripts there. Nothing under `tmp/` may be referenced from tracked files.
