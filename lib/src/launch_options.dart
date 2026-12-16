import 'dart:convert';

/// Command-line flags used when starting an emulator.
///
/// These are not part of `config.ini`, so the app stores them next to it in
/// `emulator-configs.json` inside the AVD folder.
class LaunchOptions {
  const LaunchOptions({
    this.dnsServers = '',
    this.httpProxy = '',
    this.coldBoot = false,
    this.noSnapshotSave = false,
    this.wipeData = false,
    this.noAudio = false,
    this.extraArgs = '',
  });

  factory LaunchOptions.fromJson(Map<String, Object?> json) => LaunchOptions(
    dnsServers: json['dnsServers'] as String? ?? '',
    httpProxy: json['httpProxy'] as String? ?? '',
    coldBoot: json['coldBoot'] as bool? ?? false,
    noSnapshotSave: json['noSnapshotSave'] as bool? ?? false,
    noAudio: json['noAudio'] as bool? ?? false,
    extraArgs: json['extraArgs'] as String? ?? '',
    // wipeData is deliberately one-shot and never persisted.
  );

  static LaunchOptions decode(String text) {
    try {
      final v = jsonDecode(text);
      if (v is Map<String, Object?>) return LaunchOptions.fromJson(v);
    } on FormatException {
      // fall through
    }
    return const LaunchOptions();
  }

  /// Comma-separated DNS servers, e.g. `192.168.1.1,8.8.8.8`.
  final String dnsServers;

  /// e.g. `http://127.0.0.1:9000`.
  final String httpProxy;
  final bool coldBoot;
  final bool noSnapshotSave;
  final bool wipeData;
  final bool noAudio;

  /// Anything else, space separated.
  final String extraArgs;

  LaunchOptions copyWith({
    String? dnsServers,
    String? httpProxy,
    bool? coldBoot,
    bool? noSnapshotSave,
    bool? wipeData,
    bool? noAudio,
    String? extraArgs,
  }) => LaunchOptions(
    dnsServers: dnsServers ?? this.dnsServers,
    httpProxy: httpProxy ?? this.httpProxy,
    coldBoot: coldBoot ?? this.coldBoot,
    noSnapshotSave: noSnapshotSave ?? this.noSnapshotSave,
    wipeData: wipeData ?? this.wipeData,
    noAudio: noAudio ?? this.noAudio,
    extraArgs: extraArgs ?? this.extraArgs,
  );

  Map<String, Object?> toJson() => {
    'dnsServers': dnsServers,
    'httpProxy': httpProxy,
    'coldBoot': coldBoot,
    'noSnapshotSave': noSnapshotSave,
    'noAudio': noAudio,
    'extraArgs': extraArgs,
  };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// Arguments for the `emulator` binary.
  List<String> toArgs(String avdName) {
    final dns = dnsServers.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).join(',');
    return [
      '-avd',
      avdName,
      if (dns.isNotEmpty) ...['-dns-server', dns],
      if (httpProxy.trim().isNotEmpty) ...['-http-proxy', httpProxy.trim()],
      if (coldBoot) '-no-snapshot-load',
      if (noSnapshotSave) '-no-snapshot-save',
      if (wipeData) '-wipe-data',
      if (noAudio) '-no-audio',
      ...extraArgs.split(RegExp(r'\s+')).where((s) => s.isNotEmpty),
    ];
  }

  /// A shell command you can paste into a terminal.
  String toShellCommand(String emulatorPath, String avdName) =>
      [emulatorPath, ...toArgs(avdName)].map(_shellQuote).join(' ');

  /// A `dart.flutterCustomEmulators` entry for VS Code's settings.json, so
  /// Flutter launches this emulator with the same flags.
  String toVsCodeSetting(String emulatorPath, String avdName) {
    final entry = {
      'id': avdName,
      'name': avdName.replaceAll('_', ' '),
      'executable': emulatorPath,
      'args': toArgs(avdName),
    };
    return '"dart.flutterCustomEmulators": [\n'
        '${const JsonEncoder.withIndent('  ').convert(entry).split('\n').map((l) => '  $l').join('\n')}\n'
        ']';
  }

  static String _shellQuote(String s) =>
      RegExp(r'^[A-Za-z0-9_./:,=@+-]+$').hasMatch(s) ? s : "'${s.replaceAll("'", r"'\''")}'";
}
