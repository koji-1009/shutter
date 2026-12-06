# shutter

[![pub package](https://img.shields.io/pub/v/shutter.svg)](https://pub.dev/packages/shutter)
[![GitHub license](https://img.shields.io/github/license/koji-1009/shutter)](https://github.com/koji-1009/shutter/blob/main/LICENSE)
[![CI](https://github.com/koji-1009/shutter/actions/workflows/analyze.yml/badge.svg)](https://github.com/koji-1009/shutter/actions/workflows/analyze.yml)
[![codecov](https://codecov.io/gh/koji-1009/shutter/branch/main/graph/badge.svg)](https://codecov.io/gh/koji-1009/shutter)

Shutter turns the code diff of a Flutter pull request into images: each widget the change touches, rendered before and after the edit, with the pixels that differ marked.
The images go into the pull request beside the code, and the change is reviewed in both.
They are rendered in `flutter test` from the project's `@Preview` functions, for anything from a single button to a whole screen.

| before                                                              | after                                                             | `diff --images`                                                   |
| ------------------------------------------------------------------- | ----------------------------------------------------------------- | ----------------------------------------------------------------- |
| ![NotificationTile before](doc/images/notification_tile_before.png) | ![NotificationTile after](doc/images/notification_tile_after.png) | ![Differing pixels in red](doc/images/notification_tile_diff.png) |

The article [Before-and-After Images for Flutter UI Changes, Without Launching the App](https://blog.koji-1009.com/posts/before-and-after-images-for-flutter-ui-changes-without-launching-the-app/) walks through why shutter exists and a first before-and-after.

## What the agent does

The agent learns shutter from its playbook: `shutter agent` prints it from the installed binary, and the package's skill holds the same text, split into the same topics.
Following it, the agent:

1. picks the previews that show what the ticket changes, and writes a preview file for a widget that has none;
2. shoots them before the edit and after it, in each pattern you named;
3. compares the two runs and checks every changed image against the ticket;
4. attaches the images that show the change to the pull request.

A widget that overflows, throws in `build`, or fails to load an image comes back as an `error` shot naming the `lib/` line behind it, with the overflow stripes still in the PNG.
The preview files stay in the project: the next ticket is shot against the same subjects, and the Flutter Widget Previewer shows them too.

## Install

```bash
dart install shutter
```

The project needs Flutter 3.47+ (Dart 3.13+) and `flutter_test` in `dev_dependencies`, and gains no dependency on shutter.
Shutter finds the Flutter SDK through `FLUTTER_ROOT`, or through `flutter` on `PATH` (a version manager's shim included).

The package's [agent skill](https://dart.dev/tools/pub/package-skills), `shutter-visual-check`, tells the agent when to reach for shutter:

```bash
dart run skills@ add koji-1009/shutter    # from the repository; the project gains no dependency
```

A project that lists shutter in `dev_dependencies` gets it with `dart run skills@ get` instead.
In a project without the skill, the request can say so itself: "Use shutter; run `shutter agent` first."

## Run it yourself

```bash
shutter shot lib/preview/notification_tile_preview.dart   # before the edit
shutter shot lib/preview/notification_tile_preview.dart   # after it
shutter diff latest~1 latest --composite
```

`shot` takes any file under `lib/` with `@Preview` functions, and both commands print YAML that names every image by its path.
`shutter manual` lists the sections of the reference, the same text as [doc/manual.md](doc/manual.md): preview files, the shell, every option, the report, and exit codes.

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

The default shell, a preview's `theme`, `--keyboard`, and google_fonts are experimental: see [Experimental](doc/manual.md#experimental) in the manual.
