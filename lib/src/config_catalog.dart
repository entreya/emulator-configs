/// The AVD `config.ini` keys the app knows how to edit, with friendly labels.
library;

enum OptionKind { toggle, choice, text }

class ConfigOption {
  const ConfigOption({
    required this.key,
    required this.label,
    required this.help,
    required this.kind,
    this.defaultValue,
    this.choices = const {},
  });

  final String key;
  final String label;
  final String help;
  final OptionKind kind;

  /// What the emulator assumes when the key is missing.
  final String? defaultValue;

  /// For [OptionKind.choice]: value -> label.
  final Map<String, String> choices;
}

class ConfigSection {
  const ConfigSection(this.title, this.options);

  final String title;
  final List<ConfigOption> options;
}

/// `config.ini` stores booleans as yes/no.
bool parseYesNo(String? v, {bool fallback = false}) {
  if (v == null) return fallback;
  return const {'yes', 'true', '1', 'on'}.contains(v.trim().toLowerCase());
}

String yesNo(bool v) => v ? 'yes' : 'no';

const configSections = <ConfigSection>[
  ConfigSection('Input', [
    ConfigOption(
      key: 'hw.keyboard',
      label: 'Use computer keyboard',
      help: 'Lets you type into the emulator with your physical keyboard.',
      kind: OptionKind.toggle,
      defaultValue: 'no',
    ),
    ConfigOption(
      key: 'hw.dPad',
      label: 'D-pad',
      help: 'Arrow-key navigation like a TV remote.',
      kind: OptionKind.toggle,
      defaultValue: 'no',
    ),
  ]),
  ConfigSection('Performance', [
    ConfigOption(
      key: 'hw.gpu.enabled',
      label: 'GPU acceleration',
      help:
          "Render with your computer's GPU. Turn on if the UI is slow or "
          '"System UI isn\'t responding" appears.',
      kind: OptionKind.toggle,
      defaultValue: 'no',
    ),
    ConfigOption(
      key: 'hw.gpu.mode',
      label: 'Graphics mode',
      help: 'host = real GPU (fastest). swiftshader = CPU rendering (most compatible).',
      kind: OptionKind.choice,
      defaultValue: 'auto',
      choices: {'auto': 'Automatic', 'host': 'Hardware (host GPU)', 'swiftshader_indirect': 'Software (SwiftShader)'},
    ),
    ConfigOption(
      key: 'hw.ramSize',
      label: 'RAM',
      help: 'Memory given to the emulator. 4 GB is comfortable for modern Android.',
      kind: OptionKind.choice,
      defaultValue: '2048',
      choices: {'2048': '2 GB', '3072': '3 GB', '4096': '4 GB', '6144': '6 GB', '8192': '8 GB'},
    ),
    ConfigOption(
      key: 'hw.cpu.ncore',
      label: 'CPU cores',
      help: 'Virtual CPU cores.',
      kind: OptionKind.choice,
      defaultValue: '2',
      choices: {'1': '1', '2': '2', '4': '4', '6': '6', '8': '8'},
    ),
    ConfigOption(
      key: 'vm.heapSize',
      label: 'App heap size (MB)',
      help: 'Maximum memory a single app may use.',
      kind: OptionKind.choice,
      defaultValue: '228',
      choices: {'228': '228 MB', '256': '256 MB', '384': '384 MB', '512': '512 MB', '576': '576 MB'},
    ),
    ConfigOption(
      key: 'fastboot.forceColdBoot',
      label: 'Always cold boot',
      help: 'Ignore the saved snapshot and boot fresh every time (slower, cleaner).',
      kind: OptionKind.toggle,
      defaultValue: 'no',
    ),
  ]),
  ConfigSection('Storage', [
    ConfigOption(
      key: 'disk.dataPartition.size',
      label: 'Internal storage',
      help: 'e.g. 6G or 8192M. Growing it may need "Wipe data" on next launch.',
      kind: OptionKind.text,
      defaultValue: '6G',
    ),
    ConfigOption(key: 'sdcard.size', label: 'SD card', help: 'e.g. 512M. Leave empty for none.', kind: OptionKind.text),
  ]),
  ConfigSection('Camera & audio', [
    ConfigOption(
      key: 'hw.camera.back',
      label: 'Back camera',
      help: 'virtualscene = a 3D room you can walk around in.',
      kind: OptionKind.choice,
      defaultValue: 'emulated',
      choices: {'emulated': 'Emulated', 'virtualscene': 'Virtual scene', 'webcam0': 'Webcam', 'none': 'None'},
    ),
    ConfigOption(
      key: 'hw.camera.front',
      label: 'Front camera',
      help: "Use 'Webcam' to pass your computer's camera through.",
      kind: OptionKind.choice,
      defaultValue: 'emulated',
      choices: {'emulated': 'Emulated', 'webcam0': 'Webcam', 'none': 'None'},
    ),
    ConfigOption(
      key: 'hw.audioInput',
      label: 'Microphone',
      help: 'Allow the emulator to use the microphone.',
      kind: OptionKind.toggle,
      defaultValue: 'yes',
    ),
    ConfigOption(
      key: 'hw.audioOutput',
      label: 'Speaker',
      help: 'Play sound from the emulator.',
      kind: OptionKind.toggle,
      defaultValue: 'yes',
    ),
  ]),
  ConfigSection('Window', [
    ConfigOption(
      key: 'showDeviceFrame',
      label: 'Show device frame',
      help: 'Draw the phone bezel around the screen.',
      kind: OptionKind.toggle,
      defaultValue: 'yes',
    ),
  ]),
];
