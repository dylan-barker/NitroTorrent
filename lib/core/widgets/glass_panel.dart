import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_glass.dart';
import '../theme/app_spacing.dart';

/// Frosted, translucent surface used by the app's cards, sidebars and bars.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.borderRadius = AppRadius.cardBorder,
    this.padding = EdgeInsets.zero,
    this.blurSigma = 18,
    this.showShadow = true,
    this.chrome = false,
    this.border,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;
  final double blurSigma;
  final bool showShadow;

  /// Uses the more transparent chrome tint instead of the card tint.
  final bool chrome;

  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final tokens = AppGlassTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final top = chrome ? tokens.chromeTop : tokens.panelTop;
    final bottom = chrome ? tokens.chromeBottom : tokens.panelBottom;
    final borderColor = chrome ? tokens.chromeBorder : tokens.panelBorder;

    Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[top, bottom],
        ),
        border: border ?? Border.all(color: borderColor),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      Colors.white.withValues(alpha: isDark ? 0.05 : 0.18),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[
                      tokens.panelHighlight,
                      tokens.panelHighlight.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );

    if (blurSigma > 0) {
      surface = ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: surface,
        ),
      );
    } else {
      surface = ClipRRect(borderRadius: borderRadius, child: surface);
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: showShadow
            ? <BoxShadow>[
                BoxShadow(
                  color: tokens.panelShadow,
                  blurRadius: 28,
                  offset: const Offset(0, 14),
                ),
              ]
            : null,
      ),
      child: surface,
    );
  }
}
