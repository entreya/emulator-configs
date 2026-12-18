import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../avd.dart';
import '../config_catalog.dart';
import '../ini_file.dart';
import '../launch_options.dart';
import '../screen.dart';
import 'screen_picker.dart';

/// Left: list of AVDs. Right: the selected AVD's settings.
class AvdPage extends StatefulWidget {
  const AvdPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<AvdPage> createState() => _AvdPageState();
}

class _AvdPageState extends State<AvdPage> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    if (c.avds.isEmpty) {
      return _Empty(
        icon: Icons.phone_android,
        title: 'No emulators found',
        message: 'Looked in ${c.sdk.avdHome}.\nCreate one in Android Studio → Device Manager, then press Refresh.',
      );
    }
    final avd = c.avds.firstWhere((a) => a.name == _selected, orElse: () => c.avds.first);
    return Row(
      children: [
        SizedBox(
          width: 260,
          child: ListView(
            padding: const EdgeInsets.all(8),
            children: [
              for (final a in c.avds)
                _AvdTile(
                  avd: a,
                  selected: a.name == avd.name,
                  running: c.runningDeviceFor(a) != null,
                  starting: c.starting.contains(a.name),
                  onTap: () => setState(() => _selected = a.name),
                ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: AvdDetail(key: ValueKey(avd.name), avd: avd, controller: c),
        ),
      ],
    );
  }
}

class _AvdTile extends StatelessWidget {
  const _AvdTile({
    required this.avd,
    required this.selected,
    required this.running,
    required this.starting,
    required this.onTap,
  });

  final Avd avd;
  final bool selected;
  final bool running;
  final bool starting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      selected: selected,
      selectedTileColor: scheme.secondaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading: const Icon(Icons.smartphone),
      title: Text(avd.name.replaceAll('_', ' ')),
      subtitle: Text(running ? 'Running' : (starting ? 'Starting…' : 'Stopped')),
      trailing: Icon(
        Icons.circle,
        size: 10,
        color: running ? Colors.green : (starting ? Colors.orange : scheme.outlineVariant),
      ),
      onTap: onTap,
    );
  }
}

/// Settings for one AVD.
class AvdDetail extends StatefulWidget {
  const AvdDetail({super.key, required this.avd, required this.controller});

  final Avd avd;
  final AppController controller;

  @override
  State<AvdDetail> createState() => _AvdDetailState();
}

class _AvdDetailState extends State<AvdDetail> {
  IniFile? _config;
  Map<String, String> _saved = {};
  final Map<String, String?> _pending = {};

  /// Bumped when edits are discarded or reloaded so text fields reset.
  int _generation = 0;
  LaunchOptions _launch = const LaunchOptions();
  final _raw = TextEditingController();
  String? _loadError;
  bool _busy = false;

