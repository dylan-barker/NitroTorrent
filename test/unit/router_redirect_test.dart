import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/app/directory_guard.dart';
import 'package:nitro_torrent/app/router.dart';
import 'package:nitro_torrent/data/persistence/app_preferences.dart';
import 'package:nitro_torrent/data/platform/directory_service.dart';

void main() {
  const complete = AppPreferences(
    downloadDirectory: '/downloads',
    onboardingComplete: true,
  );
  const incomplete = AppPreferences(downloadDirectory: '/downloads');
  const usable = DirectoryUsable('/downloads');
  const unusable = DirectoryUnusable(
    '/downloads',
    DirectoryValidation.invalid(
      DirectoryProblem.missing,
      'That folder doesn’t exist anymore.',
    ),
  );

  String? redirect(
    String location, {
    AppPreferences preferences = complete,
    AsyncValue<DirectoryGuardState> guard =
        const AsyncValue<DirectoryGuardState>.data(usable),
  }) {
    return resolveAppRedirect(
      location: location,
      preferences: preferences,
      guard: guard,
    );
  }

  group('first launch', () {
    test('only onboarding is reachable while incomplete', () {
      const guard = AsyncValue<DirectoryGuardState>.data(DirectoryNotChecked());
      expect(
        redirect(AppRoutes.onboarding, preferences: incomplete, guard: guard),
        isNull,
      );
      for (final location in <String>[
        AppRoutes.downloads,
        AppRoutes.settings,
        AppRoutes.checking,
        AppRoutes.recovery,
        '/',
      ]) {
        expect(
          redirect(location, preferences: incomplete, guard: guard),
          AppRoutes.onboarding,
          reason: location,
        );
      }
    });

    test('completion sends the user from onboarding to downloads', () {
      expect(
        redirect(AppRoutes.onboarding, guard: const AsyncValue.data(usable)),
        AppRoutes.downloads,
      );
    });
  });

  group('startup folder check', () {
    test('shows the checking screen while loading', () {
      const loading = AsyncValue<DirectoryGuardState>.loading();
      expect(redirect(AppRoutes.checking, guard: loading), isNull);
      expect(redirect(AppRoutes.downloads, guard: loading), AppRoutes.checking);
      expect(redirect('/settings', guard: loading), AppRoutes.checking);
    });

    test('usable folder allows the main shell', () {
      expect(redirect(AppRoutes.downloads), isNull);
      expect(redirect(AppRoutes.settings), isNull);
      for (final location in <String>[
        AppRoutes.onboarding,
        AppRoutes.checking,
        AppRoutes.recovery,
        '/',
      ]) {
        expect(redirect(location), AppRoutes.downloads, reason: location);
      }
    });

    test('unusable folder forces recovery and explains the problem', () {
      const guard = AsyncValue<DirectoryGuardState>.data(unusable);
      expect(redirect(AppRoutes.recovery, guard: guard), isNull);
      for (final location in <String>[
        AppRoutes.downloads,
        AppRoutes.settings,
        AppRoutes.onboarding,
        AppRoutes.checking,
        '/',
      ]) {
        expect(
          redirect(location, guard: guard),
          AppRoutes.recovery,
          reason: location,
        );
      }
    });

    test('unchecked state waits on the checking screen', () {
      const guard = AsyncValue<DirectoryGuardState>.data(DirectoryNotChecked());
      expect(redirect(AppRoutes.checking, guard: guard), isNull);
      expect(redirect(AppRoutes.downloads, guard: guard), AppRoutes.checking);
    });

    test('a guard error waits on the checking screen instead of crashing', () {
      final guard = AsyncValue<DirectoryGuardState>.error(
        StateError('unexpected'),
        StackTrace.current,
      );
      expect(redirect(AppRoutes.checking, guard: guard), isNull);
      expect(redirect(AppRoutes.downloads, guard: guard), AppRoutes.checking);
    });
  });
}
