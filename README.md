# NitroTorrent

<p align="center">
  <img src="assets/images/logo.webp" alt="NitroTorrent logo" width="120">
</p>

NitroTorrent is a modern, minimalistic desktop torrent downloader built with
Flutter. It uses Material 3, Riverpod, GoRouter, and the `melon_libtorrent`
package (libtorrent 2.1 bindings) for its native torrent engine. The engine is
wrapped behind a small app-owned interface so the UI stays independent of
native types.

## Features

- First-run onboarding for download folder, optional global speed limits and
  appearance. Every choice remains editable in Settings.
- Add torrents with a magnet link or a `.torrent` file, with inline validation
  and duplicate/error handling.
- Live Downloads list with status, progress, size, transfer speeds, filtering
  and sorting.
- Torrent details with overview, file list, tracker/peer counts and
  pause, resume, recheck and remove controls.
- Safe removal: keep files and delete files are explicit choices, and deleting
  files requires a second confirmation.
- Added torrents are remembered and restored on launch with their original
  save folder and pause state.
- Light, dark and system themes, responsive navigation for narrow and wide
  windows, screen-reader labels, keyboard-friendly Material controls and
  reduced-motion support.

## Platform support

| Platform | Status |
| --- | --- |
| Windows 10+ (x64) | Supported and verified: analyzer, unit/widget tests and release build pass |
| macOS 10.15+ (arm64 / x86_64) | Configured with sandbox entitlements; not built or tested in this repository's development environment |
| Linux (x64) | Configured; not built or tested in this repository's development environment |
| Android, iOS, web | Not supported; the engine package is desktop-only |

Only capabilities that have been implemented and verified should be advertised
in the UI or release notes.

## Requirements

- Flutter 3.47.9 stable / Dart 3.13.7 (the engine package requires at least
  Flutter 3.38)
- Windows: Visual Studio with the Desktop development with C++ workload
- macOS: Xcode command line tools (plus CMake, Ninja and Boost if building the
  engine from source)
- Linux: a C/C++ toolchain, CMake 3.24+, Ninja, Perl and curl if building the
  engine from source

`melon_libtorrent` downloads a SHA-256-verified prebuilt native library during
the build for Windows x64, macOS arm64/x86_64 and Linux x64.

The macOS runner requests `com.apple.security.network.client`,
`com.apple.security.network.server` and
`com.apple.security.files.downloads.read-write` in both its debug and release
entitlements, so the engine can transfer data and the default Downloads folder
can be used without picking it again. Other folders are accessed through the
system folder picker.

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

## Windows installer

Build a per-user Windows installer with Inno Setup 6:

```powershell
winget install -e --id JRSoftware.InnoSetup
.\tool\build_windows_installer.ps1
```

The generated `build\installer\NitroTorrent-Setup.exe` installs the app under
`%LOCALAPPDATA%\Programs\NitroTorrent`, adds a Start Menu shortcut, offers an
optional desktop shortcut, and registers an uninstaller.

The script runs `flutter build windows --release` first. Pass `-SkipBuild` to
package an existing release build.

## Native integration tests

The integration tests use the real `melon_libtorrent` engine on a desktop
target:

```powershell
flutter test integration_test/engine_probe_test.dart -d windows
flutter test integration_test/engine_adapter_test.dart -d windows
flutter test integration_test/downloads_test.dart -d windows
flutter test integration_test/torrent_controls_test.dart -d windows
flutter test integration_test/session_restore_test.dart -d windows
```

`engine_probe_test.dart` exercises onboarding, Settings and engine diagnostics
through the full app. The other tests cover the adapter lifecycle, live torrent
state, controls, safe removal and session restoration. They use workspace
scratch folders and in-memory preferences where possible.

Unit and widget tests use fake engine probes and adapters, so they do not load
native code.

## Project layout

```text
lib/
  main.dart                 # Loads preferences and starts the app
  app/                      # App root, router, preferences and folder guard
  core/                     # Theme tokens, shared widgets and formatters
  data/
    persistence/            # Preferences and remembered torrent session
    platform/               # Folder picker/validation and .torrent picker
    torrent_engine/         # Engine interface, adapter, probe and input checks
  features/
    shell/                  # Adaptive navigation shell
    downloads/              # Downloads, details and add-torrent flow
    onboarding/             # First-run setup and folder recovery
    settings/               # Preferences and engine diagnostics
assets/images/              # NitroTorrent logo mark
test/                       # Unit and widget tests
integration_test/           # Real-engine desktop tests
windows/, macos/, linux/    # Platform runners and icons
```

## Engine notes and limitations

- Tracker URLs and peer addresses are not exposed by `melon_libtorrent`; the
  details screen shows counts only.
- File priority/selection controls are not shown because the engine has no
  reliable getter for the current selection.
- There is no automatic queueing or seeding policy. Added torrents transfer
  until paused unless managed by the app.
- ETA is omitted because the app snapshot has no engine-supplied ETA field.
- Restored torrents are re-added from the saved magnet URI or an app-owned
  `.torrent` copy and verified by the engine. Fast-resume data is not wired, so
  large existing files may be rechecked after a restart.
- Only global speed limits are exposed in Settings. Listen port, connection
  limits, DHT/UPnP/IPv6/encryption switches and similar package settings are not
  surfaced.
- Background execution, tray integration and system notifications are not
  implemented; transfers require the app to stay open.
- The engine is CPU/IO-bound native code; the app does not promise background
  or platform features that are not implemented.

The `melon_libtorrent` dependency is licensed GPL-3.0. Review the distribution
obligations for the application before shipping binaries.
