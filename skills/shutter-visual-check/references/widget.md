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
