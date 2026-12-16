import 'dart:io';

/// Result of running a command.
class CommandResult {
  const CommandResult(this.exitCode, this.stdout, this.stderr);

  final int exitCode;
  final String stdout;
  final String stderr;

  bool get ok => exitCode == 0;
}

/// Runs external commands. Swappable in tests.
abstract class CommandRunner {
  Future<CommandResult> run(String executable, List<String> args, {Duration timeout});

  /// Starts a long-lived process (the emulator) that outlives the app.
  Future<void> startDetached(String executable, List<String> args);
}

class SystemCommandRunner implements CommandRunner {
  const SystemCommandRunner();

  @override
  Future<CommandResult> run(
    String executable,
    List<String> args, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    try {
      final r = await Process.run(executable, args).timeout(timeout);
      return CommandResult(r.exitCode, '${r.stdout}', '${r.stderr}');
    } on ProcessException catch (e) {
      return CommandResult(127, '', e.message);
    } on Exception catch (e) {
      return CommandResult(1, '', '$e');
    }
  }

  @override
  Future<void> startDetached(String executable, List<String> args) async {
    await Process.start(executable, args, mode: ProcessStartMode.detached);
  }
}

/// Where the Android SDK and the AVDs live on this machine.
class AndroidSdk {
  AndroidSdk({required this.sdkRoot, required this.avdHome});

  /// Finds the SDK and AVD folders the same way the Android tools do.
  ///
  /// Apps opened from Finder/Start menu don't inherit shell variables, so the
  /// platform default locations are checked as well.
  factory AndroidSdk.detect({Map<String, String>? environment}) {
    final env = environment ?? Platform.environment;
    final home = env['HOME'] ?? env['USERPROFILE'] ?? '';
    final sep = Platform.pathSeparator;

    final sdkCandidates = <String>[
      ?env['ANDROID_HOME'],
      ?env['ANDROID_SDK_ROOT'],
      if (Platform.isMacOS) '$home/Library/Android/sdk',
      if (Platform.isLinux) '$home/Android/Sdk',
      if (Platform.isWindows && env['LOCALAPPDATA'] != null) '${env['LOCALAPPDATA']}\\Android\\Sdk',
    ];
    final sdkRoot = sdkCandidates.firstWhere(
      (p) => p.isNotEmpty && Directory(p).existsSync(),
      orElse: () => sdkCandidates.isEmpty ? '' : sdkCandidates.first,
    );

    final avdHome =
        env['ANDROID_AVD_HOME'] ??
        (env['ANDROID_USER_HOME'] != null ? '${env['ANDROID_USER_HOME']}${sep}avd' : '$home$sep.android${sep}avd');

    return AndroidSdk(sdkRoot: sdkRoot, avdHome: avdHome);
  }

  final String sdkRoot;
  final String avdHome;

  String get _exe => Platform.isWindows ? '.exe' : '';
  String get _sep => Platform.pathSeparator;

  String get adb => '$sdkRoot${_sep}platform-tools${_sep}adb$_exe';
  String get emulator => '$sdkRoot${_sep}emulator${_sep}emulator$_exe';

  bool get isValid => File(adb).existsSync() || File(emulator).existsSync();
}
