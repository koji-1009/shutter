import 'package:args/args.dart';
import 'package:args/command_runner.dart';

import '../shutter_exception.dart';
import '../version.dart';

import 'agent_text.dart';
import 'context.dart';
import 'diff_command.dart';
import 'doctor_command.dart';
import 'init_command.dart';
import 'io_sinks.dart';
import 'manual_text.dart';
import 'prune_command.dart';
import 'shot_command.dart';
import 'text_command.dart';

CommandRunner<int> buildCommandRunner([ShutterContext? context]) {
  final ctx = context ?? ShutterContext();
  return _ShutterRunner()
    ..argParser.addFlag(
      'version',
      negatable: false,
      help: 'Print the shutter version and exit.',
    )
    ..addCommand(
      TextCommand(
        name: 'agent',
        description:
            'Print the playbook for AI agents; `agent <topic>...` prints '
            'those topics, `agent all` the whole playbook.',
        text: agentText,
        part: 'topic',
      ),
    )
    ..addCommand(
      TextCommand(
        name: 'manual',
        description:
            'List the sections of the reference; `manual <section>...` '
            'prints those sections, `manual all` the whole reference.',
        text: manualText,
        part: 'section',
      ),
    )
    ..addCommand(DoctorCommand(ctx))
    ..addCommand(InitCommand(ctx))
    ..addCommand(ShotCommand(ctx))
    ..addCommand(ShotCommand(ctx, semantics: true))
    ..addCommand(DiffCommand(ctx))
    ..addCommand(PruneCommand(ctx));
}

class _ShutterRunner extends CommandRunner<int> {
  _ShutterRunner()
    : super(
        'shutter',
        'Turn the code diff of a Flutter change into before and after images.',
      );

  @override
  void printUsage() => ShutterIO.stdoutSink.writeln(usage);

  @override
  Future<int?> runCommand(ArgResults topLevelResults) async {
    if (topLevelResults.command == null && topLevelResults.flag('version')) {
      ShutterIO.stdoutSink.writeln('shutter $packageVersion');
      return 0;
    }
    try {
      return await super.runCommand(topLevelResults);
    } on ShutterException catch (e) {
      if (e.exitCode != 64) rethrow;
      // An argument a command rejects reads like one the parser rejects:
      // the message, then the command's usage, on stderr.
      final command = commands[topLevelResults.command!.name]!;
      throw UsageException(e.toString(), command.usage);
    }
  }

  @override
  String get usageFooter =>
      '\nAI agents: run `shutter agent` first — it is the playbook, and names '
      'the topics to print for more. `shutter manual` lists the sections of '
      'the reference.';
}
