/// @docImport '../api/diff.dart';
/// @docImport '../api/shot.dart';
library;

import 'package:collection/collection.dart';

import '../dart_literal.dart';
import '../numbers.dart';
import 'interaction.dart';
import 'logical_size.dart';

/// The platform a run draws the app as (`--platform`). `flutter test`
/// draws as Android unless told otherwise.
enum ShotPlatform(
  /// Name of the Flutter `TargetPlatform` value.
  final String targetPlatform,
) {
  android('android'),
  ios('iOS'),
}

/// The platform brightness a run reports to the app (`--brightness`);
/// a preview's own `brightness` wins. `flutter test` reports light.
enum ShotBrightness { light, dark }

/// A file a run reads: the shell, or the file served for a network image.
final class const ShotFile(
  /// Relative to the project directory given to [shot], or absolute. A
  /// run records it project-relative in POSIX form, or absolute outside
  /// the project.
  final String path, {

  /// The SHA-256 of its bytes, as a run records it; none in what [shot]
  /// is given.
  final String? sha256,
}) {
  @override
  bool operator ==(Object other) =>
      other is ShotFile && other.path == path && other.sha256 == sha256;

  @override
  int get hashCode => Object.hash(path, sha256);

  @override
  String toString() =>
      'ShotFile(${['path: $path', if (sha256 != null) 'sha256: $sha256'].join(', ')})';
}

/// What a shot's PNG holds, as `--capture`.
sealed class ShotCapture {
  const ShotCapture();

  /// What `--capture`, the manifest, and the reports call it.
  String get name;
}

/// What the manifest and the reports call the image a run draws: its
/// semantics tree with [semantics], else its paint.
String imageName({required bool semantics}) =>
    semantics ? 'semantics' : 'paint';

/// The preview alone.
final class PreviewCapture extends ShotCapture {
  const PreviewCapture();

  @override
  String get name => 'preview';

  @override
  bool operator ==(Object other) => other is PreviewCapture;

  @override
  int get hashCode => (PreviewCapture).hashCode;

  @override
  String toString() => 'PreviewCapture()';
}

/// The whole screen: the viewport, with the menus and dialogs the app
/// draws above the preview.
final class const ScreenCapture({
  /// The viewport, the preview at its top left; none keeps the one the
  /// preview's size gives.
  final LogicalSize? viewport,
}) extends ShotCapture {
  @override
  String get name => 'screen';

  @override
  bool operator ==(Object other) =>
      other is ScreenCapture && other.viewport == viewport;

  @override
  int get hashCode => Object.hash(ScreenCapture, viewport);

  @override
  String toString() =>
      'ScreenCapture(${viewport == null ? '' : 'viewport: $viewport'})';
}

/// An on-screen keyboard to lay the preview out with, as `--keyboard`
/// (experimental). The keyboard itself is not drawn.
final class const Keyboard(
  /// Its height in logical pixels.
  final double height, {

  /// ARGB color to paint its area in, e.g. `0xFF9E9E9E`, as
  /// `--keyboard-tint`; none leaves the area as the app paints it. Not
  /// with [ShotSetup.semantics].
  final int? tint,
}) {
  @override
  bool operator ==(Object other) =>
      other is Keyboard && other.height == height && other.tint == tint;

  @override
  int get hashCode => Object.hash(height, tint);

  @override
  String toString() =>
      'Keyboard(${['height: ${formatNumber(height)}', if (tint case final tint?) 'tint: ${colorLiteral(tint)}'].join(', ')})';
}

/// The safe area of the device the app is laid out for, as `--safe-area`:
/// the insets of its status bar or notch and of its home indicator, in
/// logical pixels. They are reported to the app as the view padding and
/// not drawn.
final class const SafeAreaInsets({
  /// The inset at the top, such as the status bar's.
  final double top = 0,

  /// The inset at the bottom, such as the home indicator's.
  final double bottom = 0,
}) {
  @override
  bool operator ==(Object other) =>
      other is SafeAreaInsets && other.top == top && other.bottom == bottom;

  @override
  int get hashCode => Object.hash(top, bottom);

  @override
  String toString() =>
      'SafeAreaInsets(top: ${formatNumber(top)}, bottom: ${formatNumber(bottom)})';
}

/// What [shot] shoots its subject with, as the options of `shutter shot`,
/// and what the run's manifest records of it. Two runs shot with
/// different setups differ in every image without any widget changing.
///
/// A run records its files with their [ShotFile.sha256], the shell it
/// used though none was given, and its locale as a language tag; [diff]
/// returns each run's setup so.
final class const ShotSetup({
  /// The shell file to use instead of `<preview dir>/shell.dart`. None
  /// uses that file when present, else shutter's default shell, which a
  /// run records as none.
  final ShotFile? shell,

  /// Performed on every preview before the capture, in order; at most
  /// one press, hover, or focus, which comes last.
  final List<ShotAction> actions = const [],
  final ShotCapture capture = const PreviewCapture(),
  final Keyboard? keyboard,

  /// The file served to `Image.network` for each `http` or `https` URL.
  final Map<String, ShotFile> networkImages = const {},

  /// Whether the images are of the semantics tree, as `shutter
  /// semantics`, rather than of what the app paints.
  final bool semantics = false,

  /// The platform the app is drawn as.
  final ShotPlatform platform = ShotPlatform.android,

  /// The device pixel ratio the app is drawn at, > 0: pixels of the PNG
  /// per logical pixel.
  final double pixelRatio = 2,

  /// The safe area the app is laid out with; none lays it out without
  /// one.
  final SafeAreaInsets? safeArea,

  /// The platform brightness and text scale (> 0) reported to every
  /// preview that sets none of its own.
  final ShotBrightness brightness = ShotBrightness.light,
  final double textScale = 1,

  /// The locale reported as the device's: a language, an optional
  /// script, and an optional region, e.g. `ja-JP` or `zh-Hant-TW`; none
  /// keeps `flutter test`'s en-US.
  final String? locale,
}) {
  @override
  bool operator ==(Object other) =>
      other is ShotSetup &&
      other.shell == shell &&
      const ListEquality<ShotAction>().equals(other.actions, actions) &&
      other.capture == capture &&
      other.keyboard == keyboard &&
      const MapEquality<String, ShotFile>().equals(
        other.networkImages,
        networkImages,
      ) &&
      other.semantics == semantics &&
      other.platform == platform &&
      other.pixelRatio == pixelRatio &&
      other.safeArea == safeArea &&
      other.brightness == brightness &&
      other.textScale == textScale &&
      other.locale == locale;

  @override
  int get hashCode => Object.hash(
    shell,
    const ListEquality<ShotAction>().hash(actions),
    capture,
    keyboard,
    const MapEquality<String, ShotFile>().hash(networkImages),
    semantics,
    platform,
    pixelRatio,
    safeArea,
    brightness,
    textScale,
    locale,
  );

  @override
  String toString() =>
      'ShotSetup(${[if (shell != null) 'shell: $shell', 'actions: $actions', 'capture: $capture', if (keyboard != null) 'keyboard: $keyboard', 'networkImages: $networkImages', 'semantics: $semantics', 'platform: ${platform.name}', 'pixelRatio: ${formatNumber(pixelRatio)}', if (safeArea != null) 'safeArea: $safeArea', 'brightness: ${brightness.name}', 'textScale: ${formatNumber(textScale)}', if (locale != null) 'locale: $locale'].join(', ')})';
}
