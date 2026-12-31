<p align="center">
  <img src="assets/images/logo.webp" alt="NitroTorrent logo" width="104">
</p>

<h1 align="center">NitroTorrent</h1>

<p align="center">
  <strong>A calm, focused Windows desktop torrent downloader.</strong><br>
  Magnet links, .torrent files, file selection and a local-first libtorrent engine.
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-2A5CE0.svg" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/platform-Windows%2010%2B-0078D4.svg" alt="Platform: Windows 10+">
  <img src="https://img.shields.io/badge/Flutter-3.47.9-02569B.svg?logo=flutter&logoColor=white" alt="Flutter 3.47.9">
  <a href="https://github.com/dylan-barker/NitroTorrent/actions/workflows/ci.yml"><img src="https://github.com/dylan-barker/NitroTorrent/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
</p>

<p align="center">
  <img src="docs/screenshots/downloads-dark.webp" alt="NitroTorrent downloads dashboard in dark mode" width="920">
</p>

NitroTorrent is a modern Windows torrent client built with Flutter, Material 3,
Riverpod and GoRouter. The torrent engine is provided by
[`libtorrent_dart`](https://pub.dev/packages/libtorrent_dart), wrapped behind a
small app-owned interface so the UI stays independent of native types.

The interface uses frosted glass panels over a soft ambient backdrop, with
matching light and dark themes.

There is no account, no advertising and no app telemetry. Settings, torrent
sessions and downloaded files stay on your computer.

## Download

Get the latest Windows 10+ x64 installer from the
[Releases page](https://github.com/dylan-barker/NitroTorrent/releases/latest).
The per-user installer does not require administrator rights.

## Features

- Add torrents with a magnet link or a `.torrent` file, with inline validation
  and duplicate/error handling. Drop one or more `.torrent` files anywhere in
  the window to add them.
- File selection before download:
  - Multi-file `.torrent` files open a picker before anything downloads.
  - Magnet links open the picker while metadata is fetched; you can cancel or
    choose every file.
  - Single-file `.torrent` files are applied directly.
  - Select all / Select none, file sizes and the total selected size are shown.
    Zero selected files cannot be confirmed.
- A live downloads dashboard with total download/upload speed, active and
  completed counts, filtering and sorting. Each row has quick pause/resume and
  an actions menu.
- Torrent details with an overview, editable file selection, tracker/peer
  counts and pause, resume, recheck and remove controls. Changing file checkboxes
  applies the selection live; a paused torrent stays paused.
- Safe removal with explicit keep-files and delete-files choices. Deleting files
  requires confirmation. Cancelling a pending add does not keep a session entry,
  and libtorrent part files are cleaned up even when downloaded files are kept.
- Completed downloads stop at 100% and stay marked Completed. NitroTorrent
  pauses them automatically instead of seeding and shows one completion toast.
- Torrents, original save folders, pause state and file selections are restored
  on the next launch.
- Light, dark and system themes with a liquid-glass interface, responsive
  navigation for narrow and wide windows, screen-reader labels, keyboard-friendly
  Material controls and reduced-motion support.

## Screenshots

| Downloads in light theme | Torrent details |
| --- | --- |
| <img src="docs/screenshots/downloads-light.webp" alt="NitroTorrent downloads dashboard in light mode" width="100%"> | <img src="docs/screenshots/torrent-details-dark.webp" alt="NitroTorrent torrent details screen" width="100%"> |

<p align="center"><sub>Screenshots use fictional demo names and transfer data. More media is in <a href="docs/screenshots">docs/screenshots</a>.</sub></p>

## Platform support

| Platform | Status |
| --- | --- |
| Windows 10+ (x64) | Supported and verified with analyzer, unit/widget tests and release builds |
| macOS, Linux, mobile, web | Not supported; NitroTorrent is a Windows desktop app |

## Requirements

- Flutter 3.47.9 stable / Dart 3.13.7 (the engine package requires at least
  Flutter 3.38)
- Windows: Visual Studio with the **Desktop development with C++** workload

`libtorrent_dart` supplies the native libtorrent library for Windows x64
through Dart's native-assets build hook.

## Getting started

```powershell
flutter pub get
flutter run -d windows
```

Useful commands:

```powershell
flutter analyze
flutter test
flutter build windows --release
```

## Build the Windows installer

Build a per-user Windows installer with Inno Setup 6:

```powershell
winget install -e --id JRSoftware.InnoSetup
.\tool\build_windows_installer.cmd
```

The generated `build\installer\NitroTorrent-Setup.exe` installs the app under
`%LOCALAPPDATA%\Programs\NitroTorrent`, adds a Start Menu shortcut, offers an
optional desktop shortcut and registers an uninstaller.

The script runs `flutter build windows --release` first. Pass `-SkipBuild` to
package an existing release build.

If PowerShell blocks `.ps1` scripts, the `.cmd` wrapper runs it with
`-ExecutionPolicy Bypass`.

## Testing

Unit and widget tests use fake engine probes and adapters, so they do not load
native code. The integration tests use the real `libtorrent_dart` engine on
Windows:

```powershell
flutter test integration_test/engine_probe_test.dart -d windows
flutter test integration_test/engine_adapter_test.dart -d windows
flutter test integration_test/downloads_test.dart -d windows
flutter test integration_test/torrent_controls_test.dart -d windows
flutter test integration_test/session_restore_test.dart -d windows
```

`engine_probe_test.dart` exercises onboarding, Settings and engine diagnostics
through the full app. The other tests cover the adapter lifecycle, live torrent
state, controls, file priorities, safe removal, part-file cleanup and session
restoration. They use workspace scratch folders and in-memory preferences where
possible.

## Project layout

```text
.github/workflows/ci.yml    # Format, analyze and unit/widget test check
lib/
  main.dart                 # Loads preferences and starts the app
  app/                      # App root, router, preferences and folder guard
  core/                     # Theme tokens, shared widgets and formatters
  data/
    persistence/            # Preferences and remembered torrent session
    platform/               # Folder picker/validation and .torrent picker
    torrent_engine/         # Engine interface, adapter, probe and input checks
  features/
    shell/                  # Adaptive navigation shell and window drop target
    downloads/              # Downloads, details, add flow and file picker
    onboarding/             # First-run setup and folder recovery
    settings/               # Preferences and engine diagnostics
assets/images/              # NitroTorrent logo mark
docs/screenshots/           # README and website media
test/                       # Unit and widget tests
integration_test/           # Real-engine Windows tests
windows/                    # Windows runner and icons
```

## Engine notes and limitations

- The engine exposes tracker URLs and peer details, but the current details
  screen shows counts only.
- `libtorrent_dart` can apply file priorities and read them back, but
  NitroTorrent keeps the selection in app state and persists it in the saved
  torrent session. Restored selections are applied as soon as metadata is
  available. The engine resumes a torrent when priorities change, so the app
  pauses it again when it was paused before.
- There is no automatic queueing policy. Completed torrents are paused at 100%
  and never seed.
- ETA is omitted because the app snapshot has no engine-supplied ETA field.
- Restored torrents are re-added from the saved magnet URI or an app-owned
  `.torrent` copy and verified by the engine. Fast-resume data is not wired, so
  large existing files may be rechecked after a restart.
- Only global speed limits are exposed in Settings. Listen port, connection
  limits, DHT/UPnP/IPv6/encryption switches and similar package settings are not
  surfaced.
- Background execution, tray integration and system notifications are not
  implemented; transfers require the app to stay open.

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for
the local setup, checks and pull-request expectations. Please report security
issues privately as described in [SECURITY.md](SECURITY.md).

## License

NitroTorrent is released under the [MIT License](LICENSE).

The bundled native torrent engine is provided by
[`libtorrent_dart`](https://pub.dev/packages/libtorrent_dart), which is
licensed BSD-3-Clause. Review the upstream notices when distributing binaries.
