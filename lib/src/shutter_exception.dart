import 'package:io/io.dart' show ExitCode;

/// An expected failure with a user-facing message and a sysexits-aligned
/// exit code. The `shutter` command prints [message] to stderr and exits
/// with [exitCode]; anything else escaping a command is `EX_SOFTWARE`
/// (70).
class ShutterException implements Exception {
  /// `EX_CONFIG` (78) — the project is not in a usable state.
  const new(this.message) : _code = ExitCode.config;

  /// `EX_NOINPUT` (66) — a named run or file does not exist.
  new noInput(this.message) : _code = ExitCode.noInput;

  /// `EX_USAGE` (64) — the arguments are inconsistent.
  new usage(this.message) : _code = ExitCode.usage;

  /// `EX_UNAVAILABLE` (69) — a required external tool (Flutter) is missing.
  new unavailable(this.message) : _code = ExitCode.unavailable;

  final String message;

  final ExitCode _code;

  int get exitCode => _code.code;

  @override
  String toString() => 'shutter: $message';
}
