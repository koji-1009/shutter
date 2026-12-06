---
name: shutter-visual-check
description: Before and after images of a Flutter UI change, for its pull request, made with the shutter CLI. Use when the user asks for the shutter diff or for images of a change, and when a change affects how a Flutter widget or screen looks (layout, text, colour, theme, a new screen or state) or what TalkBack or VoiceOver read.
---

# shutter — agent playbook

Shutter turns your code change into images for its pull request: it renders the previews you name to PNG before and after your edit, and compares the two runs.
The user reviews those images beside the code diff, so they are part of what you deliver.
You choose what to shoot, check every image against the request, and attach the images to the pull request.

1. First time: `dart install shutter && shutter doctor`. Without a preview dir (`lib/preview/`, or `lib/src/preview/` in a package) or `shell.dart`, run `shutter init` ([`shell`](references/shell.md)).
2. Choose the subjects: the preview files that already show the widget the change touches (any file under `lib/` with `@Preview` functions), and the screens that contain it when the change can move their layout. Write a preview file for a widget without one (below).
3. Shots are drawn as Android, light, at text scale 1, in en-US; for iOS, dark, another text scale or language, or patterns the user named: [`patterns`](references/patterns.md).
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
* Give a preview a theme other than the shell's through `theme:`, not as a `Theme` widget ([`shell`](references/shell.md)).
* `shutter shot` shoots only the files it is given.

Each topic is a file of this skill:

* [`patterns`](references/patterns.md): several widths, light and dark, text scale, a locale, iOS, a device's pixel ratio or safe area.
* [`states`](references/states.md): a pressed, hovered, focused, opened, or typed-into state; menus, dialogs, the on-screen keyboard.
* [`refactor`](references/refactor.md): a refactor or an upgrade that should change nothing on screen; shooting every preview and reporting the few that changed.
* [`widget`](references/widget.md): one widget on the command line, without a preview file.
* [`shell`](references/shell.md): the app's theme, router, and providers around every shot; a shell for one task.
* [`network`](references/network.md): `Image.network`, served from a file fetched beforehand.
* [`semantics`](references/semantics.md): what TalkBack and VoiceOver read.

`shutter manual` lists the sections of the reference; `shutter help <command>` gives every option of a command.