  Avd get avd => widget.avd;
  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _raw.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final config = await avd.readConfig();
      final launch = await avd.readLaunchOptions();
      if (!mounted) return;
      setState(() {
        _config = config;
        _saved = config.toMap();
        _pending.clear();
        _generation++;
        _launch = launch;
        _raw.text = config.toString();
        _loadError = null;
      });
    } on Exception catch (e) {
      if (mounted) setState(() => _loadError = '$e');
    }
  }

  String? _value(ConfigOption o) => _pending.containsKey(o.key) ? _pending[o.key] : _saved[o.key];

  void _set(ConfigOption o, String? v) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() => _setKey(o.key, v));
  }

  void _setKey(String key, String? v) {
    if (v == _saved[key]) {
      _pending.remove(key);
    } else {
      _pending[key] = v;
    }
  }

  String? _current(String key) => _pending.containsKey(key) ? _pending[key] : _saved[key];

  ScreenSize _screenFrom(String? Function(String key) read) => ScreenSize(
    int.tryParse(read('hw.lcd.width') ?? '') ?? 1080,
    int.tryParse(read('hw.lcd.height') ?? '') ?? 1920,
    int.tryParse(read('hw.lcd.density') ?? '') ?? 420,
  );

  void _setScreen(ScreenSize s) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() {
      _setKey('hw.lcd.width', '${s.width}');
      _setKey('hw.lcd.height', '${s.height}');
      _setKey('hw.lcd.density', '${s.density}');
      // The device frame is drawn for the profile's original size and won't
      // fit a different one, so hide it while the size differs.
      final original = _screenFrom((k) => _saved[k]);
      _setKey('showDeviceFrame', s.sameAs(original) ? _saved['showDeviceFrame'] : 'no');
    });
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating, width: 420));
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on Exception catch (e) {
      _toast('Failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveHardware({bool restart = false}) => _run(() async {
    final config = _config!;
    for (final e in _pending.entries) {
      config[e.key] = (e.value == null || e.value!.isEmpty) ? null : e.value;
    }
    await avd.writeConfig(config);
    await _load();
    final device = c.runningDeviceFor(avd);
    if (restart && device != null) {
      _toast('Saved. Restarting ${avd.name}…');
      await c.restart(avd, device, _launch);
    } else {
      _toast(device != null ? 'Saved. Restart the emulator to apply.' : 'Saved.');
    }
  });

  Future<void> _saveRaw() => _run(() async {
    await avd.writeConfig(IniFile.parse(_raw.text));
    await _load();
    _toast('config.ini saved.');
  });

  Future<void> _saveLaunch(LaunchOptions next) => _run(() async {
    await avd.writeLaunchOptions(next);
    setState(() => _launch = next);
    _toast('Launch options saved.');
  });

  @override
  Widget build(BuildContext context) {
    if (_loadError != null) {
      return _Empty(icon: Icons.error_outline, title: 'Could not read config.ini', message: _loadError!);
    }
    if (_config == null) return const Center(child: CircularProgressIndicator());

    final theme = Theme.of(context);
    final device = c.runningDeviceFor(avd);
    final starting = c.starting.contains(avd.name);

    return DefaultTabController(
      length: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(avd.name.replaceAll('_', ' '), style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 4),
                      Text(
                        [
                          Avd.describe(_saved),
                          if (device != null) device.serial,
                        ].where((s) => s.isNotEmpty).join(' · '),
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                if (_busy || starting)
                  const Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                if (device == null)
                  FilledButton.icon(
                    onPressed: _busy || starting ? null : () => _run(() => c.launch(avd, _launch)),
                    icon: const Icon(Icons.play_arrow),
                    label: Text(starting ? 'Starting…' : 'Launch'),
                  )
                else ...[
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _run(() => c.stop(device)),
                    icon: const Icon(Icons.stop),
                    label: const Text('Stop'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _run(() => c.restart(avd, device, _launch)),
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Restart'),
                  ),
                ],
              ],
            ),
          ),
          const TabBar(
            tabAlignment: TabAlignment.start,
            isScrollable: true,
            tabs: [
              Tab(text: 'Hardware'),
              Tab(text: 'Launch options'),
              Tab(text: 'config.ini'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _hardwareTab(device != null),
                _LaunchTab(
                  key: ValueKey(_launch),
                  options: _launch,
                  avdName: avd.name,
                  emulatorPath: c.sdk.emulator,
                  onSave: _saveLaunch,
                  onCopied: _toast,
                ),
                _rawTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _hardwareTab(bool running) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _SectionCard(
                title: 'Screen',
                children: [ScreenPicker(value: _screenFrom(_current), onChanged: _setScreen)],
              ),
              for (final section in configSections)
                _SectionCard(
                  title: section.title,
                  children: [
                    for (final o in section.options)
                      _ConfigRow(
                        option: o,
                        value: _value(o),
                        changed: _pending.containsKey(o.key),
                        generation: _generation,
                        onChanged: (v) => _set(o, v),
                      ),
                  ],
                ),
            ],
          ),
        ),
        if (_pending.isNotEmpty)
          _SaveBar(
            message:
                '${_pending.length} unsaved change${_pending.length == 1 ? '' : 's'}'
                '${running ? ' · applies after restart' : ''}',
            onDiscard: () => setState(() {
              _pending.clear();
              _generation++;
            }),
            actions: [
              if (running)
                OutlinedButton(
                  onPressed: _busy ? null : () => _saveHardware(restart: true),
                  child: const Text('Save & restart'),
                ),
              FilledButton(onPressed: _busy ? null : _saveHardware, child: const Text('Save')),
            ],
          ),
      ],
    );
  }

  Widget _rawTab() {
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _raw,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: const TextStyle(fontFamily: 'Menlo', fontFamilyFallback: ['Consolas', 'monospace'], fontSize: 13),
              decoration: InputDecoration(border: const OutlineInputBorder(), helperText: avd.configFile.path),
            ),
          ),
        ),
        _SaveBar(
          message: 'A backup is kept as config.ini.bak (and the very first version as config.ini.orig).',
          onDiscard: () => setState(() => _raw.text = _config.toString()),
          actions: [FilledButton(onPressed: _busy ? null : _saveRaw, child: const Text('Save config.ini'))],
        ),
      ],
    );
  }
}

