// Mirror of `doc/agent.md`, printed by `shutter agent`. Kept byte-identical by
// test/cli/text_parity_test.dart; edit the markdown, then copy it here.
const String agentText = r'''
# shutter — agent playbook

Shutter turns your code change into images for its pull request: it renders the previews you name to PNG before and after your edit, and compares the two runs.
The user reviews those images beside the code diff, so they are part of what you deliver.
You choose what to shoot, check every image against the request, and attach the images to the pull request.

1. First time: `dart install shutter && shutter doctor`. Without a preview dir (`lib/preview/`, or `lib/src/preview/` in a package) or `shell.dart`, run `shutter init` (`shutter agent shell`).
2. Choose the subjects: the preview files that already show the widget the change touches (any file under `lib/` with `@Preview` functions), and the screens that contain it when the change can move their layout. Write a preview file for a widget without one (below).
3. Shots are drawn as Android, light, at text scale 1, in en-US; for iOS, dark, another text scale or language, or patterns the user named: `shutter agent patterns`.
4. `shutter shot <preview-file>...` on the code before the change: the before run. Exit 2 means an `error` shot; `at` names the `lib/` line behind it.
5. `shutter shot <preview-file>...` on the code after the change, with the same options: the after run.
6. `shutter diff latest~1 latest --composite` when the two shots are the last two runs; otherwise `shutter diff <before-run> <after-run> --composite`, with the `run:` directories the two shots printed. Exit 1 means differences, not a failure.
7. Open the images of every entry that is not `unchanged` and check them against the request. `unchanged` on something you edited means the edit did not reach the shot. A setup line in the diff (`shell:`, `platform:`, ...) means the two runs differ in it, and every image may differ for that reason alone.
8. The images are files under `.dart_tool/shutter/`: attach the ones that show the change.

Runs accumulate under `.dart_tool/shutter/runs/`; `shutter prune --keep <n>` deletes every run but the newest n.

A preview file imports the widget and returns it from a function annotated with Flutter's `@Preview`; the widget itself needs no annotation:

```dart
// lib/preview/settings_page_preview.dart
import 'package:flutter/widget_previews.dart';
import 'package:flutter/widgets.dart';

import '../settings_page.dart';
import 'fakes.dart';

@Preview(name: 'SettingsPage / signed in', size: Size(390, 844))
Widget settingsSignedIn() => SettingsPage(user: fakeUser);

@Preview(name: 'SettingsPage / signed out', size: Size(390, 844))
Widget settingsSignedOut() => const SettingsPage(user: null);
```

* One function per state (empty, loading, error), with the state passed in through the constructor.
* Always set `size`: `Size(390, 844)` for a screen; for a widget, its width and `double.infinity` (`Size(360, double.infinity)`), so the image takes the widget's own height before and after.
* Only what the preview paints is in the PNG: wrap a widget without a background of its own in `Material` or `ColoredBox` in the preview.
* Give a preview a theme other than the shell's through `theme:`, not as a `Theme` widget (`shutter agent shell`).
* `shutter shot` shoots only the files it is given.

`shutter agent <topic>...` prints the topics named, and `shutter agent all` the whole playbook:

* `patterns`: several widths, light and dark, text scale, a locale, iOS, a device's pixel ratio or safe area.
* `states`: a pressed, hovered, focused, opened, or typed-into state; menus, dialogs, the on-screen keyboard.
* `refactor`: a refactor or an upgrade that should change nothing on screen; shooting every preview and reporting the few that changed.
* `widget`: one widget on the command line, without a preview file.
* `shell`: the app's theme, router, and providers around every shot; a shell for one task.
* `network`: `Image.network`, served from a file fetched beforehand.
* `semantics`: what TalkBack and VoiceOver read.

`shutter manual` lists the sections of the reference; `shutter help <command>` gives every option of a command.

## Patterns

A pattern the user names, such as phone and tablet widths or light and dark, is shot in the before and the after run alike, and each one adds its images to the pull request.

What a `Preview` sets (`size`, `brightness`, `textScaleFactor`, `localizations`) is shot in one run: a `MultiPreview` subclass lists one `Preview` per pattern, and one annotation on a preview function shoots them all, each with its own name and id.

```dart
final class ScreenPreview extends MultiPreview {
  const ScreenPreview({required this.name});

  final String name;

  @override
  List<Preview> get previews => [
    Preview(name: '$name / phone', size: const Size(390, 844)),
    Preview(name: '$name / tablet', size: const Size(820, 1180)),
    Preview(name: '$name / dark', size: const Size(390, 844), brightness: Brightness.dark),
  ];
}

@ScreenPreview(name: 'Settings')
Widget settings() => const SettingsPage(user: null);
```

What only an option sets is shot as one run per pattern, before and after: each pattern then has its own pair of runs, which `diff` compares by the `run:` directories they printed, not by `latest~N`.
`diff --title '<pattern>'` writes the pattern above every `composite` of that diff.

* Shots are drawn as Android, the platform `flutter test` runs as. For an app that ships on iOS, or a change to iOS-only code, pass `--platform ios`: the theme, the back button, page transitions, adaptive widgets, and the app's own `defaultTargetPlatform` checks then draw as on an iPhone.
* Shots are drawn at a device pixel ratio of 2. For the device a screen is laid out for, pass its ratio, `--pixel-ratio 3` for an iPhone: an `AssetImage` then picks that ratio's variant. The PNG is the shot's `size` times the ratio.
* Shots are laid out without a safe area, as no phone is. For a screen, pass the device's insets, top and bottom in logical pixels, `--safe-area 59,34` for example (the device's `MediaQuery.viewPaddingOf(context)`): the `AppBar` then grows under the status bar and a `SafeArea` keeps out of the insets as on the device. The status bar and the home indicator are not drawn.
* `--brightness dark` and `--text-scale 1.3` reach every preview that sets no `brightness` or `textScaleFactor` of its own, and they are the only way to shoot a `--widget` dark or with larger text. A dark shot needs a shell that sets the app's `darkTheme`. The scale multiplies every font size, as iOS does; Android 14 and later scale their own way.
* Shots report en-US as the device's locale. For an app used in another language, pass `--locale ja-JP` (a language, then an optional script and region): the shell's app widget then resolves its locale from it, as on a device set to that language, if the shell sets the app's `supportedLocales` and `localizationsDelegates`.
* `diff` prints `platform:`, `pixel_ratio:`, `safe_area:`, `brightness:`, `text_scale:`, or `locale:` when its two runs differ in it: the pair was mixed up across patterns.

## States

A preview shows the state its construction gives.
For a state a gesture or typing gives, act on the preview in the shot:

```bash
shutter shot lib/preview/button_preview.dart --press text:Save
shutter shot lib/preview/filter_preview.dart --tap 'type:DropdownButton<String>' --capture screen --viewport 390x400
shutter shot lib/preview/login_preview.dart --enter 'label:Email=example@example.com' --tap 'text:Sign in' --settle 700
```

* `--tap` and `--enter <target>=<text>` (both repeatable, run in the order given), then at most one of `--press`, `--hover`, `--focus`. A target is `key:<ValueKey<String>>`, `text:<Text data>`, `label:<semantics label>` (a text field's label or hint, a button's text), or `type:<Widget>`.
* The actions apply to every preview of the named files; a preview where the target matches no widget, or several, is an `error` shot. Name the files whose previews have the target, and give the same actions to the before and after shots.
* Menus, dialogs, bottom sheets, and tooltips open above the preview and are in the image only with `--capture screen`; `--viewport` gives a small preview the room they open into.
* `--settle` (default 300 ms) is how long after the last action the image is taken. A tapped button's ink is still fading at 300 ms and gone by 700 ms: pass `--settle 700` for the state after a tap without it.
* A page a tap navigates to is shot through its own preview, not through the tap.
* An animation is shot point by point: shoot again with another `--settle`. The clock is simulated, so the same `--settle` gives the same image, and `diff` pairs a shot across the runs.
* `--keyboard <height>` (experimental) lays the screen out as with an on-screen keyboard that many logical pixels high: a `Scaffold`, or any widget reading `MediaQuery.viewInsets`, makes room for it as on a device. Use it for a screen with a finite height, with the keyboard height of the device the screen is laid out for (`MediaQuery.viewInsetsOf(context).bottom` there, with the keyboard up).
* `--enter` raises no keyboard: for the state while typing, give both, `--enter 'label:Email=example@example.com' --keyboard 336`.
* The keyboard is not drawn: the band it covers shows the app's own background, and the image keeps the screen's full height. `--keyboard-tint 9E9E9E` paints the band gray, so the image shows where the keyboard is.
* Ink lands on the nearest `Material`, as a background does: an `InkWell` or `ListTile` wrapped in `Material` in the preview shows its press, hover, or focus; buttons carry their own.

## Refactor

For a refactor, a dependency upgrade, or any change that should leave the screen as it is, shoot every preview the change can reach, before and after, and show what moved.

* Name every file under `lib/` with previews, those annotated with a `MultiPreview` subclass included.
* Shoot them all in one run before the change and in one after it, with the same options, and diff the two.
* Report the count from `summary:`, and attach the images of what changed.

## Widget

For a quick look that does not need to be kept, pass the widget on the command line, naming any project files it comes from with `--import`.
It answers "how does this render here" before a call site exists: a widget of a package the project depends on but you have never used, a screen through the project's shell, an API you are about to reach for.

```bash
shutter shot --widget 'PrimaryButton(label: "OK")' --import lib/ui/button.dart --size 200x56
```

* `--widget` is any Dart expression of type `Widget`; `--import` is a file under `lib/` (or a `package:` URI) it needs imported, repeatable. `package:flutter/widgets.dart` is always imported, so Material widgets need the Material library the project uses as an `--import` (`package:material_ui/material_ui.dart` or `package:flutter/material.dart`).
* Only that widget is shot, wrapped in the shell; nothing is written to the project outside `.dart_tool/shutter/`.
* The generated test is compiled inside the project, so `--import` reaches only what the project's `pubspec.yaml` already resolves.
* Without `--size` the widget is shot at its own height and its own width up to 800; `--size` fixes both dimensions and stretches the widget to them. `--size 360x`, a width alone, shoots it at the width of the list it sits in and its own height, so wrapped text grows the image as in the app. `--size unbounded` shoots it at its own size with neither dimension bounded, so the image is exactly as large as the widget, however wide; text then wraps only at its own line breaks.
* The same `--widget` and `--import` give the same shot id in every run, so before and after line up in `diff`.

## Shell

`shell.dart` in the preview dir wraps every shot without its own `wrapper`: set the app's themes, router, and providers there once.
It replaces shutter's default shell (experimental: the app widget of `material_ui` or `cupertino_ui` when the project depends on one, else the SDK's `MaterialApp`; see `shutter manual experimental`), so it decides what surrounds every shot: keep a `Material` around the child for Material widgets, use `CupertinoApp` for a Cupertino app, or `WidgetsApp` for an app with its own design system.
`shutter init` writes one against the design package the project depends on, with the app's `theme` (and, for a Material app, `darkTheme`) left for you to fill in.
A preview with `wrapper:` is not wrapped in `shell()`; call `shell()` inside the wrapper when it needs the app's ambient.
Give a preview a theme other than the shell's through `theme:`, not as a `Theme` in `wrapper:` or the preview function.
Text a widget paints itself, such as a `Slider`'s value indicator, falls back to the host's fonts only under the shell's theme or `theme:`; under any other `Theme`, a Japanese label renders as boxes.
A shell for the task at hand alone goes under `.dart_tool/` (`shutter init --shell .dart_tool/shutter/shell.dart`, importing the app with `package:` URIs); pass the same `--shell` to every `shot` of the task.
`shot` prints the shell it used as `shell:` (`default` when there was none); check it before and after.
If `diff` prints `shell:`, the two runs were shot with different shells, and every image may differ for that reason alone.

## Network

HTTP is blocked while shooting, so an `Image.network` is an `error` shot.
Fetch the image first and serve it with `--network-image <url>=<file>` (repeatable), the same in the before and after shots:

```bash
shutter shot lib/preview/profile_preview.dart --network-image https://example.com/avatar.png=.dart_tool/shutter/images/avatar.png
```

Only `NetworkImage` is served, not `package:http`.

## Semantics

When a change touches what TalkBack or VoiceOver read (a `Semantics`, `ExcludeSemantics`, or `MergeSemantics` widget, a label, tooltip, or `semanticLabel`, a widget swapped for another kind), shoot it before and after with `shutter semantics` too, naming the same preview files with the same options as `shot` but `--keyboard-tint`:

```bash
shutter semantics lib/preview/login_preview.dart   # before
# edit
shutter semantics lib/preview/login_preview.dart   # after
shutter diff latest~1 latest --composite
```

* The image is the semantics tree, drawn as Flutter's `SemanticsDebugger` draws it: a box per node with its label and what it is or does (`button`, `textfield`, `checked`, ...). A screenshot does not show it, so a change can be `unchanged` in `shot` and `changed` here.
* Diff a `semantics` run against a `semantics` run: `diff` prints `image:` when the two runs differ in it. `latest~N` counts the `shot` runs too, so when you shoot both, diff with the `run:` directories the two `semantics` runs printed.
* A node's value, its hint, and flags such as a header are not drawn: a change to only those is `unchanged`.
''';
