import 'dart:async';

import 'package:flutter/foundation.dart';

import 'adb.dart';
import 'avd.dart';
import 'launch_options.dart';
import 'sdk.dart';

/// Holds the list of AVDs and running devices, and starts/stops emulators.
class AppController extends ChangeNotifier {
  AppController({required this.sdk, CommandRunner runner = const SystemCommandRunner()})
    : _runner = runner,
      adb = Adb(sdk, runner);

  final AndroidSdk sdk;
  final Adb adb;
  final CommandRunner _runner;

  List<Avd> avds = [];
  List<Device> devices = [];
  bool loading = true;
  String? error;

  /// AVDs that were launched but haven't shown up in `adb devices` yet.
  final Set<String> starting = {};

  Timer? _poll;

  Future<void> start() async {
    await refresh();
    _poll = Timer.periodic(const Duration(seconds: 4), (_) => refreshDevices());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    loading = true;
    notifyListeners();
    try {
      avds = await listAvds(sdk.avdHome);
      error = sdk.isValid ? null : 'Android SDK not found at "${sdk.sdkRoot}". Set ANDROID_HOME or install the SDK.';
    } on Exception catch (e) {
      error = 'Could not read ${sdk.avdHome}: $e';
    }
    await refreshDevices(notify: false);
    loading = false;
    notifyListeners();
  }

  Future<void> refreshDevices({bool notify = true}) async {
    final next = await adb.devices();
    starting.removeWhere((name) => next.any((d) => d.avdName == name));
    final changed =
        next.length != devices.length ||
        Iterable.generate(next.length).any(
          (i) =>
              next[i].serial != devices[i].serial ||
              next[i].state != devices[i].state ||
              next[i].avdName != devices[i].avdName,
        );
    devices = next;
    if (notify && changed) notifyListeners();
  }

  Device? runningDeviceFor(Avd avd) {
    for (final d in devices) {
      if (d.avdName == avd.name) return d;
    }
    return null;
  }

  Future<void> launch(Avd avd, LaunchOptions options) async {
    starting.add(avd.name);
    notifyListeners();
    await _runner.startDetached(sdk.emulator, options.toArgs(avd.name));
  }

  /// Stops the emulator and waits (up to ~30 s) for it to disappear.
  Future<void> stop(Device device) async {
    await adb.killEmulator(device.serial);
    for (var i = 0; i < 30; i++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      await refreshDevices(notify: false);
      if (!devices.any((d) => d.serial == device.serial)) break;
    }
    // The emulator keeps a lock on the AVD for a moment after exiting.
    await Future<void>.delayed(const Duration(seconds: 2));
    notifyListeners();
  }

  Future<void> restart(Avd avd, Device device, LaunchOptions options) async {
    await stop(device);
    await launch(avd, options);
  }
}
