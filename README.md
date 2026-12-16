# Emulator Configs

A small desktop app (Flutter, macOS / Windows / Linux) for fixing and tuning Android emulators without hand-editing `config.ini` or memorising `adb` commands.

## What it does

### Emulators tab: hardware config (`config.ini`)

Pick an AVD and change its hardware with switches and dropdowns:

| Setting | Key | Why you'd change it |
|---|---|---|
| Use computer keyboard | `hw.keyboard` | Type into the emulator with your real keyboard |
| GPU acceleration / graphics mode | `hw.gpu.enabled`, `hw.gpu.mode` | Fix a slow UI or "System UI isn't responding" |
| RAM, CPU cores, app heap | `hw.ramSize`, `hw.cpu.ncore`, `vm.heapSize` | More headroom for modern Android |
| Always cold boot | `fastboot.forceColdBoot` | Skip snapshots |
| Storage, SD card | `disk.dataPartition.size`, `sdcard.size` | More space |
| Cameras, mic, speaker | `hw.camera.*`, `hw.audio*` | Webcam passthrough, silence |
| Device frame | `showDeviceFrame` | Hide the bezel |

Anything else can be edited in the raw **config.ini** tab. Every save keeps `config.ini.bak`, and the very first original is kept as `config.ini.orig`. If the emulator is running, **Save & restart** applies the change right away.

### Launch options

Flags passed when the app starts the emulator, saved per AVD in `emulator-configs.json` next to its `config.ini`:

- **DNS servers** (`-dns-server`): fixes "no internet" / "check your connection" inside the emulator when your router hands out an IPv6 DNS server the emulator can't use.
- HTTP proxy, cold boot, don't save snapshot, no audio, extra arguments.
- **Copy terminal command** or **copy VS Code setting** (`dart.flutterCustomEmulators`), so Flutter in VS Code starts the emulator with the same flags.

### Running tab: live device settings (via `adb`)

Applied instantly to a running emulator or USB-connected phone:

- Internet check (`captive_portal_mode`): stop Wi-Fi showing "no internet" behind corporate proxies
- Private DNS: off / automatic / dns.google / Cloudflare
- Animation speed (off for faster UI tests), dark theme, font size
- Show taps, pointer location, layout bounds
- Stay awake, on-screen keyboard while a physical keyboard is connected

## Install

Download the build for your OS from [Releases](https://github.com/entreya/emulator-configs/releases), or build it yourself:

```bash
flutter build macos     # or: flutter build windows / flutter build linux
```

The macOS app is not sandboxed: it needs to read `~/.android` and run `adb`/`emulator` from your Android SDK.

The SDK is found via `ANDROID_HOME` / `ANDROID_SDK_ROOT`, falling back to the default location (`~/Library/Android/sdk`, `~/Android/Sdk`, or `%LOCALAPPDATA%\Android\Sdk`). AVDs are read from `ANDROID_AVD_HOME` or `~/.android/avd`.

## Develop

```bash
flutter pub get
flutter test
flutter run -d macos
```

Code layout:

- `lib/src/ini_file.dart`: order- and comment-preserving `config.ini` reader/writer
- `lib/src/config_catalog.dart`: the editable hardware keys and their labels
- `lib/src/launch_options.dart`: emulator flags, terminal command, VS Code snippet
- `lib/src/adb.dart`: device listing and the live device settings
- `lib/src/ui/`: the screens

## License

MIT. See [LICENSE](LICENSE).
