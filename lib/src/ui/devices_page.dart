import 'package:material_ui/material_ui.dart';

import '../adb.dart';
import '../app_controller.dart';
import 'avd_page.dart';

/// Settings that change a running emulator immediately, over adb.
class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final online = c.devices.where((d) => d.isOnline).toList();
    if (online.isEmpty) {
      return emptyState(
        icon: Icons.developer_mode,
        title: 'Nothing running',
        message:
            'Launch an emulator (or plug in a phone with USB debugging on).\n'
            'Its live settings show up here.',
      );
    }
    final device = online.firstWhere((d) => d.serial == _selected, orElse: () => online.first);
    return Row(
      children: [
        SizedBox(
          width: 260,
          child: ListView(
            padding: const EdgeInsets.all(8),
            children: [
              for (final d in online)
                ListTile(
                  selected: d.serial == device.serial,
                  selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  leading: Icon(d.isEmulator ? Icons.phone_android : Icons.usb),
                  title: Text(d.title),
                  subtitle: Text(d.serial),
                  onTap: () => setState(() => _selected = d.serial),
                ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: _DeviceSettings(key: ValueKey(device.serial), adb: c.adb, device: device),
        ),
      ],
    );
  }
}

class _DeviceSettings extends StatefulWidget {
  const _DeviceSettings({super.key, required this.adb, required this.device});

  final Adb adb;
  final Device device;

  @override
  State<_DeviceSettings> createState() => _DeviceSettingsState();
}

class _DeviceSettingsState extends State<_DeviceSettings> {
  final Map<String, String?> _values = {};
  final Set<String> _busy = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      for (final s in deviceSettings) s.read(widget.adb, widget.device.serial).catchError((Object _) => null),
    ]);
    if (!mounted) return;
    setState(() {
      for (var i = 0; i < deviceSettings.length; i++) {
        _values[deviceSettings[i].id] = results[i];
      }
      _loading = false;
    });
  }

  Future<void> _apply(DeviceSetting s, String value) async {
    final previous = _values[s.id];
    setState(() {
      _values[s.id] = value;
      _busy.add(s.id);
    });
    try {
      await s.write(widget.adb, widget.device.serial, value);
      final confirmed = await s.read(widget.adb, widget.device.serial);
      if (mounted) setState(() => _values[s.id] = confirmed);
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() => _values[s.id] = previous);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${s.label}: $e'), behavior: SnackBarBehavior.floating));
    } finally {
      if (mounted) setState(() => _busy.remove(s.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.device.title, style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      'Changes apply instantly and survive restarts (not "Wipe data").',
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Re-read from device',
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.sync),
              ),
            ],
          ),
        ),
        if (_loading) const LinearProgressIndicator(),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              sectionCard(title: 'Device settings', children: [for (final s in deviceSettings) _row(s)]),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(DeviceSetting s) {
    final theme = Theme.of(context);
    final value = _values[s.id];
    final busy = _busy.contains(s.id) || _loading;
    final subtitle = Text(s.help, style: theme.textTheme.bodySmall);

    if (s.isToggle) {
      return SwitchListTile(
        title: Text(s.label),
        subtitle: subtitle,
        value: value == 'on',
        onChanged: busy ? null : (v) => _apply(s, v ? 'on' : 'off'),
      );
    }
    return SettingRow(
      title: Text(s.label),
      subtitle: subtitle,
      control: ChoiceDropdown(
        value: value ?? s.choices.keys.first,
        choices: s.choices,
        onChanged: busy ? null : (v) => v == null ? null : _apply(s, v),
      ),
    );
  }
}
