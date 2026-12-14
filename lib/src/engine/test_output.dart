import 'dart:convert';

import 'package:path/path.dart' as p;

/// The id of the shot a line of `flutter test --reporter json` output
/// reports finished, else null. Each test is named after its shot, and
/// [names] keeps the name of each test seen starting, by its test id;
/// hidden tests (loading the suite, `setUpAll`) are not shots.
String? finishedShot(String line, Map<int, String> names) {
  switch (_json(line)) {
    case {
      'type': 'testStart',
      'test': {'id': final int id, 'name': final String name},
    }:
      names[id] = name;
    case {'type': 'testDone', 'testID': final int id, 'hidden': false}:
      return names[id];
  }
  return null;
}

/// Flattens `flutter test --reporter json` output: `error` and `message`
/// fields of JSON events, and every non-JSON line as-is.
String testOutput(String stdout, String stderr) {
  final lines = <String>[];
  for (final line in '$stdout\n$stderr'.split('\n')) {
    if (_json(line) case final Map<String, Object?> event) {
      for (final key in const ['error', 'message']) {
        if (event[key] case final String text) lines.add(text);
      }
    } else if (line.trim().isNotEmpty) {
      lines.add(line);
    }
  }
  return lines.join('\n');
}

/// The JSON value [line] holds, or null when it is not JSON.
Object? _json(String line) {
  try {
    return jsonDecode(line);
  } on FormatException {
    return null;
  }
}

/// The first `path:line:column: Error: message` in [output], or only its
/// message when the path (relative to [root]) is under [generatedDir]:
/// that file is gone after the run, and its path holds the run id.
/// The first error can follow `Compilation failed for testPath=...: ` on
/// its line, so it need not start one.
String? firstCompileError(
  String output, {
  required String root,
  required String generatedDir,
}) {
  final match = RegExp(
    r'(?:^|\s)(\S+?\.dart):\d+:\d+: Error: (.*)$',
    multiLine: true,
  ).firstMatch(output);
  if (match == null) return null;
  final generated = p.isWithin(generatedDir, p.join(root, match.group(1)!));
  return match.group(generated ? 2 : 0)!.trim();
}

/// The last 20 lines of [output].
String lastLines(String output) {
  final lines = output.trim().split('\n');
  final tail = lines.length > 20 ? lines.sublist(lines.length - 20) : lines;
  return tail.join('\n');
}
