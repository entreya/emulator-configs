import 'screen.dart';
import 'sdk.dart';

/// A connected device or running emulator, from `adb devices`.
class Device {
  const Device({required this.serial, required this.state, this.avdName});

  final String serial;

  /// `device`, `offline`, `unauthorized`, ...
  final String state;

  /// Set for emulators: which AVD they are running.
  final String? avdName;

  bool get isEmulator => serial.startsWith('emulator-');
  bool get isOnline => state == 'device';
  String get title => avdName?.replaceAll('_', ' ') ?? serial;
}

class Adb {
  Adb(this.sdk, this.runner);

  final AndroidSdk sdk;
  final CommandRunner runner;

  Future<CommandResult> _adb(List<String> args, {Duration timeout = const Duration(seconds: 15)}) =>
      runner.run(sdk.adb, args, timeout: timeout);

  Future<List<Device>> devices() async {
    final r = await _adb(['devices']);
    if (!r.ok) return [];
    final list = <Device>[];
    for (final line in r.stdout.split('\n').skip(1)) {
      final parts = line.trim().split(RegExp(r'\s+'));
      if (parts.length < 2) continue;
      final serial = parts[0];
      String? avd;
      if (serial.startsWith('emulator-') && parts[1] == 'device') {
        avd = await avdNameOf(serial);
      }
      list.add(Device(serial: serial, state: parts[1], avdName: avd));
    }
    return list;
  }

  /// `adb emu avd name` prints the AVD name followed by `OK`.
  Future<String?> avdNameOf(String serial) async {
    final r = await _adb(['-s', serial, 'emu', 'avd', 'name']);
    if (!r.ok) return null;
    final name = r.stdout
        .split('\n')
        .map((l) => l.trim())
        .firstWhere((l) => l.isNotEmpty && l != 'OK', orElse: () => '');
    return name.isEmpty ? null : name;
  }

  Future<CommandResult> shell(String serial, List<String> command) => _adb(['-s', serial, 'shell', ...command]);

  /// Current physical and overridden screen size/density.
  Future<LiveScreen?> readScreen(String serial) async {
    final size = await shell(serial, ['wm', 'size']);
    final density = await shell(serial, ['wm', 'density']);
    if (!size.ok || !density.ok) return null;
    return LiveScreen.parse(size.stdout, density.stdout);
  }

  /// Overrides the screen until reset (survives reboots, not "Wipe data").
  Future<void> overrideScreen(String serial, ScreenSize screen) async {
    for (final cmd in [
      ['wm', 'size', '${screen.width}x${screen.height}'],
      ['wm', 'density', '${screen.density}'],
    ]) {
      final r = await shell(serial, cmd);
      if (!r.ok) throw Exception(r.stderr.trim().isEmpty ? r.stdout.trim() : r.stderr.trim());
    }
  }

  Future<void> resetScreen(String serial) async {
    await shell(serial, ['wm', 'size', 'reset']);
    await shell(serial, ['wm', 'density', 'reset']);
  }

  /// Asks the emulator to shut down.
  Future<CommandResult> killEmulator(String serial) => _adb(['-s', serial, 'emu', 'kill']);
}

/// A setting that can be read from and written to a running device over adb.
class DeviceSetting {
  const DeviceSetting({
    required this.id,
    required this.label,
    required this.help,
    required this.choices,
    required this.read,
    required this.write,
  });

  final String id;
  final String label;
  final String help;

  /// value -> label. Two-entry maps with 'on'/'off' render as switches.
  final Map<String, String> choices;
  final Future<String?> Function(Adb adb, String serial) read;
  final Future<void> Function(Adb adb, String serial, String value) write;

  bool get isToggle => choices.length == 2 && choices.containsKey('on') && choices.containsKey('off');
}

Future<String?> _get(Adb adb, String serial, String namespace, String key) async {
  final r = await adb.shell(serial, ['settings', 'get', namespace, key]);
  if (!r.ok) return null;
  final v = r.stdout.trim();
  return v == 'null' || v.isEmpty ? null : v;
}

Future<void> _put(Adb adb, String serial, String namespace, String key, String value) async {
  final r = await adb.shell(serial, ['settings', 'put', namespace, key, value]);
  if (!r.ok) throw Exception(r.stderr.trim().isEmpty ? r.stdout.trim() : r.stderr.trim());
}

/// Simple on/off backed by one `settings` key.
DeviceSetting _toggle({
  required String id,
  required String label,
  required String help,
  required String namespace,
  required String key,
  String onValue = '1',
  String offValue = '0',
  bool defaultOn = false,
}) => DeviceSetting(
  id: id,
  label: label,
  help: help,
  choices: const {'on': 'On', 'off': 'Off'},
  read: (adb, s) async {
    final v = await _get(adb, s, namespace, key);
    if (v == null) return defaultOn ? 'on' : 'off';
    return v == offValue ? 'off' : 'on';
  },
  write: (adb, s, v) => _put(adb, s, namespace, key, v == 'on' ? onValue : offValue),
);

