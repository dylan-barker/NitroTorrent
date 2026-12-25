import 'package:flutter/material.dart';

/// 8pt spacing rhythm from the design brief.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Maximum width for readable single-column content.
  static const double contentMaxWidth = 720;

  /// Wider column for the live transfer dashboard.
  static const double wideContentMaxWidth = 1040;

  /// Detail pages can breathe a little wider than settings forms.
  static const double detailMaxWidth = 880;
}

/// Shared corner radii for cards, controls, and overlays.
abstract final class AppRadius {
  static const double card = 16;
  static const double control = 12;
  static const double dialog = 20;
  static const double sheet = 24;
  static const double pill = 999;

  static const BorderRadius cardBorder = BorderRadius.all(
    Radius.circular(card),
  );
  static const BorderRadius controlBorder = BorderRadius.all(
    Radius.circular(control),
  );
  static const BorderRadius dialogBorder = BorderRadius.all(
    Radius.circular(dialog),
  );
  static const BorderRadius sheetBorder = BorderRadius.vertical(
    top: Radius.circular(sheet),
  );
}

/// Layout breakpoints for adaptive navigation.
abstract final class AppBreakpoints {
  /// Below this width the compact bottom navigation pattern is used.
  static const double compact = 720;

  /// At or above this width the navigation rail expands into a sidebar.
  static const double expandedRail = 1200;
}

/// Short, subtle motion durations used for state and navigation changes.
abstract final class AppDurations {
  static const Duration short = Duration(milliseconds: 160);
  static const Duration medium = Duration(milliseconds: 200);
}
