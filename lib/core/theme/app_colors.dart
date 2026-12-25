import 'package:flutter/material.dart';

/// Raw NitroTorrent brand and palette values.
///
/// Widgets should not depend on these directly; they consume semantic
/// [ColorScheme] roles and [AppSemanticColors] instead.
abstract final class AppColors {
  /// Electric blue brand accent from the design brief.
  static const Color brandBlue = Color(0xFF356DFF);

  // Light palette
  static const Color lightBackground = Color(0xFFF6F7FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color lightSurfaceContainerLow = Color(0xFFFFFFFF);
  static const Color lightSurfaceContainer = Color(0xFFEEF1F6);
  static const Color lightSurfaceContainerHigh = Color(0xFFE7ECF3);
  static const Color lightSurfaceContainerHighest = Color(0xFFE0E6EF);
  static const Color lightTextPrimary = Color(0xFF15181E);
  static const Color lightTextSecondary = Color(0xFF4F5968);
  static const Color lightOutline = Color(0xFF7A8494);
  static const Color lightOutlineVariant = Color(0xFFDDE3EC);
  static const Color lightPrimary = Color(0xFF2A5CE0);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightPrimaryContainer = Color(0xFFDCE5FF);
  static const Color lightOnPrimaryContainer = Color(0xFF0B2A6B);
  static const Color lightTertiary = Color(0xFF0E7C86);
  static const Color lightOnTertiary = Color(0xFFFFFFFF);
  static const Color lightTertiaryContainer = Color(0xFFB8ECF0);
  static const Color lightOnTertiaryContainer = Color(0xFF00363B);
  static const Color lightSecondary = Color(0xFF4F5B72);
  static const Color lightOnSecondary = Color(0xFFFFFFFF);
  static const Color lightSecondaryContainer = Color(0xFFE2E8F4);
  static const Color lightOnSecondaryContainer = Color(0xFF182033);
  static const Color lightError = Color(0xFFB3261E);
  static const Color lightOnError = Color(0xFFFFFFFF);
  static const Color lightErrorContainer = Color(0xFFFFDAD6);
  static const Color lightOnErrorContainer = Color(0xFF410002);

  // Dark palette
  static const Color darkBackground = Color(0xFF111318);
  static const Color darkSurface = Color(0xFF111318);
  static const Color darkSurfaceContainerLowest = Color(0xFF0D0F13);
  static const Color darkSurfaceContainerLow = Color(0xFF1A1E26);
  static const Color darkSurfaceContainer = Color(0xFF1F242E);
  static const Color darkSurfaceContainerHigh = Color(0xFF252B37);
  static const Color darkSurfaceContainerHighest = Color(0xFF2C3340);
  static const Color darkTextPrimary = Color(0xFFEDF0F5);
  static const Color darkTextSecondary = Color(0xFFA8B3C4);
  static const Color darkOutline = Color(0xFF6F7A8C);
  static const Color darkOutlineVariant = Color(0xFF2B323E);
  static const Color darkPrimary = Color(0xFF8AAEFF);
  static const Color darkOnPrimary = Color(0xFF08245E);
  static const Color darkPrimaryContainer = Color(0xFF1D3A7A);
  static const Color darkOnPrimaryContainer = Color(0xFFDCE5FF);
  static const Color darkTertiary = Color(0xFF5FD5E6);
  static const Color darkOnTertiary = Color(0xFF00363B);
  static const Color darkTertiaryContainer = Color(0xFF0A4B55);
  static const Color darkOnTertiaryContainer = Color(0xFFB8ECF0);
  static const Color darkSecondary = Color(0xFFB4C0D6);
  static const Color darkOnSecondary = Color(0xFF1F2A3D);
  static const Color darkSecondaryContainer = Color(0xFF2A3447);
  static const Color darkOnSecondaryContainer = Color(0xFFDAE3F5);
  static const Color darkError = Color(0xFFFFB4AB);
  static const Color darkOnError = Color(0xFF690005);
  static const Color darkErrorContainer = Color(0xFF93000A);
  static const Color darkOnErrorContainer = Color(0xFFFFDAD6);

  // Semantic status colors
  static const Color lightSuccess = Color(0xFF1F7A4D);
  static const Color lightOnSuccess = Color(0xFFFFFFFF);
  static const Color lightSuccessContainer = Color(0xFFD5F3E2);
  static const Color lightOnSuccessContainer = Color(0xFF063B21);
  static const Color lightWarning = Color(0xFF8A5A00);
  static const Color lightOnWarning = Color(0xFFFFFFFF);
  static const Color lightWarningContainer = Color(0xFFFFE7BD);
  static const Color lightOnWarningContainer = Color(0xFF3F2800);

  static const Color darkSuccess = Color(0xFF5FD29A);
  static const Color darkOnSuccess = Color(0xFF04331C);
  static const Color darkSuccessContainer = Color(0xFF14512F);
  static const Color darkOnSuccessContainer = Color(0xFFC9F5DF);
  static const Color darkWarning = Color(0xFFF3C46B);
  static const Color darkOnWarning = Color(0xFF3F2800);
  static const Color darkWarningContainer = Color(0xFF5E4000);
  static const Color darkOnWarningContainer = Color(0xFFFFE7BD);
}

/// Semantic status colors that are not part of Material's [ColorScheme].
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
  });

  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;

  static const AppSemanticColors light = AppSemanticColors(
    success: AppColors.lightSuccess,
    onSuccess: AppColors.lightOnSuccess,
    successContainer: AppColors.lightSuccessContainer,
    onSuccessContainer: AppColors.lightOnSuccessContainer,
    warning: AppColors.lightWarning,
    onWarning: AppColors.lightOnWarning,
    warningContainer: AppColors.lightWarningContainer,
    onWarningContainer: AppColors.lightOnWarningContainer,
  );

  static const AppSemanticColors dark = AppSemanticColors(
    success: AppColors.darkSuccess,
    onSuccess: AppColors.darkOnSuccess,
    successContainer: AppColors.darkSuccessContainer,
    onSuccessContainer: AppColors.darkOnSuccessContainer,
    warning: AppColors.darkWarning,
    onWarning: AppColors.darkOnWarning,
    warningContainer: AppColors.darkWarningContainer,
    onWarningContainer: AppColors.darkOnWarningContainer,
  );

  @override
  AppSemanticColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
  }) {
    return AppSemanticColors(
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      onSuccessContainer: Color.lerp(
        onSuccessContainer,
        other.onSuccessContainer,
        t,
      )!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      onWarningContainer: Color.lerp(
        onWarningContainer,
        other.onWarningContainer,
        t,
      )!,
    );
  }
}

extension AppThemeContext on BuildContext {
  /// Convenience accessors for the NitroTorrent theme tokens.
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  TextTheme get textTheme => Theme.of(this).textTheme;
  AppSemanticColors get semanticColors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.light;
}
