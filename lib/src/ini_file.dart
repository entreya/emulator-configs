/// A `key=value` file (like an AVD's `config.ini`) that keeps the original
/// line order, comments and blank lines when values are changed.
class IniFile {
  IniFile.parse(String text) {
    for (final raw in text.split(RegExp(r'\r?\n'))) {
      _lines.add(_Line.parse(raw));
    }
    // A trailing newline produces one empty last line; drop it so that
    // serialising adds exactly one newline back.
    if (_lines.isNotEmpty && _lines.last.raw.isEmpty && _lines.last.key == null) {
      _lines.removeLast();
    }
  }

  final List<_Line> _lines = [];

  /// Keys in file order.
  Iterable<String> get keys => _lines.where((l) => l.key != null).map((l) => l.key!);

  Map<String, String> toMap() => {
    for (final l in _lines)
      if (l.key != null) l.key!: l.value!,
  };

  String? operator [](String key) {
    for (final l in _lines.reversed) {
      if (l.key == key) return l.value;
    }
    return null;
  }

  /// Sets [key] to [value], updating it in place, or appending it.
  /// A `null` value removes the key.
  void operator []=(String key, String? value) {
    if (value == null) {
      _lines.removeWhere((l) => l.key == key);
      return;
    }
    final existing = _lines.where((l) => l.key == key).toList();
    if (existing.isEmpty) {
      _lines.add(_Line.entry(key, value));
      return;
    }
    // Keep the first occurrence, drop duplicates.
    existing.first.setValue(value);
    for (final dup in existing.skip(1)) {
      _lines.remove(dup);
    }
  }

  @override
  String toString() => '${_lines.map((l) => l.raw).join('\n')}\n';
}

class _Line {
  _Line._(this.raw, this.key, this.value, this._separator);

  factory _Line.parse(String raw) {
    final trimmed = raw.trimLeft();
    if (trimmed.isEmpty || trimmed.startsWith('#') || trimmed.startsWith(';')) {
      return _Line._(raw, null, null, '=');
    }
    // Remember the spacing around '=' ("key = value" vs "key=value").
    final m = RegExp(r'^\s*([^=]*?)(\s*=\s*)(.*?)\s*$').firstMatch(raw);
    if (m == null || m.group(1)!.isEmpty) return _Line._(raw, null, null, '=');
    return _Line._(raw, m.group(1), m.group(3), m.group(2)!);
  }

  factory _Line.entry(String key, String value) => _Line._('$key=$value', key, value, '=');

  String raw;
  final String? key;
  String? value;
  final String _separator;

  void setValue(String v) {
    value = v;
    raw = '$key$_separator$v';
  }
}
