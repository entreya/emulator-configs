import 'package:emulator_configs/src/ini_file.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sample = '# comment\nAvdId=Pixel\nhw.keyboard = no\n\nhw.ramSize=2048\n';

  test('round-trips untouched files exactly', () {
    expect(IniFile.parse(sample).toString(), sample);
  });

  test('reads values', () {
    final ini = IniFile.parse(sample);
    expect(ini['hw.keyboard'], 'no');
    expect(ini['hw.ramSize'], '2048');
    expect(ini['missing'], isNull);
    expect(ini.keys, ['AvdId', 'hw.keyboard', 'hw.ramSize']);
  });

  test('updates in place, keeping spacing and order', () {
    final ini = IniFile.parse(sample)
      ..['hw.keyboard'] = 'yes'
      ..['hw.ramSize'] = '4096';
    expect(ini.toString(), '# comment\nAvdId=Pixel\nhw.keyboard = yes\n\nhw.ramSize=4096\n');
  });

  test('appends new keys and removes null ones', () {
    final ini = IniFile.parse(sample)
      ..['hw.gpu.enabled'] = 'yes'
      ..['AvdId'] = null;
    expect(ini.toString(), '# comment\nhw.keyboard = no\n\nhw.ramSize=2048\nhw.gpu.enabled=yes\n');
  });

  test('collapses duplicate keys on write', () {
    final ini = IniFile.parse('a=1\nb=2\na=3\n');
    expect(ini['a'], '3');
    ini['a'] = '9';
    expect(ini.toString(), 'a=9\nb=2\n');
  });

  test('handles CRLF and missing trailing newline', () {
    final ini = IniFile.parse('a=1\r\nb=2');
    expect(ini.toMap(), {'a': '1', 'b': '2'});
    expect(ini.toString(), 'a=1\nb=2\n');
  });
}
