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
