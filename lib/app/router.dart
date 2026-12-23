import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/persistence/app_preferences.dart';
import '../features/downloads/presentation/downloads_screen.dart';
import '../features/downloads/presentation/torrent_details_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/onboarding/presentation/recovery_screen.dart';
import '../features/onboarding/presentation/startup_checking_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/shell/presentation/app_shell.dart';
import 'app_preferences_controller.dart';
import 'directory_guard.dart';

/// Top-level route paths.
abstract final class AppRoutes {
  static const String onboarding = '/onboarding';
  static const String checking = '/checking';
  static const String recovery = '/recovery';
  static const String downloads = '/downloads';
  static const String settings = '/settings';
  static const String torrentDetailsPattern = '/torrent/:id';

  static String torrentDetails(int id) => '/torrent/$id';
}

/// Decides which top-level location is allowed for the current app state.
///
/// - Incomplete onboarding stays on `/onboarding`.
/// - While the saved folder is being checked, the app stays on `/checking`.
/// - A usable folder may reach the main shell; nothing else is allowed.
/// - An unusable saved folder forces `/recovery` until the user replaces it.
String? resolveAppRedirect({
  required String location,
  required AppPreferences preferences,
  required AsyncValue<DirectoryGuardState> guard,
}) {
  if (!preferences.onboardingComplete) {
    return location == AppRoutes.onboarding ? null : AppRoutes.onboarding;
  }

  if (guard.isLoading && !guard.hasValue) {
    return location == AppRoutes.checking ? null : AppRoutes.checking;
  }

  final DirectoryGuardState? state = guard.value;
  if (state is DirectoryUsable) {
    if (location == AppRoutes.onboarding ||
        location == AppRoutes.checking ||
        location == AppRoutes.recovery ||
        location == '/') {
      return AppRoutes.downloads;
    }
    return null;
  }

  if (state is DirectoryUnusable) {
    return location == AppRoutes.recovery ? null : AppRoutes.recovery;
  }

  // DirectoryNotChecked, a guard error, or still loading without a value.
  return location == AppRoutes.checking ? null : AppRoutes.checking;
}

class _RouterRefreshListenable extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Creates the app router wired to preferences and the folder guard.
GoRouter createAppRouter(Ref ref) {
  final refresh = _RouterRefreshListenable();
  ref.onDispose(refresh.dispose);

  ref.listen<AppPreferences>(appPreferencesProvider, (previous, next) {
    refresh.refresh();
  });
  ref.listen<AsyncValue<DirectoryGuardState>>(directoryGuardProvider, (
    previous,
    next,
  ) {
    refresh.refresh();
  });

  final initialLocation = ref.read(appPreferencesProvider).onboardingComplete
      ? AppRoutes.checking
      : AppRoutes.onboarding;

  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: refresh,
    redirect: (context, state) {
      return resolveAppRedirect(
        location: state.uri.path,
        preferences: ref.read(appPreferencesProvider),
        guard: ref.read(directoryGuardProvider),
      );
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.checking,
        builder: (context, state) => const StartupCheckingScreen(),
      ),
      GoRoute(
        path: AppRoutes.recovery,
        builder: (context, state) => const RecoveryScreen(),
      ),
      GoRoute(
        path: AppRoutes.torrentDetailsPattern,
        builder: (context, state) => TorrentDetailsScreen(
          torrentId: int.tryParse(state.pathParameters['id'] ?? '') ?? -1,
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.downloads,
                builder: (context, state) => const DownloadsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.settings,
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = createAppRouter(ref);
  ref.onDispose(router.dispose);
  return router;
});