class _ConfigRow extends StatelessWidget {
  const _ConfigRow({
    required this.option,
    required this.value,
    required this.changed,
    required this.generation,
    required this.onChanged,
  });

  final ConfigOption option;
  final String? value;
  final bool changed;
  final int generation;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = Row(
      children: [
        Flexible(child: Text(option.label)),
        if (changed) ...[const SizedBox(width: 8), Icon(Icons.edit, size: 14, color: theme.colorScheme.primary)],
      ],
    );
    final subtitle = Text('${option.help}\n${option.key}', style: theme.textTheme.bodySmall);

    switch (option.kind) {
      case OptionKind.toggle:
        return SwitchListTile(
          title: title,
          subtitle: subtitle,
          isThreeLine: true,
          value: parseYesNo(value ?? option.defaultValue),
          onChanged: (v) => onChanged(yesNo(v)),
        );
      case OptionKind.choice:
        final current = value ?? option.defaultValue ?? option.choices.keys.first;
        return SettingRow(
          title: title,
          subtitle: subtitle,
          control: ChoiceDropdown(value: current, choices: option.choices, onChanged: onChanged),
        );
      case OptionKind.text:
        return SettingRow(
          title: title,
          subtitle: subtitle,
          control: SizedBox(
            width: 140,
            child: TextFormField(
              key: ValueKey('${option.key}#$generation'),
              initialValue: value ?? '',
              decoration: InputDecoration(
                isDense: true,
                hintText: option.defaultValue,
                border: const OutlineInputBorder(),
              ),
              onChanged: onChanged,
            ),
          ),
        );
    }
  }
}

class _LaunchTab extends StatefulWidget {
  const _LaunchTab({
    super.key,
    required this.options,
    required this.avdName,
    required this.emulatorPath,
    required this.onSave,
    required this.onCopied,
  });

  final LaunchOptions options;
  final String avdName;
  final String emulatorPath;
  final Future<void> Function(LaunchOptions) onSave;
  final void Function(String message) onCopied;

  @override
  State<_LaunchTab> createState() => _LaunchTabState();
}

class _LaunchTabState extends State<_LaunchTab> {
  late LaunchOptions _o = widget.options;
  late final _dns = TextEditingController(text: _o.dnsServers);
  late final _proxy = TextEditingController(text: _o.httpProxy);
  late final _extra = TextEditingController(text: _o.extraArgs);

  @override
  void dispose() {
    _dns.dispose();
    _proxy.dispose();
    _extra.dispose();
    super.dispose();
  }

  bool get _dirty => _o.encode() != widget.options.encode();

