import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/persistence/preferences_store.dart';
import 'package:nitro_torrent/data/platform/directory_service.dart';
import 'package:nitro_torrent/features/downloads/presentation/downloads_screen.dart';
import 'package:nitro_torrent/features/onboarding/presentation/recovery_screen.dart';

import '../helpers/test_app.dart';

const _missingMessage =
    'That folder doesn’t exist anymore. Choose another folder.';

class _PendingDirectoryService extends FakeDirectoryService {
  final Completer<DirectoryValidation> completer =
      Completer<DirectoryValidation>();

  @override
  Future<DirectoryValidation> validate(String path) {
    validatedPaths.add(path);
    return completer.future;
  }
}

void main() {
  testWidgets('shows the checking screen while the saved folder is validated', (
    tester,
  ) async {
    final prefs = await createOnboardedPreferences(directory: '/volumes/usb');
    final service = _PendingDirectoryService();
    await pumpNitroTorrentApp(
      tester,
      preferences: prefs,
      directoryService: service,
      settle: false,
    );
    await tester.pump();

    expect(find.byKey(const Key('startup-checking-screen')), findsOneWidget);
    expect(find.text('Checking your download folder…'), findsOneWidget);
    expect(find.byType(DownloadsScreen), findsNothing);

    service.completer.complete(const DirectoryValidation.valid());
    await tester.pumpAndSettle();

    expect(find.byType(DownloadsScreen), findsOneWidget);
    expect(find.text('Checking your download folder…'), findsNothing);
  });

  testWidgets('unavailable saved folder shows recovery and is not replaced', (
    tester,
  ) async {
    final prefs = await createOnboardedPreferences(
      directory: '/missing/folder',
    );
    final service = FakeDirectoryService(
      validateWith: (path) => const DirectoryValidation.invalid(
        DirectoryProblem.missing,
        _missingMessage,
      ),
    );
    await pumpNitroTorrentApp(
      tester,
      preferences: prefs,
      directoryService: service,
    );

    expect(find.byType(RecoveryScreen), findsOneWidget);
    expect(find.byType(DownloadsScreen), findsNothing);
    expect(find.text('Download folder unavailable'), findsOneWidget);
    expect(find.text(_missingMessage), findsOneWidget);
    expect(find.text('/missing/folder'), findsWidgets);
    expect(find.textContaining('paused instead of picking'), findsOneWidget);
    // The saved folder is left untouched; the user must choose a replacement.
    expect(
      prefs.getString(PreferenceKeys.downloadDirectory),
      '/missing/folder',
    );
    expect(prefs.getBool(PreferenceKeys.onboardingComplete), isTrue);
  });

  testWidgets('choosing a valid replacement saves it and opens Downloads', (
    tester,
  ) async {
    final prefs = await createOnboardedPreferences(
      directory: '/missing/folder',
    );
    const replacement = '/home/tester/NewDownloads';
    final service = FakeDirectoryService(
      validateWith: (path) => path == replacement
          ? const DirectoryValidation.valid()
          : const DirectoryValidation.invalid(
              DirectoryProblem.missing,
              _missingMessage,
            ),
      pickWith: (initialDirectory) async {
        expect(initialDirectory, '/missing/folder');
        return replacement;
      },
    );
    await pumpNitroTorrentApp(
      tester,
      preferences: prefs,
      directoryService: service,
    );

    expect(find.byType(RecoveryScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('download-directory-choose')));
    await tester.pumpAndSettle();

    expect(find.byType(DownloadsScreen), findsOneWidget);
    expect(prefs.getString(PreferenceKeys.downloadDirectory), replacement);
    expect(prefs.getBool(PreferenceKeys.onboardingComplete), isTrue);
  });

  testWidgets('an invalid replacement is rejected inline and keeps recovery', (
    tester,
  ) async {
    const protectedPath = '/protected/system';
    final prefs = await createOnboardedPreferences(
      directory: '/missing/folder',
    );
    final service = FakeDirectoryService(
      validateWith: (path) => path == protectedPath
          ? const DirectoryValidation.invalid(
              DirectoryProblem.permissionDenied,
              'No permission to write there.',
            )
          : const DirectoryValidation.invalid(
              DirectoryProblem.missing,
              _missingMessage,
            ),
      pickWith: (initialDirectory) async => protectedPath,
    );
    await pumpNitroTorrentApp(
      tester,
      preferences: prefs,
      directoryService: service,
    );

    await tester.tap(find.byKey(const Key('download-directory-choose')));
    await tester.pumpAndSettle();

    expect(find.byType(RecoveryScreen), findsOneWidget);
    expect(find.byType(DownloadsScreen), findsNothing);
    expect(find.text('No permission to write there.'), findsOneWidget);
    expect(
      prefs.getString(PreferenceKeys.downloadDirectory),
      '/missing/folder',
    );
  });

  testWidgets('checking the saved folder again recovers when it is back', (
    tester,
  ) async {
    var available = false;
    final prefs = await createOnboardedPreferences(directory: '/volumes/usb');
    final service = FakeDirectoryService(
      validateWith: (path) => available
          ? const DirectoryValidation.valid()
          : const DirectoryValidation.invalid(
              DirectoryProblem.unavailable,
              'Check the drive or choose another folder.',
            ),
    );
    await pumpNitroTorrentApp(
      tester,
      preferences: prefs,
      directoryService: service,
    );

    expect(find.byType(RecoveryScreen), findsOneWidget);

    // Still unavailable: stays on recovery with feedback.
    await tester.tap(find.byKey(const Key('recovery-recheck')));
    await tester.pumpAndSettle();
    expect(find.byType(RecoveryScreen), findsOneWidget);
    expect(
      find.text('That folder is still unavailable. Choose another folder.'),
      findsOneWidget,
    );

    // Let the feedback disappear so it no longer covers the button.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    available = true;
    await tester.tap(find.byKey(const Key('recovery-recheck')));
    await tester.pumpAndSettle();

    expect(find.byType(DownloadsScreen), findsOneWidget);
    expect(prefs.getString(PreferenceKeys.downloadDirectory), '/volumes/usb');
  });

  testWidgets('a completed setup with no saved folder asks for one', (
    tester,
  ) async {
    final prefs = await createTestPreferences(<String, Object>{
      PreferenceKeys.onboardingComplete: true,
    });
    final service = FakeDirectoryService();
    await pumpNitroTorrentApp(
      tester,
      preferences: prefs,
      directoryService: service,
    );

    expect(find.byType(RecoveryScreen), findsOneWidget);
    expect(
      find.text('No download folder is set. Choose a folder to continue.'),
      findsOneWidget,
    );
    expect(service.validatedPaths, isEmpty);
  });

  testWidgets('resuming the app rechecks the saved folder', (tester) async {
    final prefs = await createOnboardedPreferences(directory: '/volumes/usb');
    var available = true;
    final service = FakeDirectoryService(
      validateWith: (path) => available
          ? const DirectoryValidation.valid()
          : const DirectoryValidation.invalid(
              DirectoryProblem.missing,
              _missingMessage,
            ),
    );
    await pumpNitroTorrentApp(
      tester,
      preferences: prefs,
      directoryService: service,
    );
    expect(find.byType(DownloadsScreen), findsOneWidget);

    available = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.byType(RecoveryScreen), findsOneWidget);
    expect(find.text(_missingMessage), findsOneWidget);
    expect(prefs.getString(PreferenceKeys.downloadDirectory), '/volumes/usb');
  });
}
