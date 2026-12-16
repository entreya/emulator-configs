import 'package:emulator_configs/src/sdk.dart';

/// Answers adb commands from a table and records everything it was asked.
class FakeRunner implements CommandRunner {
  FakeRunner(this.responses);

  /// "arg1 arg2 ..." (without the executable) -> stdout.
  final Map<String, String> responses;
  final List<String> calls = [];
  final List<List<String>> detached = [];

  @override
  Future<CommandResult> run(String executable, List<String> args, {Duration timeout = Duration.zero}) async {
    final key = args.join(' ');
    calls.add(key);
    final out = responses[key];
    return out == null ? const CommandResult(1, '', 'not faked') : CommandResult(0, out, '');
  }

  @override
  Future<void> startDetached(String executable, List<String> args) async => detached.add(args);
}
