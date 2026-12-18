import 'package:emulator_configs/src/screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('derives inches, dp and size class', () {
    const tablet = ScreenSize(2560, 1600, 320);
    expect(tablet.diagonalInches, closeTo(9.43, 0.01));
    expect((tablet.widthDp, tablet.heightDp), (1280, 800));
    expect(tablet.sizeClass, 'medium');
    expect(const ScreenSize(1080, 2400, 420).sizeClass, 'compact');
    expect(const ScreenSize(1920, 1080, 160).sizeClass, 'expanded');
    expect(tablet.describe(), '2560×1600 · 320 dpi · 9.4″ · 1280×800 dp');
  });

  test('validates ranges and rotates', () {
    expect(const ScreenSize(100, 1600, 320).isValid, isFalse);
    expect(const ScreenSize(1080, 2400, 20).isValid, isFalse);
    expect(const ScreenSize(1080, 2400, 420).rotated().sameAs(const ScreenSize(2400, 1080, 420)), isTrue);
  });

  test('parses resolutions', () {
    expect(ScreenSize.parseResolution('1080x2400'), (1080, 2400));
    expect(ScreenSize.parseResolution(' 1280 × 800 '), (1280, 800));
    expect(ScreenSize.parseResolution('big'), isNull);
  });

  test('every preset is valid and unique', () {
    for (final p in screenPresets) {
      expect(p.isValid, isTrue, reason: p.label);
    }
    expect(screenPresets.map((p) => p.label).toSet(), hasLength(screenPresets.length));
  });

  test('parses wm output without and with override', () {
    final plain = LiveScreen.parse('Physical size: 2560x1600\n', 'Physical density: 320\n')!;
    expect(plain.override, isNull);
    expect(plain.effective.sameAs(const ScreenSize(2560, 1600, 320)), isTrue);

    final over = LiveScreen.parse(
      'Physical size: 2560x1600\nOverride size: 1280x800\n',
      'Physical density: 320\nOverride density: 160\n',
    )!;
    expect(over.effective.sameAs(const ScreenSize(1280, 800, 160)), isTrue);

    final densityOnly = LiveScreen.parse(
      'Physical size: 1080x2400\n',
      'Physical density: 420\nOverride density: 300\n',
    )!;
    expect(densityOnly.effective.sameAs(const ScreenSize(1080, 2400, 300)), isTrue);

    expect(LiveScreen.parse('error', ''), isNull);
  });
}
