/// The types [shot] takes and returns, besides its [ShotSetup].
/// @docImport '../run/setup.dart';
/// @docImport 'shot.dart';
library;

import 'package:collection/collection.dart';

import '../run/logical_size.dart';
import '../run/manifest.dart';

/// What a run shoots: the previews of [PreviewFiles], or one
/// [WidgetExpression].
sealed class ShotSubject {
  const ShotSubject();
}

/// The `@Preview` functions of these files, as `shutter shot <file>...`.
final class const PreviewFiles(
  /// Files under the project's `lib/`, relative to the project directory
  /// given to [shot], or absolute. Each must hold a preview.
  final List<String> files,
) extends ShotSubject {
  @override
  bool operator ==(Object other) =>
      other is PreviewFiles &&
      const ListEquality<String>().equals(other.files, files);

  @override
  int get hashCode => const ListEquality<String>().hash(files);

  @override
  String toString() => 'PreviewFiles(files: $files)';
}

/// One widget expression, without a preview file, as `shutter shot
/// --widget`.
final class const WidgetExpression(
  /// Dart expression of type `Widget`, e.g. `PrimaryButton(label: "OK")`.
  final String expression, {

  /// Files under `lib/` (relative to the project directory, or absolute)
  /// and `package:` URIs the expression needs imported;
  /// `package:flutter/widgets.dart` is always imported.
  final List<String> imports = const [],

  /// The size to lay it out at; none stops its width at the viewport's
  /// and leaves its height its own.
  final WidgetSize? size,
}) extends ShotSubject {
  @override
  bool operator ==(Object other) =>
      other is WidgetExpression &&
      other.expression == expression &&
      const ListEquality<String>().equals(other.imports, imports) &&
      other.size == size;

  @override
  int get hashCode =>
      Object.hash(expression, const ListEquality<String>().hash(imports), size);

  @override
  String toString() =>
      'WidgetExpression(${['expression: $expression', 'imports: $imports', if (size != null) 'size: $size'].join(', ')})';
}

/// The outcome of [shot]: the run directory and each shot in it.
final class const ShotRun({
  /// Run id, e.g. `20260919T143503Z`; `shutter diff` names the run by it.
  required final String id,

  /// Absolute path of the run directory, holding `manifest.json` and the
  /// PNGs.
  required final String dir,

  /// The shots, in source order: file, line, then id.
  required final List<ShotResult> shots,
}) {
  /// Whether any shot is an [ShotStatus.error]; `shutter shot` exits 2
  /// then.
  bool get hasErrors => shots.any((s) => s.status == ShotStatus.error);

  @override
  bool operator ==(Object other) =>
      other is ShotRun &&
      other.id == id &&
      other.dir == dir &&
      const ListEquality<ShotResult>().equals(other.shots, shots);

  @override
  int get hashCode =>
      Object.hash(id, dir, const ListEquality<ShotResult>().hash(shots));

  @override
  String toString() => 'ShotRun(id: $id, dir: $dir, shots: $shots)';
}

/// One shot of a [ShotRun].
final class const ShotResult({
  /// `<static>.<runtime>`: the same preview has the same id in every run.
  required final String id,
  required final ShotStatus status,

  /// `Preview.name`, else the declaration (`fn`, `Class.method`), else
  /// the widget expression.
  required final String name,

  /// Project-relative path and 1-based line of the preview's annotation;
  /// none for a widget expression.
  final String? file,
  final int? line,

  /// Logical size of the captured image.
  final LogicalSize? size,

  /// `light` / `dark` when the preview sets `brightness`.
  final String? brightness,
  final double? textScaleFactor,

  /// Absolute path of the PNG. An `error` shot has one when rendering got
  /// far enough to paint.
  final String? png,

  /// First line of the first error of an `error` shot.
  final String? error,

  /// `path:line:column` inside the project where the error points.
  final String? at,
}) {
  @override
  bool operator ==(Object other) =>
      other is ShotResult &&
      other.id == id &&
      other.status == status &&
      other.name == name &&
      other.file == file &&
      other.line == line &&
      other.size == size &&
      other.brightness == brightness &&
      other.textScaleFactor == textScaleFactor &&
      other.png == png &&
      other.error == error &&
      other.at == at;

  @override
  int get hashCode => Object.hash(
    id,
    status,
    name,
    file,
    line,
    size,
    brightness,
    textScaleFactor,
    png,
    error,
    at,
  );

  @override
  String toString() =>
      'ShotResult(${['id: $id', 'status: ${status.name}', 'name: $name', if (file != null) 'file: $file', if (line != null) 'line: $line', if (size != null) 'size: $size', if (brightness != null) 'brightness: $brightness', if (textScaleFactor != null) 'textScaleFactor: $textScaleFactor', if (png != null) 'png: $png', if (error != null) 'error: $error', if (at != null) 'at: $at'].join(', ')})';
}
