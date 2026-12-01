# shutter

[![pub package](https://img.shields.io/pub/v/shutter.svg)](https://pub.dev/packages/shutter)
[![GitHub license](https://img.shields.io/github/license/koji-1009/shutter)](https://github.com/koji-1009/shutter/blob/main/LICENSE)
[![CI](https://github.com/koji-1009/shutter/actions/workflows/analyze.yml/badge.svg)](https://github.com/koji-1009/shutter/actions/workflows/analyze.yml)
[![codecov](https://codecov.io/gh/koji-1009/shutter/branch/main/graph/badge.svg)](https://codecov.io/gh/koji-1009/shutter)

Shutter expresses a change to a Flutter widget as an image: it renders the widget to PNG before and after the edit, pairs the two, and marks the pixels that differ.
The subjects are the `@Preview` functions the project already has, from a single button to a whole `Scaffold` screen; a widget without one gets a small preview file that imports it.
Rendering happens in `flutter test`, without launching the app, and the preview file stays in the project, for the Flutter Widget Previewer and for every later shot.

| before                                                              | after                                                             | `diff --images`                                                   |
| ------------------------------------------------------------------- | ----------------------------------------------------------------- | ----------------------------------------------------------------- |
| ![NotificationTile before](doc/images/notification_tile_before.png) | ![NotificationTile after](doc/images/notification_tile_after.png) | ![Differing pixels in red](doc/images/notification_tile_diff.png) |

The article [Before-and-After Images for Flutter UI Changes, Without Launching the App](https://blog.koji-1009.com/posts/before-and-after-images-for-flutter-ui-changes-without-launching-the-app/) walks through why shutter exists and a first before-and-after.

## When to reach for it

* A change going up for review: the images show what moved, which a description of it cannot.
* A refactor that should change nothing on screen: `diff` calls every shot `unchanged`, or names the ones that changed.
* A widget that might break on screen: an overflow, a `build` that throws, or an image that fails to load comes back as an `error` shot, with `at` naming the `lib/` line behind it, and the PNG still shows the overflow stripes.
* A dependency you just added or upgraded: shoot the screens that use it before and after, and the diff names the ones its defaults changed.
* A change to what TalkBack and VoiceOver read: `shutter semantics` draws the semantics tree, so a button removed from it or a new label shows in the diff when the pixels do not change.

> **AI agents — start here:** run `shutter agent` before driving the tool. It is the step-by-step playbook: choosing the previews to shoot, shooting before and after, and reading the diff. `shutter manual` is the reference. Both ship in the binary, so `dart install shutter` is enough.

## What it does

A visual change is closed by an image, not by "it compiles" or "the tests pass". Shutter gives that image without launching the app and without writing a test:

* `shutter shot <preview-file>...` renders the widgets of the named preview files to PNG. A preview file imports any widget of the app and returns it from a function annotated with Flutter's `@Preview`; the widget itself needs no annotation.
* `shutter diff <run-a> <run-b>` classifies each shot of two runs as `changed`, `added`, `removed`, or `unchanged`, and points at its before and after images (`--images` adds an image marking the differing pixels, `--composite` one image holding all three panels).
* `shutter shot --widget '<expression>'` renders one widget expression, with `--import` naming the project files it needs, for a quick look without writing a preview file.
* `shutter semantics` takes the same files and options as `shot`, but `--keyboard-tint`, and draws each widget's semantics tree instead, as Flutter's `SemanticsDebugger` does, for a change a screenshot does not show.

Each command does one thing and prints paths, so it composes with `grep`, `git`, `gh`, and whatever opens images.
Shutter makes no judgement: it does not decide what to shoot, whether a change is good, or where to post.
It keeps no golden images and knows nothing about git; every comparison is between two runs you made.

## Install

```bash
dart install shutter
```

The target project needs Flutter 3.47+ (Dart 3.13+) and `flutter_test` in `dev_dependencies`. It gains no dependency on shutter.
Shutter finds the Flutter SDK through `FLUTTER_ROOT`, or through `flutter` on `PATH` (a version manager's shim included).

### Agent skill

The package ships an [agent skill](https://dart.dev/tools/pub/package-skills), `shutter-visual-check`, telling an AI agent to reach for shutter when a change affects how a widget looks. It points at `shutter agent`, so the playbook always matches the installed binary.

```bash
dart run skills@ add koji-1009/shutter    # from the repository; the project gains no dependency
```

A project that lists shutter in `dev_dependencies` gets it with `dart run skills@ get` instead.

## Quick start

`shot` takes any file under `lib/` with `@Preview` functions, so previews the project already has are named as they are.
For a widget without one, write a preview file; the convention is the preview dir (`lib/preview/`, or `lib/src/preview/` in a package):

```dart
// lib/preview/notification_tile_preview.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter/widget_previews.dart';

import '../widgets/notification_tile.dart';

@Preview(name: 'NotificationTile', size: Size(360, double.infinity))
Widget notificationTile() => const Material(
  child: NotificationTile(
    icon: Icons.local_shipping_outlined,
    title: 'Your order has shipped',
    body: 'It arrives tomorrow. Track the delivery or change where to leave it in the app.',
    timestamp: '5m',
    unread: true,
  ),
);
```

`Size(360, double.infinity)` shoots the tile 360 wide at the height it takes in a list, and the `Material` paints the surface it sits on.

Shoot before the edit:

```console
$ shutter shot lib/preview/notification_tile_preview.dart
# shutter ai-report v1
run: /path/to/app/.dart_tool/shutter/runs/20260919T143503Z
shell: {path: lib/preview/shell.dart, sha256: 3bd0d8689642b359420876d859d4cfe94a404b7bdeb75ba237da990c310e936b}
summary: {error: 0, ok: 1}
shots:
  - id: "03a31f8f5d859fec.0"
    status: ok
    name: NotificationTile
    file: lib/preview/notification_tile_preview.dart:6
    size: [360, 68]
    png: /path/to/app/.dart_tool/shutter/runs/20260919T143503Z/03a31f8f5d859fec.0.png
```

Edit the widget, shoot again (here into run `20260919T143514Z`), and compare the two runs by their ids:

```console
$ shutter diff 20260919T143503Z 20260919T143514Z --images
# shutter ai-report v1
diff: /path/to/app/.dart_tool/shutter/diffs/20260919T143525Z
before: /path/to/app/.dart_tool/shutter/runs/20260919T143503Z
after: /path/to/app/.dart_tool/shutter/runs/20260919T143514Z
summary: {changed: 1, added: 0, removed: 0, unchanged: 0}
entries:
  - id: "03a31f8f5d859fec.0"
    status: changed
    name: NotificationTile
    file: lib/preview/notification_tile_preview.dart:6
    size: [360, 106]
    before_size: [360, 68]
    diff_ratio: 0.4158
    before: /path/to/app/.dart_tool/shutter/runs/20260919T143503Z/03a31f8f5d859fec.0.png
    after: /path/to/app/.dart_tool/shutter/runs/20260919T143514Z/03a31f8f5d859fec.0.png
    diff: /path/to/app/.dart_tool/shutter/diffs/20260919T143525Z/03a31f8f5d859fec.0.png
```

The three images are the ones at the top of this page.
A run can also be named `latest`, or `latest~N` for the run N before it, so `shutter diff latest~1 latest` compares the last two shots.
`diff` pairs the shots of two runs by id: the id comes from the preview's file and function, so the same preview has the same id in every run, and renaming or moving the function reports it as `removed` plus `added`.
The preview file stays in the project: the same function shows up in the Flutter Widget Previewer, and the next change is shot against it.

Every shot is wrapped in a shell: the project's `shell.dart` in the preview dir, with the app's own app widget, theme, router, and providers (`shutter init` writes one), or a default shell.
That shell is committed so everyone shoots with the same ambient; a shell not meant for the commit can live under `.dart_tool/` and be named with `--shell`.
Shutter itself depends on no design library, so Material, Cupertino, and custom widget sets all work.

A widget can also be shot straight out of the file it lives in, without a preview file:

```bash
shutter shot --widget 'PrimaryButton(label: "OK")' --import lib/ui/button.dart --size 200x56
```

`--import` names a file under `lib/`, or a `package:` URI of a dependency, that the widget expression needs imported (repeatable; `package:flutter/widgets.dart` is always imported).
The same `--widget` and `--import` give the same shot id, so two such runs line up in `diff`.

A state that comes from a gesture or typing is shot by acting on the preview first, and what opens above it by capturing the whole screen:

```bash
shutter shot lib/preview/button_preview.dart --press text:Save
shutter shot lib/preview/filter_preview.dart --tap 'type:DropdownButton<String>' --capture screen --viewport 390x400
shutter shot lib/preview/login_preview.dart --enter 'label:Email=example@example.com' --tap 'text:Sign in' --settle 700
```

`--tap` and `--enter` (repeatable, in the order given), then `--press`, `--hover`, or `--focus`, name their widget by `key:`, `text:`, `label:` (a semantics label, such as a text field's label), or `type:`.
Each is followed by `--settle` milliseconds; shoot again with another `--settle` for another point of an animation.
`--capture screen` holds the whole viewport, with the menus, dialogs, and tooltips the app draws above the preview.
`--keyboard <height>` lays a screen out as with its on-screen keyboard up, which `--enter` does not raise; the keyboard itself is not drawn, and `--keyboard-tint 9E9E9E` paints its area gray.
`--platform ios` draws the app as iOS instead of Android, the platform `flutter test` runs as: the theme, the back button, page transitions, and adaptive widgets follow.
`--pixel-ratio 3` draws at the device pixel ratio of the device a screen is laid out for, instead of 2.
`--safe-area 59,34` lays a screen out with that device's safe area insets, top and bottom, which `flutter test` reports as none; the status bar and home indicator are not drawn.
`--brightness dark` and `--text-scale 1.3` report the device's settings to every preview that sets none of its own, and to a `--widget`.
`--locale ja-JP` reports the device's locale, which the app widget resolves its own from, instead of en-US.

## Subcommands

| Command        | Purpose                                                                                                                                                                                                                                                                                                                                           |
| -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `agent`        | The step-by-step playbook for AI agents.                                                                                                                                                                                                                                                                                                          |
| `manual`       | The reference: preview files, drawing model, engine, runs, ids, diff, output, exit codes.                                                                                                                                                                                                                                                         |
| `doctor`       | Check the Flutter SDK version, its font cache, and the project's shell (`--shell`).                                                                                                                                                                                                                                                               |
| `init`         | Write `<preview dir>/shell.dart`, or the `--shell` file.                                                                                                                                                                                                                                                                                          |
| `shot`         | Render the named preview files, or one `--widget`, into a new run (`--widget`/`--import`/`--size`, `--settle`, `--shell`, `--tap`/`--enter`/`--press`/`--hover`/`--focus`, `--capture`/`--viewport`, `--keyboard`/`--keyboard-tint`, `--network-image`, `--platform`, `--pixel-ratio`, `--safe-area`, `--brightness`/`--text-scale`, `--locale`). |
| `semantics`    | Draw the semantics tree of the same subjects into a new run, with the options of `shot` except `--keyboard-tint`.                                                                                                                                                                                                                                 |
| `diff <a> <b>` | Compare two runs (`--images`, `--composite`).                                                                                                                                                                                                                                                                                                     |
| `prune`        | Delete every run but the newest `--keep <n>`.                                                                                                                                                                                                                                                                                                     |

## Exit codes

| Command     | 0               | 1              | 2                |
| ----------- | --------------- | -------------- | ---------------- |
| `shot`      | every shot ok   | —              | any shot `error` |
| `semantics` | every shot ok   | —              | any shot `error` |
| `diff`      | no difference   | differences    | —                |
| `doctor`    | no failed check | a failed check | —                |

`diff` exiting 1 means "changed", not "failed". Other failures follow sysexits: 64 usage, 66 missing run or file, 69 no Flutter SDK, 70 internal error, 78 project not usable.

## From Dart

Another Dart tool can shoot and compare without starting a process: `package:shutter/shutter.dart` exposes `shot`, `diff`, `doctor`, and `prune`, with typed arguments and results.

```dart
import 'package:shutter/shutter.dart';

final run = await shot(
  '/path/to/app',
  const PreviewFiles(['lib/preview/notification_tile_preview.dart']),
  platform: ShotPlatform.ios,
  onProgress: (event) => print(event.message),
);
for (final result in run.shots) {
  print('${result.id} ${result.status.name} ${result.png ?? result.error}');
}

final changes = await diff(
  '/path/to/app',
  'latest~1',
  run.dir,
  composite: const DiffComposite(title: 'Notification tile'),
);
for (final entry in changes.entries) {
  print('${entry.status.name} ${entry.shot.id} ${entry.compositePng}');
}
```

The project directory is an argument, and relative paths are relative to it, not to the current directory.
A shot that fails to render comes back with `status: error`, and a change between runs is an entry of the diff; a run that cannot be shot, or runs that cannot be compared, throw a `ShutterException` carrying the exit code the CLI would use.
`onProgress` is told of the scan, each `flutter test` run, each shot as it finishes, and each google_fonts download.
`diff` names a run as `shutter diff` does, and returns what each run was shot with, so a difference in shell, actions, or platform is visible.
`doctor` returns the checks of `shutter doctor`, each `ok`, `warn`, or `fail` with what to do about it: an old Flutter or a missing font cache is found there, not by `shot`.

## Limits

* One capture per preview: state comes from the widget's construction expression and from taps, entered text, a press, a hover, or focus before the capture; scrolling and dragging are not shot, nor is the on-screen keyboard (`--keyboard` leaves room for it).
* HTTP is blocked while rendering, so network images fail to load unless `shot --network-image <url>=<file>` serves a file fetched beforehand.
* Text renders with the project's fonts plus Roboto; characters those lack, such as CJK, emoji, or any script the host has a font for, fall back to the host's system fonts, and Cupertino text uses SF Pro on macOS (Roboto elsewhere), as a device would. Compare runs made on the same machine.

## Experimental

Behaviour whose specification is not settled; a later version may change what it does:

* The default shell for shots without a project shell: the SDK's `MaterialApp` with a `Material` surface, `material_ui`'s or `cupertino_ui`'s app widget when the project depends on that package, or a plain `WidgetsApp` when no design library is available. It changes when the SDK's Material and Cupertino, announced for deprecation, go.
* A preview's `theme`: applied through `PreviewThemeData`, an interface Flutter documents as not stable.
* `shot --keyboard <height>`: the layout of a screen while its on-screen keyboard is up, without the keyboard drawn; `--keyboard-tint` paints its area.
* [google_fonts](https://pub.dev/packages/google_fonts): fonts are downloaded once into `.dart_tool/shutter/fonts/google_fonts/` and served to the shot; a font that cannot be downloaded makes the shot an error instead of rendering in another font. Failures are recognised from the package's own messages, which change between its versions.

Details live in [`doc/manual.md`](doc/manual.md) (`shutter manual`).
