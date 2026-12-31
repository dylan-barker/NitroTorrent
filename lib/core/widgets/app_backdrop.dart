import 'package:flutter/material.dart';

import '../theme/app_glass.dart';

/// Ambient, static backdrop behind the whole app's translucent surfaces.
///
/// The colors stay soft so text remains readable through the glass panels.
class AppBackdrop extends StatelessWidget {
  const AppBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = AppGlassTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return RepaintBoundary(
      child: IgnorePointer(
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[tokens.backdropStart, tokens.backdropEnd],
                  ),
                ),
              ),
              Positioned(
                top: -300,
                left: -240,
                width: 820,
                height: 820,
                child: _Glow(color: tokens.backdropBlue),
              ),
              Positioned(
                top: -260,
                right: -260,
                width: 760,
                height: 760,
                child: _Glow(color: tokens.backdropCyan),
              ),
              Positioned(
                bottom: -320,
                right: -180,
                width: 860,
                height: 860,
                child: _Glow(color: tokens.backdropViolet),
              ),
              Positioned(
                bottom: -300,
                left: -260,
                width: 760,
                height: 760,
                child: _Glow(color: tokens.backdropTeal),
              ),
              Positioned(
                top: -260,
                left: -80,
                right: -80,
                height: 620,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.center,
                      radius: 0.72,
                      colors: <Color>[
                        Colors.white.withValues(alpha: isDark ? 0.06 : 0.45),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 1.15,
                    colors: <Color>[
                      Colors.transparent,
                      tokens.backdropEnd.withValues(alpha: isDark ? 0.5 : 0.3),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: <Color>[color, color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}
