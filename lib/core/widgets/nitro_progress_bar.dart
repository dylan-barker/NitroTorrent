import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Rounded progress bar with a soft nitro-streak gradient.
///
/// Keeps a [LinearProgressIndicator] underneath so semantics and animation
/// stay standard while the visible fill picks up the app's accent palette.
class NitroProgressBar extends StatelessWidget {
  const NitroProgressBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 6,
    this.backgroundColor,
    this.semanticsLabel,
    this.semanticsValue,
  });

  final double? value;
  final Color color;
  final double height;
  final Color? backgroundColor;
  final String? semanticsLabel;
  final String? semanticsValue;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final radius = BorderRadius.circular(height);
    final trackColor =
        backgroundColor ??
        colors.surfaceContainerHighest.withValues(alpha: 0.55);

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: radius,
        boxShadow: value == null
            ? null
            : <BoxShadow>[
                BoxShadow(
                  color: color.withValues(alpha: 0.22),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: <Color>[color, Color.lerp(color, Colors.white, 0.32)!],
            ).createShader(bounds);
          },
          child: LinearProgressIndicator(
            value: value,
            minHeight: height,
            color: Colors.white,
            backgroundColor: Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            semanticsLabel: semanticsLabel,
            semanticsValue: semanticsValue,
          ),
        ),
      ),
    );
  }
}
