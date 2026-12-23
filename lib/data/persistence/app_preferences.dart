import 'package:flutter/material.dart';

/// Locally persisted NitroTorrent settings.
@immutable
class AppPreferences {
  const AppPreferences({
    this.themeMode = ThemeMode.system,
    this.downloadDirectory,
    this.downloadLimitBps = 0,
    this.uploadLimitBps = 0,
    this.onboardingComplete = false,
  });

  final ThemeMode themeMode;

  /// Folder where new downloads are saved. Null until the user completes the
  /// download-location step.
  final String? downloadDirectory;

  /// Global download cap in bytes per second; 0 means unlimited.
  final int downloadLimitBps;

  /// Global upload cap in bytes per second; 0 means unlimited.
  final int uploadLimitBps;

  final bool onboardingComplete;

  bool get hasDownloadDirectory =>
      downloadDirectory != null && downloadDirectory!.trim().isNotEmpty;

  AppPreferences copyWith({
    ThemeMode? themeMode,
    String? downloadDirectory,
    int? downloadLimitBps,
    int? uploadLimitBps,
    bool? onboardingComplete,
  }) {
    return AppPreferences(
      themeMode: themeMode ?? this.themeMode,
      downloadDirectory: downloadDirectory ?? this.downloadDirectory,
      downloadLimitBps: downloadLimitBps ?? this.downloadLimitBps,
      uploadLimitBps: uploadLimitBps ?? this.uploadLimitBps,
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AppPreferences &&
            other.themeMode == themeMode &&
            other.downloadDirectory == downloadDirectory &&
            other.downloadLimitBps == downloadLimitBps &&
            other.uploadLimitBps == uploadLimitBps &&
            other.onboardingComplete == onboardingComplete;
  }

  @override
  int get hashCode => Object.hash(
    themeMode,
    downloadDirectory,
    downloadLimitBps,
    uploadLimitBps,
    onboardingComplete,
  );

  @override
  String toString() {
    return 'AppPreferences(themeMode: $themeMode, '
        'downloadDirectory: $downloadDirectory, '
        'downloadLimitBps: $downloadLimitBps, '
        'uploadLimitBps: $uploadLimitBps, '
        'onboardingComplete: $onboardingComplete)';
  }
}
