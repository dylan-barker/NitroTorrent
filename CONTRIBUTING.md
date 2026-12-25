# Contributing

Thanks for taking the time to improve NitroTorrent.

## Prerequisites

- Windows 10 or newer, x64
- Flutter 3.47.9 stable and Dart 3.13.7
- Visual Studio with the **Desktop development with C++** workload
- Inno Setup 6 for installer changes

NitroTorrent currently targets Windows desktop only. Keep the existing
platform folders and build files aligned with that scope.

## Local setup

```powershell
flutter pub get
flutter run -d windows
```

Unit and widget tests use fake engine adapters, so they do not need a live
torrent session:

```powershell
flutter analyze
flutter test
```

The real-engine tests build and launch the Windows app:

```powershell
flutter test integration_test/engine_adapter_test.dart -d windows
flutter test integration_test/downloads_test.dart -d windows
flutter test integration_test/session_restore_test.dart -d windows
flutter test integration_test/torrent_controls_test.dart -d windows
```

## Pull requests

- Keep changes focused and explain the user-visible result.
- Add or update tests for behavior changes.
- Update the README or CHANGELOG when a feature, limitation or setup step
  changes.
- Run `dart format lib test integration_test`, `flutter analyze` and
  `flutter test` before opening the pull request.
- Do not commit `build/`, generated installers, local IDE settings or machine
  specific paths.

By contributing, you agree that your contributions are licensed under the
project's [MIT License](LICENSE).
