import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shutter/src/cli/agent_text.dart';
import 'package:shutter/src/cli/text_command.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

/// `skills/` ships in the package for `dart run skills get` and
/// `dart run skills add`, which require `<package>-<skill>` names and a
/// YAML frontmatter with `name`.
void main() {
  final skills = Directory('skills').listSync().whereType<Directory>().toList();

  test('there is a skill', () => expect(skills, isNotEmpty));

  for (final dir in skills) {
    final name = p.basename(dir.path);
    test('$name: named after the package, frontmatter matches', () {
      expect(name, startsWith('shutter-'));
      final content = File(p.join(dir.path, 'SKILL.md')).readAsStringSync();
      expect(content, startsWith('---\n'));
      final end = content.indexOf('---', 3);
      final frontmatter = loadYaml(content.substring(3, end)) as YamlMap;
      expect(frontmatter['name'], name);
      expect(frontmatter['description'], isA<String>());
      expect(content.split('\n').length, lessThan(500));
    });
  }

  // The skill is the playbook split as `shutter agent` splits it: SKILL.md
  // holds the core, and references/<topic>.md each topic, with every
  // `shutter agent <topic>` turned into a link to that file.
  group('shutter-visual-check mirrors doc/agent.md', () {
    const dir = 'skills/shutter-visual-check';
    final sections = TextSections(agentText);

    test('SKILL.md is the frontmatter and the core', () {
      expect(sections.core, contains(_indexLead));
      final content = File('$dir/SKILL.md').readAsStringSync();
      final body = content.substring(content.indexOf('---\n', 4) + 4);
      expect(body, '\n${skillText(sections.core, sections.keys)}');
    });

    test('references/ holds each topic and nothing else', () {
      final files = Directory(
        '$dir/references',
      ).listSync().map((file) => p.basename(file.path)).toList()..sort();
      expect(files, [for (final key in sections.keys) '$key.md']..sort());
      for (final key in sections.keys) {
        expect(
          File('$dir/references/$key.md').readAsStringSync(),
          skillText(sections.section(key), sections.keys),
          reason: key,
        );
      }
    });
  });
}

/// The line of the core that leads into its topic index.
const _indexLead =
    '`shutter agent <topic>...` prints the topics named, '
    'and `shutter agent all` the whole playbook:';

/// [text] of the playbook as the skill holds it: the index lead replaced,
/// and each of the topic [keys] in the index or named as
/// `shutter agent <key>` turned into a link to its file.
String skillText(String text, Iterable<String> keys) {
  final key = keys.map(RegExp.escape).join('|');
  return text
      .replaceFirst(_indexLead, 'Each topic is a file of this skill:')
      .replaceAllMapped(
        RegExp('^\\* `($key)`:', multiLine: true),
        (match) => '* [`${match[1]}`](references/${match[1]}.md):',
      )
      .replaceAllMapped(
        RegExp('`shutter agent ($key)`'),
        (match) => '[`${match[1]}`](references/${match[1]}.md)',
      );
}
