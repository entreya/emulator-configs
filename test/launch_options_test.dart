import 'package:emulator_configs/src/launch_options.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('builds emulator args', () {
    const o = LaunchOptions(
      dnsServers: ' 192.168.31.1 , 8.8.8.8 ,',
      coldBoot: true,
      noAudio: true,
      extraArgs: '-gpu  host',
    );
    expect(o.toArgs('Pixel_API_36'), [
      '-avd',
      'Pixel_API_36',
      '-dns-server',
      '192.168.31.1,8.8.8.8',
      '-no-snapshot-load',
      '-no-audio',
      '-gpu',
      'host',
    ]);
  });

  test('defaults to just the AVD name', () {
    expect(const LaunchOptions().toArgs('X'), ['-avd', 'X']);
  });

  test('JSON round-trip never persists wipe-data', () {
    const o = LaunchOptions(dnsServers: '8.8.8.8', httpProxy: 'http://p:1', wipeData: true);
    final back = LaunchOptions.decode(o.encode());
    expect(back.dnsServers, '8.8.8.8');
    expect(back.httpProxy, 'http://p:1');
    expect(back.wipeData, isFalse);
  });

  test('bad JSON falls back to defaults', () {
    expect(LaunchOptions.decode('{nope').toArgs('X'), ['-avd', 'X']);
  });

  test('shell command quotes paths with spaces', () {
    const o = LaunchOptions(dnsServers: '8.8.8.8');
    expect(
      o.toShellCommand('/Users/me/My SDK/emulator', 'P'),
      "'/Users/me/My SDK/emulator' -avd P -dns-server 8.8.8.8",
    );
  });

  test('VS Code setting contains executable and args', () {
    final s = const LaunchOptions(dnsServers: '8.8.8.8').toVsCodeSetting('/sdk/emulator/emulator', 'Pixel_API_36');
    expect(s, startsWith('"dart.flutterCustomEmulators": ['));
    expect(s, contains('"id": "Pixel_API_36"'));
    expect(s, contains('"-dns-server"'));
  });
}
