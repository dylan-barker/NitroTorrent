import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/app/directory_guard.dart';
import 'package:nitro_torrent/data/persistence/preferences_store.dart';
import 'package:nitro_torrent/data/platform/directory_service.dart';

import '../helpers/test_app.dart';

void main() {
  Future<ProviderContainer> createContainer({
    required Map<String, Object> values,
    FakeDirectoryService? directories,
  }) async {
    final prefs = await createTestPreferences(values);
    final service = directories ?? FakeDirectoryService();
    final container = ProviderContainer(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(prefs),
        directoryServiceProvider.overrideWithValue(service),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test(
    'does not touch the file system before onboarding is complete',
    () async {
      final service = FakeDirectoryService();
      final container = await createContainer(
        values: <String, Object>{},
        directories: service,
      );

      final state = await container.read(directoryGuardProvider.future);

      expect(state, isA<DirectoryNotChecked>());
      expect(service.validatedPaths, isEmpty);
    },
  );

  test('reports a usable saved folder', () async {
    final service = FakeDirectoryService();
    final container = await createContainer(
      values: <String, Object>{
        PreferenceKeys.onboardingComplete: true,
        PreferenceKeys.downloadDirectory: '/downloads',
      },
      directories: service,
    );

    final state = await container.read(directoryGuardProvider.future);

    expect(state, isA<DirectoryUsable>());
    expect((state as DirectoryUsable).path, '/downloads');
    expect(service.validatedPaths, <String>['/downloads']);
  });

  test('reports an unusable saved folder with the validation reason', () async {
    const denied = DirectoryValidation.invalid(
      DirectoryProblem.permissionDenied,
      'No write access.',
    );
    final service = FakeDirectoryService(validateWith: (path) => denied);
    final container = await createContainer(
      values: <String, Object>{
        PreferenceKeys.onboardingComplete: true,
        PreferenceKeys.downloadDirectory: '/protected',
      },
      directories: service,
    );

    final state = await container.read(directoryGuardProvider.future);

    expect(state, isA<DirectoryUnusable>());
    final unusable = state as DirectoryUnusable;
    expect(unusable.path, '/protected');
    expect(unusable.validation, denied);
  });

  test('missing saved folder is unusable without changing it', () async {
    final prefsValues = <String, Object>{
      PreferenceKeys.onboardingComplete: true,
    };
    final service = FakeDirectoryService();
    final container = await createContainer(
      values: prefsValues,
      directories: service,
    );

    final state = await container.read(directoryGuardProvider.future);

    expect(state, isA<DirectoryUnusable>());
    expect((state as DirectoryUnusable).path, isNull);
    expect(service.validatedPaths, isEmpty);
  });

  test('validation exceptions become an unavailable folder', () async {
    final service = FakeDirectoryService(
      validateWith: (path) => throw StateError('drive offline'),
    );
    final container = await createContainer(
      values: <String, Object>{
        PreferenceKeys.onboardingComplete: true,
        PreferenceKeys.downloadDirectory: '/mnt/usb',
      },
      directories: service,
    );

    final state = await container.read(directoryGuardProvider.future);

    expect(state, isA<DirectoryUnusable>());
    expect(
      (state as DirectoryUnusable).validation.problem,
      DirectoryProblem.unavailable,
    );
  });

  test('recheck picks up a folder that became available again', () async {
    var available = false;
    final service = FakeDirectoryService(
      validateWith: (path) => available
          ? const DirectoryValidation.valid()
          : const DirectoryValidation.invalid(
              DirectoryProblem.unavailable,
              'Drive disconnected.',
            ),
    );
    final container = await createContainer(
      values: <String, Object>{
        PreferenceKeys.onboardingComplete: true,
        PreferenceKeys.downloadDirectory: '/mnt/usb',
      },
      directories: service,
    );

    expect(
      await container.read(directoryGuardProvider.future),
      isA<DirectoryUnusable>(),
    );

    available = true;
    await container.read(directoryGuardProvider.notifier).recheck();

    expect(
      container.read(directoryGuardProvider).value,
      isA<DirectoryUsable>(),
    );
    expect(service.validatedPaths, <String>['/mnt/usb', '/mnt/usb']);
  });

  test(
    'confirmUsable moves the guard to usable without a disk check',
    () async {
      final service = FakeDirectoryService(
        validateWith: (path) => const DirectoryValidation.invalid(
          DirectoryProblem.missing,
          'Missing.',
        ),
      );
      final container = await createContainer(
        values: <String, Object>{
          PreferenceKeys.onboardingComplete: true,
          PreferenceKeys.downloadDirectory: '/old',
        },
        directories: service,
      );
      await container.read(directoryGuardProvider.future);
      final callsBefore = service.validatedPaths.length;

      container.read(directoryGuardProvider.notifier).confirmUsable('/new');

      expect(
        container.read(directoryGuardProvider).value,
        isA<DirectoryUsable>(),
      );
      expect(service.validatedPaths.length, callsBefore);
    },
  );
}
