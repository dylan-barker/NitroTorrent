import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Why a folder cannot be used as the download directory.
enum DirectoryProblem { missing, notDirectory, permissionDenied, unavailable }

/// Result of checking whether a folder exists and is writable.
@immutable
class DirectoryValidation {
  const DirectoryValidation.valid()
    : isValid = true,
      problem = null,
      message = null;

  const DirectoryValidation.invalid(DirectoryProblem this.problem, this.message)
    : isValid = false;

  final bool isValid;
  final DirectoryProblem? problem;
  final String? message;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DirectoryValidation &&
            other.isValid == isValid &&
            other.problem == problem &&
            other.message == message;
  }

  @override
  int get hashCode => Object.hash(isValid, problem, message);

  @override
  String toString() {
    return isValid
        ? 'DirectoryValidation.valid()'
        : 'DirectoryValidation.invalid($problem, $message)';
  }
}

/// Platform folder selection and access checks behind a testable interface.
abstract interface class DirectoryService {
  /// A sensible starting folder, or null when none can be determined.
  Future<String?> suggestDefaultDirectory();

  /// Opens the native folder picker. Returns the chosen path, or null when the
  /// user cancels.
  Future<String?> pickDirectory({String? initialDirectory});

  /// Checks that [path] exists, is a folder and can be written to.
  Future<DirectoryValidation> validate(String path);
}

/// Real implementation backed by the platform folder picker and `dart:io`.
class PlatformDirectoryService implements DirectoryService {
  const PlatformDirectoryService();

  @override
  Future<String?> suggestDefaultDirectory() async {
    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null && downloads.path.trim().isNotEmpty) {
        return p.normalize(downloads.path);
      }
    } catch (_) {
      // Fall back to the conventional location below.
    }

    final home =
        Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
    if (home == null || home.trim().isEmpty) return null;
    return p.normalize(p.join(home, 'Downloads'));
  }

  @override
  Future<String?> pickDirectory({String? initialDirectory}) async {
    String? initial;
    if (initialDirectory != null && initialDirectory.trim().isNotEmpty) {
      try {
        if (Directory(initialDirectory).existsSync()) {
          initial = initialDirectory;
        }
      } catch (_) {
        initial = null;
      }
    }

    final selected = await getDirectoryPath(
      initialDirectory: initial,
      confirmButtonText: 'Choose folder',
    );
    if (selected == null) return null;
    final trimmed = selected.trim();
    return trimmed.isEmpty ? null : p.normalize(trimmed);
  }

  @override
  Future<DirectoryValidation> validate(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      return const DirectoryValidation.invalid(
        DirectoryProblem.missing,
        'No download folder is set. Choose a folder to continue.',
      );
    }

    final FileSystemEntityType type;
    try {
      type = FileSystemEntity.typeSync(trimmed, followLinks: true);
    } on FileSystemException catch (error) {
      return _validationFor(error);
    } catch (_) {
      return _unavailable;
    }

    switch (type) {
      case FileSystemEntityType.notFound:
        return const DirectoryValidation.invalid(
          DirectoryProblem.missing,
          'That folder doesn’t exist anymore. Choose another folder.',
        );
      case FileSystemEntityType.directory:
        break;
      case FileSystemEntityType.file:
        return const DirectoryValidation.invalid(
          DirectoryProblem.notDirectory,
          'That location is a file, not a folder. Choose a folder instead.',
        );
      default:
        return const DirectoryValidation.invalid(
          DirectoryProblem.notDirectory,
          'That location isn’t a regular folder. Choose another folder.',
        );
    }

    // Create and remove a tiny probe file so read-only or protected folders
    // are caught before a path is saved.
    final probe = File(
      p.join(
        trimmed,
        '.nitrotorrent_write_check_'
        '${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    try {
      await probe.create(exclusive: true);
      return const DirectoryValidation.valid();
    } on FileSystemException catch (error) {
      return _validationFor(error);
    } catch (_) {
      return _unavailable;
    } finally {
      try {
        if (probe.existsSync()) probe.deleteSync();
      } catch (_) {
        // Best-effort cleanup; the folder may have become unavailable.
      }
    }
  }

  DirectoryValidation _validationFor(FileSystemException error) {
    final code = error.osError?.errorCode;
    // Windows ERROR_ACCESS_DENIED is 5; POSIX EPERM is 1 and EACCES is 13.
    if (code == 5 || code == 1 || code == 13) {
      return const DirectoryValidation.invalid(
        DirectoryProblem.permissionDenied,
        'NitroTorrent doesn’t have permission to write to that folder. '
        'Use the folder picker to choose it again, or pick a folder you can '
        'save files in.',
      );
    }
    return _unavailable;
  }

  static const DirectoryValidation _unavailable = DirectoryValidation.invalid(
    DirectoryProblem.unavailable,
    'That folder isn’t available right now. Check the drive or choose '
    'another folder.',
  );
}

/// Explains why the folder picker is needed on the current platform.
String directoryAccessExplanation() {
  if (Platform.isMacOS) {
    return 'macOS protects your files. Downloads is available by default; for '
        'other folders, the folder picker grants NitroTorrent access only to '
        'the folder you choose. Write access is checked before continuing.';
  }
  if (Platform.isWindows) {
    return 'NitroTorrent saves files in the folder you choose. If Windows '
        'blocks writing to a protected location, choose a folder in your user '
        'profile or another place you can write to.';
  }
  if (Platform.isLinux) {
    return 'NitroTorrent needs write permission for the folder you choose. If '
        'the folder is protected, pick one in your home folder or adjust its '
        'permissions.';
  }
  return 'Choose a folder where NitroTorrent is allowed to write downloaded '
      'files.';
}

final directoryServiceProvider = Provider<DirectoryService>((ref) {
  return const PlatformDirectoryService();
});