  Future<void> _copy(String text, String what) async {
    await Clipboard.setData(ClipboardData(text: text));
    widget.onCopied('$what copied to clipboard.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mono = TextStyle(
      fontFamily: 'Menlo',
      fontFamilyFallback: const ['Consolas', 'monospace'],
      fontSize: 12.5,
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _SectionCard(
                title: 'Network',
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: TextField(
                      controller: _dns,
                      decoration: const InputDecoration(
                        labelText: 'DNS servers',
                        hintText: '192.168.1.1,8.8.8.8',
                        helperText:
                            'Fixes "no internet" in the emulator when your router hands out an IPv6 DNS server '
                            'the emulator can\'t use. Comma separated.',
                        helperMaxLines: 3,
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) => setState(() => _o = _o.copyWith(dnsServers: v)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final preset in const {
                          'Google': '8.8.8.8,8.8.4.4',
                          'Cloudflare': '1.1.1.1,1.0.0.1',
                        }.entries)
                          ActionChip(
                            label: Text(preset.key),
                            onPressed: () => setState(() {
                              _dns.text = preset.value;
                              _o = _o.copyWith(dnsServers: preset.value);
                            }),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: TextField(
                      controller: _proxy,
                      decoration: const InputDecoration(
                        labelText: 'HTTP proxy',
                        hintText: 'http://127.0.0.1:9000',
                        helperText: 'Optional. Routes emulator traffic through a proxy.',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) => setState(() => _o = _o.copyWith(httpProxy: v)),
                    ),
                  ),
                ],
              ),
              _SectionCard(
                title: 'Boot',
                children: [
                  SwitchListTile(
                    title: const Text('Cold boot'),
                    subtitle: const Text('Ignore the saved snapshot this time (-no-snapshot-load).'),
                    value: _o.coldBoot,
                    onChanged: (v) => setState(() => _o = _o.copyWith(coldBoot: v)),
                  ),
                  SwitchListTile(
                    title: const Text("Don't save snapshot on exit"),
                    subtitle: const Text('-no-snapshot-save'),
                    value: _o.noSnapshotSave,
                    onChanged: (v) => setState(() => _o = _o.copyWith(noSnapshotSave: v)),
                  ),
                  SwitchListTile(
                    title: const Text('No audio'),
                    subtitle: const Text('-no-audio. Avoids the emulator grabbing your Bluetooth headset.'),
                    value: _o.noAudio,
                    onChanged: (v) => setState(() => _o = _o.copyWith(noAudio: v)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: TextField(
                      controller: _extra,
                      decoration: const InputDecoration(
                        labelText: 'Extra arguments',
                        hintText: '-gpu host -no-boot-anim',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) => setState(() => _o = _o.copyWith(extraArgs: v)),
                    ),
                  ),
                ],
              ),
              _SectionCard(
                title: 'Use these flags elsewhere',
                children: [
                  ListTile(
                    title: const Text('Terminal command'),
                    subtitle: SelectableText(_o.toShellCommand(widget.emulatorPath, widget.avdName), style: mono),
                    trailing: IconButton(
                      tooltip: 'Copy',
                      icon: const Icon(Icons.copy),
                      onPressed: () => _copy(_o.toShellCommand(widget.emulatorPath, widget.avdName), 'Command'),
                    ),
                  ),
                  ListTile(
                    title: const Text('VS Code (Flutter extension)'),
                    subtitle: Text(
                      'Paste into settings.json so Flutter starts this emulator with the same flags.',
                      style: theme.textTheme.bodySmall,
                    ),
                    trailing: IconButton(
                      tooltip: 'Copy',
                      icon: const Icon(Icons.copy),
                      onPressed: () =>
                          _copy(_o.toVsCodeSetting(widget.emulatorPath, widget.avdName), 'VS Code setting'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_dirty)
          _SaveBar(
            message: 'Unsaved launch options · used by Launch and Restart',
            onDiscard: () => setState(() {
              _o = widget.options;
              _dns.text = _o.dnsServers;
              _proxy.text = _o.httpProxy;
              _extra.text = _o.extraArgs;
            }),
            actions: [FilledButton(onPressed: () => widget.onSave(_o), child: const Text('Save'))],
          ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Text(title, style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary)),
          ),
          Card.outlined(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(children: children),
          ),
        ],
      ),
    );
  }
}

class _SaveBar extends StatelessWidget {
  const _SaveBar({required this.message, required this.onDiscard, required this.actions});

  final String message;
  final VoidCallback onDiscard;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(child: Text(message, style: theme.textTheme.bodyMedium)),
            TextButton(onPressed: onDiscard, child: const Text('Discard')),
            for (final a in actions) ...[const SizedBox(width: 8), a],
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.title, required this.message});

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

/// Exposed for the devices page.
Widget sectionCard({required String title, required List<Widget> children}) =>
    _SectionCard(title: title, children: children);

Widget emptyState({required IconData icon, required String title, required String message}) =>
    _Empty(icon: icon, title: title, message: message);

/// A settings row: label and help on the left, a control on the right that
/// never takes more than half the width.
class SettingRow extends StatelessWidget {
  const SettingRow({super.key, required this.title, required this.subtitle, required this.control});

  final Widget title;
  final Widget subtitle;
  final Widget control;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DefaultTextStyle.merge(style: Theme.of(context).textTheme.bodyLarge, child: title),
                  const SizedBox(height: 2),
                  subtitle,
                ],
              ),
            ),
            const SizedBox(width: 16),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
              child: control,
            ),
          ],
        ),
      ),
    );
  }
}

/// Dropdown over value -> label choices; an unknown current value is shown as-is.
class ChoiceDropdown extends StatelessWidget {
  const ChoiceDropdown({super.key, required this.value, required this.choices, required this.onChanged});

  final String value;
  final Map<String, String> choices;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final all = {...choices, if (!choices.containsKey(value)) value: value};
    return DropdownButton<String>(
      value: value,
      isExpanded: false,
      isDense: true,
      underline: const SizedBox.shrink(),
      items: [
        for (final e in all.entries)
          DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}
