import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/core/theme/app_colors.dart';
import 'package:nitro_torrent/core/theme/app_theme.dart';

double _contrastRatio(Color foreground, Color background) {
  final first = foreground.computeLuminance();
  final second = background.computeLuminance();
  final lighter = math.max(first, second);
  final darker = math.min(first, second);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('AppTheme', () {
    test('builds light and dark Material 3 themes with semantic tokens', () {
      final light = AppTheme.light();
      final dark = AppTheme.dark();

      expect(light.useMaterial3, isTrue);
      expect(dark.useMaterial3, isTrue);
      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);

      expect(light.scaffoldBackgroundColor, AppColors.lightBackground);
      expect(dark.scaffoldBackgroundColor, AppColors.darkBackground);
      expect(light.colorScheme.primary, AppColors.lightPrimary);
      expect(dark.colorScheme.primary, AppColors.darkPrimary);

      expect(light.extension<AppSemanticColors>(), AppSemanticColors.light);
      expect(dark.extension<AppSemanticColors>(), AppSemanticColors.dark);
    });

    test('text roles match the design scale', () {
      for (final theme in <ThemeData>[AppTheme.light(), AppTheme.dark()]) {
        final text = theme.textTheme;
        expect(text.headlineSmall?.fontSize, 24);
        expect(text.headlineSmall?.fontWeight, FontWeight.w600);
        expect(text.titleLarge?.fontSize, 18);
        expect(text.titleMedium?.fontSize, 16);
        expect(text.bodyMedium?.fontSize, 14);
        expect(text.bodySmall?.fontSize, 12.5);
        expect(text.labelLarge?.fontWeight, FontWeight.w600);
      }
    });

    test('primary, body, and status colors meet WCAG AA contrast', () {
      for (final theme in <ThemeData>[AppTheme.light(), AppTheme.dark()]) {
        final colors = theme.colorScheme;
        final semantic = theme.extension<AppSemanticColors>()!;
        final surface = theme.scaffoldBackgroundColor;

        expect(
          _contrastRatio(colors.onPrimary, colors.primary),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(colors.onSurface, surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(colors.onSurfaceVariant, surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(semantic.success, surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(semantic.warning, surface),
          greaterThanOrEqualTo(4.5),
        );
        // Card surfaces must keep body text readable too.
        expect(
          _contrastRatio(colors.onSurface, colors.surfaceContainerLow),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(colors.onSurfaceVariant, colors.surfaceContainerLow),
          greaterThanOrEqualTo(4.5),
        );
      }
    });
  });
}
