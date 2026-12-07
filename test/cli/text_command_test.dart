import 'dart:convert';
import 'dart:io';

import 'package:shutter/src/cli/agent_text.dart';
import 'package:shutter/src/cli/manual_text.dart';
import 'package:shutter/src/cli/text_command.dart';
import 'package:test/test.dart';

void main() {
  test('slug makes the key GitHub makes the anchor', () {
    expect(TextSections.slug('Patterns'), 'patterns');
    expect(
      TextSections.slug('Brightness and text scale'),
      'brightness-and-text-scale',
    );
    expect(
      TextSections.slug('Limitations of the flutter_test engine'),
      'limitations-of-the-flutter_test-engine',
    );
    expect(TextSections.slug('Preview `theme`'), 'preview-theme');
  });

  test('a text without sections is all core', () {
    final sections = TextSections('# title\n\nbody\n');
    expect(sections.core, '# title\n\nbody\n');
    expect(sections.keys, isEmpty);
  });

  test('sections run from their heading to the next', () {
    final sections = TextSections(
      '# t\n\ncore\n\n## A b\n\na\n\n### c\n\n## D\n\nd\n',
    );
    expect(sections.core, '# t\n\ncore\n');
    expect(sections.keys, ['a-b', 'd']);
    expect(sections.section('a-b'), '## A b\n\na\n\n### c\n');
    expect(sections.section('d'), '## D\n\nd\n');
  });

  test('a heading inside fenced code does not cut', () {
    final sections = TextSections('# t\n\n```bash\n## not\n```\n\n## A\n');
    expect(sections.core, '# t\n\n```bash\n## not\n```\n');
    expect(sections.keys, ['a']);
  });

  test('two sections with one key are refused', () {
    expect(() => TextSections('## A\n\n## a\n'), throwsArgumentError);
  });

  for (final (name, text, coreLimit) in [
    ('agent', agentText, 6000),
    ('manual', manualText, 3000),
  ]) {
    group('shutter $name', () {
      final sections = TextSections(text);
      final headings = sections.keys.toList();

      test('the core indexes every section, in order', () {
        final index = RegExp(
          r'^\* `([^`]+)`:',
          multiLine: true,
        ).allMatches(sections.core).map((m) => m[1]).toList();
        expect(index, headings);
      });

      test('no section is keyed all', () {
        expect(headings, isNot(contains('all')));
      });

      test('the core stays under $coreLimit bytes', () {
        expect(utf8.encode(sections.core).length, lessThanOrEqualTo(coreLimit));
      });

      // Claude Code hands an agent a command's output whole up to 30,000
      // characters, and only a preview past that.
      test('the core and every section reach an agent whole', () {
        expect(sections.core.length, lessThan(30000));
        for (final key in sections.keys) {
          expect(sections.section(key).length, lessThan(30000), reason: key);
        }
      });
    });
  }

  test('the whole playbook reaches an agent whole', () {
    expect(agentText.length, lessThan(30000));
  });

  test(
    'every `shutter agent <x>` and `shutter manual <x>` names a section',
    () {
      final keys = {
        'agent': {...TextSections(agentText).keys, 'all'},
        'manual': {...TextSections(manualText).keys, 'all'},
      };
      final reference = RegExp(r'`shutter (agent|manual) ([a-z0-9_-]+)`');
      for (final path in [
        'README.md',
        'doc/agent.md',
        'doc/manual.md',
        'skills/shutter-visual-check/SKILL.md',
      ]) {
        for (final m in reference.allMatches(File(path).readAsStringSync())) {
          expect(keys[m[1]], contains(m[2]), reason: '$path: ${m[0]}');
        }
      }
    },
  );
}
