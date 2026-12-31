import 'package:flutter/material.dart';

/// Palette for the app's liquid-glass surfaces and ambient backdrop.
///
/// The tokens are deliberately separate from [ColorScheme]: glass needs
/// alpha-aware values that still keep text readable over the backdrop.
@immutable
class AppGlassTokens {
  const AppGlassTokens({
    required this.backdropStart,
    required this.backdropEnd,
    required this.backdropBlue,
    required this.backdropCyan,
    required this.backdropViolet,
    required this.backdropTeal,
    required this.panelTop,
    required this.panelBottom,
    required this.panelBorder,
    required this.panelHighlight,
    required this.panelShadow,
    required this.chromeTop,
    required this.chromeBottom,
    required this.chromeBorder,
  });

  final Color backdropStart;
  final Color backdropEnd;
  final Color backdropBlue;
  final Color backdropCyan;
  final Color backdropViolet;
  final Color backdropTeal;
  final Color panelTop;
  final Color panelBottom;
  final Color panelBorder;
  final Color panelHighlight;
  final Color panelShadow;
  final Color chromeTop;
  final Color chromeBottom;
  final Color chromeBorder;

  static const AppGlassTokens light = AppGlassTokens(
    backdropStart: Color(0xFFF8FBFF),
    backdropEnd: Color(0xFFE6EEFF),
    backdropBlue: Color(0x3D558AFF),
    backdropCyan: Color(0x3857DFFF),
    backdropViolet: Color(0x2EB59CFF),
    backdropTeal: Color(0x2672E2CF),
    panelTop: Color(0xD9FFFFFF),
    panelBottom: Color(0xA6F0F6FF),
    panelBorder: Color(0xCCFFFFFF),
    panelHighlight: Color(0xE6FFFFFF),
    panelShadow: Color(0x2631538F),
    chromeTop: Color(0xBFFFFFFF),
    chromeBottom: Color(0x80FFFFFF),
    chromeBorder: Color(0x1F31538F),
  );

  static const AppGlassTokens dark = AppGlassTokens(
    backdropStart: Color(0xFF0A1428),
    backdropEnd: Color(0xFF03050B),
    backdropBlue: Color(0x662F5BFF),
    backdropCyan: Color(0x3D24D7FF),
    backdropViolet: Color(0x4D7B4DFF),
    backdropTeal: Color(0x2E19C7A8),
    panelTop: Color(0xB51C293E),
    panelBottom: Color(0x800E1728),
    panelBorder: Color(0x33CFE0FF),
    panelHighlight: Color(0x33FFFFFF),
    panelShadow: Color(0x66000000),
    chromeTop: Color(0x73111D30),
    chromeBottom: Color(0x400A1120),
    chromeBorder: Color(0x24FFFFFF),
  );

  static AppGlassTokens of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }
}
