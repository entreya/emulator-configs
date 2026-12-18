import 'dart:math' as math;

/// A screen resolution plus pixel density.
class ScreenSize {
  const ScreenSize(this.width, this.height, this.density, {this.label, this.group});

  final int width;
  final int height;

  /// Dots per inch (Android's `hw.lcd.density` / `wm density`).
  final int density;
  final String? label;
  final String? group;

  bool get isValid =>
      width >= 200 && height >= 200 && width <= 8192 && height <= 8192 && density >= 72 && density <= 960;

  /// Physical diagonal in inches.
  double get diagonalInches => math.sqrt(width * width + height * height) / density;

  /// Size in dp, the unit Flutter's MediaQuery and layout breakpoints use.
  int get widthDp => (width * 160 / density).round();
  int get heightDp => (height * 160 / density).round();

  /// Material window size class of the shorter side's orientation-independent width.
  String get sizeClass {
    final dp = math.min(widthDp, heightDp);
    if (dp < 600) return 'compact';
    if (dp < 840) return 'medium';
    return 'expanded';
  }

  ScreenSize rotated() => ScreenSize(height, width, density, label: label, group: group);

  bool sameAs(ScreenSize other) => width == other.width && height == other.height && density == other.density;

  String get resolution => '$width×$height';

  /// e.g. "2560×1600 · 320 dpi · 9.4″ · 1280×800 dp".
  String describe() => '$resolution · $density dpi · ${diagonalInches.toStringAsFixed(1)}″ · $widthDp×$heightDp dp';

  /// Parses "1080x2400" (also accepts × and spaces).
  static (int, int)? parseResolution(String text) {
    final m = RegExp(r'^\s*(\d+)\s*[x×X*]\s*(\d+)\s*$').firstMatch(text);
    if (m == null) return null;
    return (int.parse(m.group(1)!), int.parse(m.group(2)!));
  }

  @override
  String toString() => '${label ?? resolution} ($width×$height @ $density)';
}

/// Common devices to pick from. Phones are portrait, tablets and desktops
/// landscape, matching how Android Studio's device profiles define them.
const screenPresets = <ScreenSize>[
  ScreenSize(720, 1280, 320, label: 'Small phone', group: 'Phone'),
  ScreenSize(1080, 2400, 420, label: 'Pixel 8', group: 'Phone'),
  ScreenSize(1344, 2992, 480, label: 'Pixel 9 Pro XL', group: 'Phone'),
  ScreenSize(1080, 2424, 420, label: 'Pixel 9 Pro Fold (outer)', group: 'Foldable'),
  ScreenSize(2152, 2076, 390, label: 'Pixel 9 Pro Fold (inner)', group: 'Foldable'),
  ScreenSize(1024, 600, 160, label: '7″ tablet', group: 'Tablet'),
  ScreenSize(1280, 800, 160, label: '10″ tablet', group: 'Tablet'),
  ScreenSize(2560, 1600, 320, label: 'Pixel Tablet', group: 'Tablet'),
  ScreenSize(1920, 1080, 160, label: 'Desktop 1080p', group: 'Desktop'),
  ScreenSize(2560, 1440, 213, label: 'Desktop 1440p', group: 'Desktop'),
];

/// What `adb shell wm size` / `wm density` report for a running device.
class LiveScreen {
  const LiveScreen({required this.physical, this.override});

  final ScreenSize physical;

  /// Set when an override is active.
  final ScreenSize? override;

  ScreenSize get effective => override ?? physical;

  /// Parses the output of `wm size` and `wm density`:
  ///
  ///     Physical size: 2560x1600
  ///     Override size: 1280x800
  ///     Physical density: 320
  ///     Override density: 160
  static LiveScreen? parse(String sizeOut, String densityOut) {
    (int, int)? find(String text, String label) {
      final m = RegExp('$label size:\\s*(\\d+)x(\\d+)').firstMatch(text);
      return m == null ? null : (int.parse(m.group(1)!), int.parse(m.group(2)!));
    }

    int? findDensity(String text, String label) {
      final m = RegExp('$label density:\\s*(\\d+)').firstMatch(text);
      return m == null ? null : int.parse(m.group(1)!);
    }

    final ps = find(sizeOut, 'Physical');
    final pd = findDensity(densityOut, 'Physical');
    if (ps == null || pd == null) return null;
    final os = find(sizeOut, 'Override');
    final od = findDensity(densityOut, 'Override');
    final physical = ScreenSize(ps.$1, ps.$2, pd);
    final override = (os == null && od == null) ? null : ScreenSize(os?.$1 ?? ps.$1, os?.$2 ?? ps.$2, od ?? pd);
    return LiveScreen(physical: physical, override: override);
  }
}
