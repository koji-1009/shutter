import 'package:args/command_runner.dart';
import 'package:io/io.dart' show ExitCode;

import '../shutter_exception.dart';
import 'io_sinks.dart';

/// A command that prints a document shipped in the binary: its core, the
/// text before the first `## ` heading, or the parts named after it.
class TextCommand({
  @override required final String name,
  @override required final String description,

  /// Mirror of a file under `doc/`, kept byte-identical by a test.
  required final String text,

  /// What the document calls a part: `topic` or `section`.
  required final String part,
}) extends Command<int> {
  late final TextSections _sections = TextSections(text);

  @override
  String get invocation => 'shutter $name [<$part>... | all]';

  @override
  String get usageFooter =>
      '\n${part[0].toUpperCase()}${part.substring(1)}s: '
      '${_sections.keys.join(', ')}.\n'
      '`all`, alone, prints the whole document.';

  @override
  Future<int> run() async {
    final names = argResults!.rest.toSet();
    if (names.isEmpty) {
      ShutterIO.stdoutSink.write(_sections.core);
    } else if (names.length == 1 && names.single == 'all') {
      ShutterIO.stdoutSink.write(text);
    } else {
      if (names.contains('all')) {
        throw ShutterException.usage('`all` takes no other $part.');
      }
      final unknown = names.where((n) => !_sections.keys.contains(n));
      if (unknown.isNotEmpty) {
        throw ShutterException.usage(
          'no $part ${unknown.join(', ')} in `shutter $name`.',
        );
      }
      ShutterIO.stdoutSink.write(names.map(_sections.section).join('\n'));
    }
    return ExitCode.success.code;
  }
}

/// A markdown document cut at its `## ` headings, outside fenced code.
class TextSections {
  new(String text) {
    final lines = text.split('\n');
    final headings = <int>[];
    var fenced = false;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].startsWith('```')) fenced = !fenced;
      if (!fenced && lines[i].startsWith('## ')) headings.add(i);
    }
    final ends = [...headings.skip(1), lines.length];
    core = _join(lines.take(headings.firstOrNull ?? lines.length));
    for (final (i, start) in headings.indexed) {
      final key = slug(lines[start].substring(3));
      if (_sections.containsKey(key)) {
        throw ArgumentError('two sections are keyed $key.');
      }
      _sections[key] = _join(lines.sublist(start, ends[i]));
    }
  }

  /// The text before the first `## ` heading.
  late final String core;

  final _sections = <String, String>{};

  /// The section keys, in document order.
  Iterable<String> get keys => _sections.keys;

  /// The section [key], from its heading to the next one.
  String section(String key) => _sections[key]!;

  /// The key of a heading: lowercased, with everything but ASCII letters,
  /// digits, spaces, `-`, and `_` dropped, and spaces turned into `-`, as
  /// GitHub makes the anchor of an ASCII heading.
  static String slug(String heading) => heading
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9 _-]'), '')
      .replaceAll(' ', '-');

  static String _join(Iterable<String> lines) =>
      '${lines.join('\n').trimRight()}\n';
}
