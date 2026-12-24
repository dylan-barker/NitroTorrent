# NitroTorrent

<p align="center">
  <img src="assets/images/logo.webp" alt="NitroTorrent logo" width="120">
</p>

NitroTorrent is a modern, minimalistic Windows desktop torrent downloader built
with Flutter. It uses Material 3, Riverpod, GoRouter, and the
`melon_libtorrent` package (libtorrent 2.1 bindings) for its native torrent
engine. The engine is wrapped behind a small app-owned interface so the UI stays
independent of native types.

## Features

- First-run onboarding for download folder, optional global speed limits and
  appearance. Every choice remains editable in Settings.
- Add torrents with a magnet link or a `.torrent` file, with inline validation
  and duplicate/error handling. You can also drag and drop one or more
  `.torrent` files anywhere in the app window.
- Focused file selection when adding torrents:
  - Multi-file `.torrent` files open a picker before anything downloads.
  - Magnet links open the picker immediately with a waiting state while
    metadata is fetched; you can cancel or choose to download every file.
  - Single-file `.torrent` files are applied directly without a dialog.
  - Checkboxes default to every file, with Select all / Select none, file
    sizes and the total selected size. Zero selected files cannot be confirmed.
- Live Downloads list with status, progress, size, transfer speeds, filtering
  and sorting. Each row has a quick pause/resume button next to its actions
  menu.
- Torrent details with overview, editable file selection, tracker/peer counts
  and pause, resume, recheck and remove controls. Changing file checkboxes
  applies the selection live; a paused torrent stays paused.
- Safe removal: keep files and delete files are explicit choices, and deleting
  files requires a second confirmation. Cancelling a pending add removes the
  torrent without keeping a session entry or deleting files.
- Added torrents and their file selections are remembered and restored on
  launch with their original save folder and pause state.
- Light, dark and system themes, responsive navigation for narrow and wide
  windows, screen-reader labels, keyboard-friendly Material controls and
  reduced-motion support.

## Platform support

| Platform | Status |
| --- | --- |
| Windows 10+ (x64) | Supported and verified: analyzer, unit/widget tests and release build pass |
| macOS, Linux, mobile, web | Not supported; NitroTorrent is Windows desktop only |

Only capabilities that have been implemented and verified should be advertised
in the UI or release notes.

## Requirements

- Flutter 3.47.9 stable / Dart 3.13.7 (the engine package requires at least
  Flutter 3.38)
- Windows: Visual Studio with the Desktop development with C++ workload

`melon_libtorrent` downloads a SHA-256-verified prebuilt native library for
Windows x64 during the build.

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
.\tool\build_windows_installer.cmd
```

The generated `build\installer\NitroTorrent-Setup.exe` installs the app under
`%LOCALAPPDATA%\Programs\NitroTorrent`, adds a Start Menu shortcut, offers an
optional desktop shortcut, and registers an uninstaller.

The script runs `flutter build windows --release` first. Pass `-SkipBuild` to
package an existing release build.

If PowerShell blocks `.ps1` scripts, the `.cmd` wrapper runs it with
`-ExecutionPolicy Bypass`.

## Native integration tests

The integration tests use the real `melon_libtorrent` engine on Windows:

```powershell
flutter test integration_test/engine_probe_test.dart -d windows
flutter test integration_test/engine_adapter_test.dart -d windows
flutter test integration_test/downloads_test.dart -d windows
flutter test integration_test/torrent_controls_test.dart -d windows
flutter test integration_test/session_restore_test.dart -d windows
```

`engine_probe_test.dart` exercises onboarding, Settings and engine diagnostics
through the full app. The other tests cover the adapter lifecycle, live torrent
state, controls, file priorities, safe removal and session restoration. They
use workspace scratch folders and in-memory preferences where possible.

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
    shell/                  # Adaptive navigation shell and window drop target
    downloads/              # Downloads, details, add flow and file picker
    onboarding/             # First-run setup and folder recovery
    settings/               # Preferences and engine diagnostics
assets/images/              # NitroTorrent logo mark
test/                       # Unit and widget tests
integration_test/           # Real-engine Windows tests
windows/                    # Windows runner and icons
```

## Engine notes and limitations

- Tracker URLs and peer addresses are not exposed by `melon_libtorrent`; the
  details screen shows counts only.
- `melon_libtorrent` can apply file priorities but has no getter for the
  current selection. NitroTorrent keeps the selection in app state and
  persists it in the saved torrent session; restored selections are applied as
  soon as metadata is available. The engine resumes a torrent when priorities
  change, so the app pauses it again when it was paused before.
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
