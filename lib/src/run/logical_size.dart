/// @docImport '../api/shot_types.dart';
library;

import '../numbers.dart';

/// The size of a [WidgetExpression]: a [LogicalSize], or
/// [WidgetSize.unbounded].
sealed class WidgetSize {
  const WidgetSize();

  /// Neither dimension bounded: the widget is shot at its own size, as
  /// `--size unbounded`.
  static const WidgetSize unbounded = UnboundedSize._();
}

/// A size in logical pixels. As the size of a [WidgetExpression], the
/// height may be `double.infinity`, as in a preview's
/// `Size(360, double.infinity)`: the widget is then shot at that width
/// and its own height, as `--size <width>x`.
final class const LogicalSize(final double width, final double height)
    extends WidgetSize {
  @override
  bool operator ==(Object other) =>
      other is LogicalSize && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  /// `390x844`, or `390x` for an unbounded height, as on the command
  /// line.
  @override
  String toString() => height == double.infinity
      ? '${formatNumber(width)}x'
      : '${formatNumber(width)}x${formatNumber(height)}';
}

/// [WidgetSize.unbounded].
final class UnboundedSize extends WidgetSize {
  const UnboundedSize._();

  @override
  String toString() => 'unbounded';
}
