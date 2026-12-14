import 'package:shutter/src/engine/test_output.dart';
import 'package:test/test.dart';

void main() {
  test('testOutput and firstCompileError', () {
    expect(
      testOutput('{"message":"m"}\n\n', '{"error":"e","other":1}'),
      'm\ne',
    );
    String? first(String output) =>
        firstCompileError(output, root: '/app', generatedDir: '/app/.t/r1');
    expect(
      first('x\n  lib/a.dart:1:2: Error: E\nlib/b.dart:1:2: Error'),
      'lib/a.dart:1:2: Error: E',
    );
    expect(
      first('/app/lib/a.dart:1:2: Error: E'),
      '/app/lib/a.dart:1:2: Error: E',
    );
    expect(first('.t/r1/shutter_test.dart:3:4: Error: G '), 'G');
    expect(first('/app/.t/r1/sources/l0.dart:3:4: Error: G'), 'G');
    expect(first('lib/b.dart:1:2: Warning: W'), isNull);
    expect(
      first(
        'Compilation failed for testPath=/app/.t/r1/shutter_test.dart: '
        '.t/r1/sources/l0.dart:11:1: Error: First\n'
        '.t/r1/shutter_test.dart:23:14: Error: Second',
      ),
      'First',
    );
  });
}
