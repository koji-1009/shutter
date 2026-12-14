/// Integral doubles as ints (`200` rather than `200.0`).
num jsonNumber(double value) =>
    value == value.roundToDouble() ? value.toInt() : value;

/// `200` for integral values, `0.5` otherwise; `Infinity` and `NaN` as
/// they are.
String formatNumber(double value) =>
    value.isFinite ? jsonNumber(value).toString() : '$value';
