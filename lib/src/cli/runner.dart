import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:io/io.dart' show ExitCode;

import '../context.dart';
import '../shutter_exception.dart';
import '../version.dart';
import 'agent_text.dart';
import 'diff_command.dart';
import 'doctor_command.dart';
import 'init_command.dart';
import 'io_sinks.dart';
import 'manual_text.dart';
import 'prune_command.dart';
import 'shot_command.dart';
import 'text_command.dart';

CommandRunner<int> buildCommandRunner(ShutterContext context) {
  return _ShutterRunner()
    ..argParser.addFlag(
      'version',
      negatable: false,
      help: 'Print the shutter version and exit.',
    )
    ..argParser.addFlag(
      'verbose',
      abbr: 'v',
      negatable: false,
      help: 'Print the stack trace of an internal error.',
    )
    ..addCommand(
      TextCommand(
        name: 'agent',
        description:
            "Print the playbook's core for AI agents, or the topics named.",
        text: agentText,
        part: 'topic',
      ),
    )
    ..addCommand(
      TextCommand(
        name: 'manual',
        description:
            'List the sections of the reference, or print those named.',
        text: manualText,
        part: 'section',
      ),
    )
    ..addCommand(DoctorCommand(context))
    ..addCommand(InitCommand(context))
    ..addCommand(ShotCommand(context))
    ..addCommand(ShotCommand(context, semantics: true))
    ..addCommand(DiffCommand(context))
    ..addCommand(PruneCommand(context));
}

class _ShutterRunner extends CommandRunner<int> {
  new()
    : super(
        'shutter',
        'Turn a change in Flutter code into before and after images.',
      );

  @override
  void printUsage() => ShutterIO.stdoutSink.writeln(usage);

  @override
  Future<int?> runCommand(ArgResults topLevelResults) async {
    if (topLevelResults.command == null && topLevelResults.flag('version')) {
      ShutterIO.stdoutSink.writeln('shutter $packageVersion');
      return ExitCode.success.code;
    }
    try {
      return await super.runCommand(topLevelResults);
    } on ShutterException catch (e) {
      if (e.exitCode != ExitCode.usage.code) rethrow;
      // An argument a command rejects reads like one the parser rejects:
      // the message, then the command's usage, on stderr.
      final command = commands[topLevelResults.command!.name]!;
      throw UsageException(e.toString(), command.usage);
    }
  }

  @override
  String get usageFooter => '\nAI agents: run `shutter agent` first.';
}
