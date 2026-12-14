/// [value] as a single-quoted Dart string literal.
String dartString(String value) {
  final escaped = value
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      .replaceAll(r'$', r'\$')
      .replaceAll('\n', r'\n')
      .replaceAll('\r', r'\r');
  return "'$escaped'";
}

/// [argb] as the Dart literal `0xAARRGGBB`.
String colorLiteral(int argb) =>
    '0x${argb.toRadixString(16).padLeft(8, '0').toUpperCase()}';
