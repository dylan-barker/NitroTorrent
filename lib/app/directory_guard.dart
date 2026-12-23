import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/platform/directory_service.dart';
import 'app_preferences_controller.dart';

/// Outcome of checking the saved download folder at app startup.
sealed class DirectoryGuardState {
  const DirectoryGuardState();
}

/// Onboarding has not finished yet, so there is no saved folder to check.
final class DirectoryNotChecked extends DirectoryGuardState {
  const DirectoryNotChecked();
}

final class DirectoryUsable extends DirectoryGuardState {
  const DirectoryUsable(this.path);

  final String path;
}

final class DirectoryUnusable extends DirectoryGuardState {
  const DirectoryUnusable(this.path, this.validation);

  final String? path;
  final DirectoryValidation validation;
}

/// Validates the saved download folder once at startup; later changes are
/// validated by the editor that saves them and confirmed here.
class DirectoryGuardController extends AsyncNotifier<DirectoryGuardState> {
  @override
  Future<DirectoryGuardState> build() async {
    final preferences = ref.read(appPreferencesProvider);
    if (!preferences.onboardingComplete) {
      return const DirectoryNotChecked();
    }
    return _evaluate(preferences.downloadDirectory);
  }

  Future<DirectoryGuardState> _evaluate(String? path) async {
    if (path == null || path.trim().isEmpty) {
      return const DirectoryUnusable(
        null,
        DirectoryValidation.invalid(
          DirectoryProblem.missing,
          'No download folder is set. Choose a folder to continue.',
        ),
      );
    }

    try {
      final validation = await ref
          .read(directoryServiceProvider)
          .validate(path);
      if (validation.isValid) return DirectoryUsable(path);
      return DirectoryUnusable(path, validation);
    } catch (_) {
      return DirectoryUnusable(
        path,
        const DirectoryValidation.invalid(
          DirectoryProblem.unavailable,
          'That folder isn’t available right now. Check the drive or choose '
          'another folder.',
        ),
      );
    }
  }

  /// Called only after the editor validated and persisted [path].
  void confirmUsable(String path) {
    state = AsyncData(DirectoryUsable(path));
  }

  /// Re-checks the currently saved folder (used by the recovery screen).
  Future<void> recheck() async {
    final preferences = ref.read(appPreferencesProvider);
    final path = preferences.onboardingComplete
        ? preferences.downloadDirectory
        : null;
    state = AsyncData(await _evaluate(path));
  }
}

final directoryGuardProvider =
    AsyncNotifierProvider<DirectoryGuardController, DirectoryGuardState>(
      DirectoryGuardController.new,
    );
