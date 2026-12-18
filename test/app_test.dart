import 'dart:io';

import 'package:emulator_configs/main.dart';
import 'package:emulator_configs/src/app_controller.dart';
import 'package:emulator_configs/src/avd.dart';
import 'package:emulator_configs/src/sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

/// Lets real file I/O finish (it doesn't run on the test's fake clock).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  late Directory home;

  setUp(() {
    home = Directory.systemTemp.createTempSync('avd_test');
    final avdDir = Directory('${home.path}/Pixel_API_36.avd')..createSync();
    File('${home.path}/Pixel_API_36.ini').writeAsStringSync('avd.ini.encoding=UTF-8\npath=${avdDir.path}\n');
    File('${avdDir.path}/config.ini').writeAsStringSync(
      'image.sysdir.1=system-images/android-36/google_apis/arm64-v8a/\n'
      'tag.display=Google APIs\nabi.type=arm64-v8a\nhw.keyboard=no\nhw.ramSize=2048\n',
    );
  });

  tearDown(() => home.deleteSync(recursive: true));

  test('lists AVDs from pointer files', () async {
    final avds = await listAvds(home.path);
    expect(avds.single.name, 'Pixel_API_36');
    expect(Avd.describe((await avds.single.readConfig()).toMap()), 'API 36 · Google APIs · arm64-v8a');
  });

  testWidgets('shows the AVD, edits a setting and saves with a backup', (tester) async {
    final runner = FakeRunner({'devices': 'List of devices attached\n\n'});
    final controller = AppController(
      sdk: AndroidSdk(sdkRoot: '/sdk', avdHome: home.path),
      runner: runner,
    );

    tester.view.physicalSize = const Size(1280, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.runAsync(controller.refresh);
    await tester.pumpWidget(EmulatorConfigsApp(controller: controller));
    await settle(tester);

    expect(find.text('Pixel API 36'), findsWidgets);
    expect(find.text('API 36 · Google APIs · arm64-v8a'), findsOneWidget);

    await tester.tap(find.text('Use computer keyboard'));
    await tester.pump();
    expect(find.text('1 unsaved change'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await settle(tester);

    final config = File('${home.path}/Pixel_API_36.avd/config.ini').readAsStringSync();
    expect(config, contains('hw.keyboard=yes'));
    expect(File('${home.path}/Pixel_API_36.avd/config.ini.orig').readAsStringSync(), contains('hw.keyboard=no'));

    // Pick a preset screen size: width, height and density change, and the
    // device frame is turned off because it no longer fits.
    await tester.tap(find.text('Pixel Tablet'));
    await tester.pump();
    expect(find.text('2560×1600 · 320 dpi · 9.4″ · 1280×800 dp'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await settle(tester);
    final resized = File('${home.path}/Pixel_API_36.avd/config.ini').readAsStringSync();
    expect(resized, contains('hw.lcd.width=2560'));
    expect(resized, contains('hw.lcd.height=1600'));
    expect(resized, contains('hw.lcd.density=320'));
    expect(resized, contains('showDeviceFrame=no'));

    await tester.tap(find.text('Launch'));
    await tester.pump();
    expect(runner.detached.single, ['-avd', 'Pixel_API_36']);
    controller.dispose();
  });
}
