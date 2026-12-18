import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../screen.dart';

/// Pick a screen size from presets, or type a custom resolution and density.
class ScreenPicker extends StatefulWidget {
  const ScreenPicker({super.key, required this.value, required this.onChanged, this.enabled = true});

  final ScreenSize value;
  final ValueChanged<ScreenSize> onChanged;
  final bool enabled;

  @override
  State<ScreenPicker> createState() => _ScreenPickerState();
}

class _ScreenPickerState extends State<ScreenPicker> {
  late final _width = TextEditingController(text: '${widget.value.width}');
  late final _height = TextEditingController(text: '${widget.value.height}');
  late final _density = TextEditingController(text: '${widget.value.density}');
  String? _error;

  @override
  void didUpdateWidget(ScreenPicker old) {
    super.didUpdateWidget(old);
    // Keep the custom fields in sync when a preset (or discard) changes the value.
    // Only when the value really changed, so a half-typed number isn't wiped
    // by an unrelated rebuild.
    if (old.value.sameAs(widget.value)) return;
    final typed = _typed();
    if (typed == null || !typed.sameAs(widget.value)) {
      _width.text = '${widget.value.width}';
      _height.text = '${widget.value.height}';
      _density.text = '${widget.value.density}';
      _error = null;
    }
  }

  @override
  void dispose() {
    _width.dispose();
    _height.dispose();
    _density.dispose();
    super.dispose();
  }

  ScreenSize? _typed() {
    final w = int.tryParse(_width.text);
    final h = int.tryParse(_height.text);
    final d = int.tryParse(_density.text);
    if (w == null || h == null || d == null) return null;
    return ScreenSize(w, h, d);
  }

  void _onTyped() {
    final s = _typed();
    if (s == null || !s.isValid) {
      setState(() => _error = 'Width/height 200–8192 px, density 72–960 dpi.');
      return;
    }
    setState(() => _error = null);
    if (!s.sameAs(widget.value)) widget.onChanged(s);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final v = widget.value;
    final groups = <String, List<ScreenSize>>{};
    for (final p in screenPresets) {
      groups.putIfAbsent(p.group ?? 'Other', () => []).add(p);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(v.describe(), style: theme.textTheme.titleSmall)),
              Chip(
                label: Text(v.sizeClass),
                visualDensity: VisualDensity.compact,
                avatar: Icon(switch (v.sizeClass) {
                  'compact' => Icons.smartphone,
                  'medium' => Icons.tablet_android,
                  _ => Icons.laptop,
                }, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final g in groups.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 76,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(g.key, style: theme.textTheme.labelMedium),
                    ),
                  ),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final p in g.value)
                          Tooltip(
                            message: p.describe(),
                            child: ChoiceChip(
                              label: Text(p.label!),
                              selected: p.sameAs(v) || p.rotated().sameAs(v),
                              onSelected: widget.enabled ? (_) => widget.onChanged(p) : null,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 76,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text('Custom', style: theme.textTheme.labelMedium),
                ),
              ),
              _NumberField(controller: _width, label: 'Width px', enabled: widget.enabled, onChanged: _onTyped),
              const Padding(padding: EdgeInsets.fromLTRB(6, 12, 6, 0), child: Text('×')),
              _NumberField(controller: _height, label: 'Height px', enabled: widget.enabled, onChanged: _onTyped),
              const SizedBox(width: 12),
              _NumberField(controller: _density, label: 'Density dpi', enabled: widget.enabled, onChanged: _onTyped),
              const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: IconButton(
                  tooltip: 'Rotate (swap width and height)',
                  onPressed: widget.enabled ? () => widget.onChanged(v.rotated()) : null,
                  icon: const Icon(Icons.screen_rotation),
                ),
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(left: 76, top: 4),
              child: Text(_error!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
            ),
        ],
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({required this.controller, required this.label, required this.enabled, required this.onChanged});

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 104,
      child: TextField(
        controller: controller,
        enabled: enabled,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
        decoration: InputDecoration(labelText: label, isDense: true, border: const OutlineInputBorder()),
        onChanged: (_) => onChanged(),
      ),
    );
  }
}
