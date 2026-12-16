import 'dart:io';

import 'ini_file.dart';
import 'launch_options.dart';

/// One Android Virtual Device on disk.
class Avd {
  Avd({required this.name, required this.dir});

  final String name;

  /// The `<name>.avd` folder.
  final String dir;

  String get _sep => Platform.pathSeparator;
  File get configFile => File('$dir${_sep}config.ini');
  File get launchFile => File('$dir${_sep}emulator-configs.json');

  Future<IniFile> readConfig() async => IniFile.parse(await configFile.readAsString());

  /// Writes [config], keeping a one-time backup of the original file as
  /// `config.ini.orig` and the previous version as `config.ini.bak`.
  Future<void> writeConfig(IniFile config) async {
    final orig = File('${configFile.path}.orig');
    if (!await orig.exists()) await configFile.copy(orig.path);
    await configFile.copy('${configFile.path}.bak');
    await configFile.writeAsString(config.toString());
  }

  Future<LaunchOptions> readLaunchOptions() async {
    if (!await launchFile.exists()) return const LaunchOptions();
    return LaunchOptions.decode(await launchFile.readAsString());
  }

  Future<void> writeLaunchOptions(LaunchOptions options) => launchFile.writeAsString('${options.encode()}\n');

  /// e.g. "Android 16 (API 36) · Google APIs · arm64-v8a", from config.ini.
  static String describe(Map<String, String> config) {
    final sysdir = config['image.sysdir.1'] ?? '';
    final api = RegExp(r'android-(\d+)').firstMatch(sysdir)?.group(1);
    final tag = config['tag.display'] ?? config['tag.id'];
    final abi = config['abi.type'];
    return [
      if (api != null) 'API $api',
      if (tag != null && tag.isNotEmpty) tag,
      if (abi != null && abi.isNotEmpty) abi,
    ].join(' · ');
  }
}

/// Lists AVDs from `<avdHome>/*.ini` pointer files, like `emulator -list-avds`.
Future<List<Avd>> listAvds(String avdHome) async {
  final home = Directory(avdHome);
  if (!await home.exists()) return [];
  final sep = Platform.pathSeparator;
  final avds = <Avd>[];
  await for (final entity in home.list()) {
    if (entity is! File || !entity.path.endsWith('.ini')) continue;
    final fileName = entity.uri.pathSegments.last;
    final name = fileName.substring(0, fileName.length - 4);
    final pointer = IniFile.parse(await entity.readAsString());
    var dir = pointer['path'] ?? '$avdHome$sep$name.avd';
    if (!await Directory(dir).exists()) {
      // The pointer can be stale after moving the home folder; try the
      // relative path next to it.
      final rel = pointer['path.rel'];
      final candidate = rel != null ? '${home.parent.path}$sep$rel' : '$avdHome$sep$name.avd';
      if (!await Directory(candidate).exists()) continue;
      dir = candidate;
    }
    avds.add(Avd(name: name, dir: dir));
  }
  avds.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return avds;
}
