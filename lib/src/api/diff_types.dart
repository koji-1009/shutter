/// The sheets [diff] is asked for.
/// @docImport 'diff.dart';
library;

import '../diff/composite.dart';

/// The sheets [diff] writes, as `shutter diff --composite`: one image per
/// entry that has something to show, holding its before, diff, and after
/// panels.
final class const DiffComposite({
  /// How the three panels are laid out.
  final CompositeDirection direction = defaultDirection,

  /// Text drawn above the panels of every sheet. Flutter renders it, so
  /// any script the host has a font for works, and it needs a Flutter
  /// SDK.
  final String? title,
}) {
  @override
  bool operator ==(Object other) =>
      other is DiffComposite &&
      other.direction == direction &&
      other.title == title;

  @override
  int get hashCode => Object.hash(direction, title);

  @override
  String toString() =>
      'DiffComposite(${['direction: ${direction.name}', if (title != null) 'title: $title'].join(', ')})';
}
