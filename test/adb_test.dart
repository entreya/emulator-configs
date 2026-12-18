import 'package:emulator_configs/src/adb.dart';
import 'package:emulator_configs/src/screen.dart';
import 'package:emulator_configs/src/sdk.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  final sdk = AndroidSdk(sdkRoot: '/sdk', avdHome: '/avd');

  test('lists devices with AVD names', () async {
    final adb = Adb(
      sdk,
      FakeRunner({
        'devices': 'List of devices attached\nemulator-5554\tdevice\nR58M\tunauthorized\n\n',
        '-s emulator-5554 emu avd name': 'Pixel_API_36\r\nOK\r\n',
      }),
    );
    final list = await adb.devices();
    expect(list.map((d) => d.serial), ['emulator-5554', 'R58M']);
    expect(list.first.avdName, 'Pixel_API_36');
    expect(list.first.title, 'Pixel API 36');
    expect(list.last.isOnline, isFalse);
  });

  DeviceSetting setting(String id) => deviceSettings.firstWhere((s) => s.id == id);

  test('captive portal: unset reads as on, writes 0 for off', () async {
    final runner = FakeRunner({
      '-s e shell settings get global captive_portal_mode': 'null\n',
      '-s e shell settings put global captive_portal_mode 0': '',
    });
    final adb = Adb(sdk, runner);
    final s = setting('captive_portal');
    expect(await s.read(adb, 'e'), 'on');
    await s.write(adb, 'e', 'off');
    expect(runner.calls.last, '-s e shell settings put global captive_portal_mode 0');
  });

  test('private DNS reads hostname mode as the host', () async {
    final adb = Adb(
      sdk,
      FakeRunner({
        '-s e shell settings get global private_dns_mode': 'hostname\n',
        '-s e shell settings get global private_dns_specifier': 'dns.google\n',
      }),
    );
    expect(await setting('private_dns').read(adb, 'e'), 'dns.google');
  });

  test('animations write all three scales', () async {
    final runner = FakeRunner({
      for (final k in ['window_animation_scale', 'transition_animation_scale', 'animator_duration_scale'])
        '-s e shell settings put global $k 0': '',
    });
    await setting('animations').write(Adb(sdk, runner), 'e', '0');
    expect(runner.calls, hasLength(3));
  });

  test('a failed settings put surfaces as an error', () async {
    final adb = Adb(sdk, FakeRunner({}));
    expect(() => setting('show_touches').write(adb, 'e', 'on'), throwsException);
  });

  test('screen override sends wm size and density', () async {
    final runner = FakeRunner({
      '-s e shell wm size 1280x800': '',
      '-s e shell wm density 160': '',
      '-s e shell wm size': 'Physical size: 2560x1600\nOverride size: 1280x800\n',
      '-s e shell wm density': 'Physical density: 320\nOverride density: 160\n',
    });
    final adb = Adb(sdk, runner);
    await adb.overrideScreen('e', const ScreenSize(1280, 800, 160));
    expect(runner.calls, ['-s e shell wm size 1280x800', '-s e shell wm density 160']);
    final live = await adb.readScreen('e');
    expect(live!.override!.sameAs(const ScreenSize(1280, 800, 160)), isTrue);
  });
}
