/// What [shot] shoots.
/// @docImport 'shot.dart';
library;

import 'package:collection/collection.dart';

import '../run/logical_size.dart';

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