/// Device-side tweaks. They take effect immediately and persist in the
/// emulator's data partition (lost on "Wipe data").
final deviceSettings = <DeviceSetting>[
  _toggle(
    id: 'captive_portal',
    label: 'Internet check',
    help:
        'Android pings Google to decide if Wi-Fi "has internet". Turn off behind '
        'corporate proxies (e.g. Zscaler) so Wi-Fi isn\'t marked as no-internet.',
    namespace: 'global',
    key: 'captive_portal_mode',
    defaultOn: true,
  ),
  DeviceSetting(
    id: 'private_dns',
    label: 'Private DNS',
    help:
        'Off fixes "Private DNS server cannot be accessed". To fix DNS itself, '
        'set DNS servers in Launch options instead.',
    choices: const {
      'off': 'Off',
      'opportunistic': 'Automatic',
      'dns.google': 'dns.google',
      'one.one.one.one': 'Cloudflare',
    },
    read: (adb, s) async {
      final mode = await _get(adb, s, 'global', 'private_dns_mode') ?? 'opportunistic';
      if (mode != 'hostname') return mode;
      return await _get(adb, s, 'global', 'private_dns_specifier') ?? 'opportunistic';
    },
    write: (adb, s, v) async {
      if (v == 'off' || v == 'opportunistic') {
        await _put(adb, s, 'global', 'private_dns_mode', v);
      } else {
        await _put(adb, s, 'global', 'private_dns_specifier', v);
        await _put(adb, s, 'global', 'private_dns_mode', 'hostname');
      }
    },
  ),
  DeviceSetting(
    id: 'animations',
    label: 'Animations',
    help: 'Window, transition and animator speed. "Off" makes UI tests faster and less flaky.',
    choices: const {'0': 'Off', '0.5': '0.5×', '1': 'Normal', '2': 'Slow (2×)', '5': 'Very slow (5×)'},
    read: (adb, s) async {
      final v = await _get(adb, s, 'global', 'animator_duration_scale') ?? '1';
      final d = double.tryParse(v) ?? 1;
      return d == d.roundToDouble() ? d.toInt().toString() : d.toString();
    },
    write: (adb, s, v) async {
      for (final k in ['window_animation_scale', 'transition_animation_scale', 'animator_duration_scale']) {
        await _put(adb, s, 'global', k, v);
      }
    },
  ),
  _toggle(
    id: 'show_touches',
    label: 'Show taps',
    help: 'Draw a dot where you click. Handy for screen recordings.',
    namespace: 'system',
    key: 'show_touches',
  ),
  _toggle(
    id: 'pointer_location',
    label: 'Pointer location',
    help: 'Overlay with touch coordinates.',
    namespace: 'system',
    key: 'pointer_location',
  ),
  _toggle(
    id: 'stay_awake',
    label: 'Stay awake',
    help: 'Keep the screen on while the emulator runs.',
    namespace: 'global',
    key: 'stay_on_while_plugged_in',
    onValue: '7',
  ),
  _toggle(
    id: 'show_ime',
    label: 'On-screen keyboard with physical keyboard',
    help: 'Show the soft keyboard even when your computer keyboard is connected.',
    namespace: 'secure',
    key: 'show_ime_with_hard_keyboard',
  ),
  DeviceSetting(
    id: 'dark_mode',
    label: 'Dark theme',
    help: 'System-wide dark mode.',
    choices: const {'on': 'On', 'off': 'Off'},
    read: (adb, s) async {
      final r = await adb.shell(s, ['cmd', 'uimode', 'night']);
      return r.stdout.toLowerCase().contains('yes') ? 'on' : 'off';
    },
    write: (adb, s, v) async {
      await adb.shell(s, ['cmd', 'uimode', 'night', v == 'on' ? 'yes' : 'no']);
    },
  ),
  DeviceSetting(
    id: 'font_scale',
    label: 'Font size',
    help: 'Test how your layouts cope with larger text.',
    choices: const {'0.85': 'Small', '1.0': 'Default', '1.15': 'Large', '1.3': 'Largest', '2.0': 'Huge (2×)'},
    read: (adb, s) async {
      final v = double.tryParse(await _get(adb, s, 'system', 'font_scale') ?? '') ?? 1.0;
      return v.toString();
    },
    write: (adb, s, v) => _put(adb, s, 'system', 'font_scale', v),
  ),
  DeviceSetting(
    id: 'layout_bounds',
    label: 'Show layout bounds',
    help: 'Outline every view (native Android views; Flutter uses its own debug paint).',
    choices: const {'on': 'On', 'off': 'Off'},
    read: (adb, s) async {
      final r = await adb.shell(s, ['getprop', 'debug.layout']);
      return r.stdout.trim() == 'true' ? 'on' : 'off';
    },
    write: (adb, s, v) async {
      await adb.shell(s, ['setprop', 'debug.layout', v == 'on' ? 'true' : 'false']);
      // Ask running apps to redraw so the change shows immediately.
      await adb.shell(s, ['service', 'call', 'activity', '1599295570']);
    },
  ),
];
