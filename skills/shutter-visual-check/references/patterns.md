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
