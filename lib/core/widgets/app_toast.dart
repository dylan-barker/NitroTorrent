import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Kind of app toast; drives its leading icon and accent colour.
enum AppToastKind { info, success, error }

OverlayEntry? _currentToastEntry;

/// Shows a compact toast in the bottom-right corner, hugging its text
/// (max 380px wide) instead of stretching across the window like a SnackBar.
///
/// Only one toast is shown at a time: a new toast replaces the current one.
/// It dismisses itself after a few seconds or via its close button.
void showAppToast(
  BuildContext context,
  String message, {
  AppToastKind kind = AppToastKind.info,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  _currentToastEntry?.remove();
  _currentToastEntry = null;

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => _AppToast(
      message: message,
      kind: kind,
      onDismiss: () {
        if (identical(_currentToastEntry, entry)) _currentToastEntry = null;
        entry.remove();
      },
    ),
  );
  _currentToastEntry = entry;
  overlay.insert(entry);
}

class _AppToast extends StatefulWidget {
  const _AppToast({
    required this.message,
    required this.kind,
    required this.onDismiss,
  });

  final String message;
  final AppToastKind kind;
  final VoidCallback onDismiss;

  @override
  State<_AppToast> createState() => _AppToastState();
}

class _AppToastState extends State<_AppToast> {
  bool _visible = false;
  bool _dismissing = false;
  Timer? _autoDismiss;
  Timer? _removeTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _visible = true);
    });
    _autoDismiss = Timer(const Duration(seconds: 4), _dismiss);
  }

  @override
  void dispose() {
    _autoDismiss?.cancel();
    _removeTimer?.cancel();
    super.dispose();
  }

  void _dismiss() {
    if (_dismissing) return;
    _dismissing = true;
    _autoDismiss?.cancel();
    if (mounted) setState(() => _visible = false);
    _removeTimer = Timer(AppDurations.medium, widget.onDismiss);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final semantic = context.semanticColors;
    final (icon, iconColor) = switch (widget.kind) {
      AppToastKind.success => (
        Icons.check_circle_rounded,
        semantic.successContainer,
      ),
      AppToastKind.error => (
        Icons.error_outline_rounded,
        colors.errorContainer,
      ),
      AppToastKind.info => (
        Icons.info_outline_rounded,
        colors.primaryContainer,
      ),
    };
    final maxWidth = math.min(
      380.0,
      MediaQuery.sizeOf(context).width - AppSpacing.lg * 2,
    );

    return Positioned(
      right: AppSpacing.lg,
      bottom: AppSpacing.lg,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: AnimatedOpacity(
          opacity: _visible ? 1 : 0,
          duration: AppDurations.medium,
          curve: Curves.easeOut,
          child: AnimatedSlide(
            offset: _visible ? Offset.zero : const Offset(0, 0.25),
            duration: AppDurations.medium,
            curve: Curves.easeOut,
            child: Material(
              key: const Key('app-toast'),
              color: colors.inverseSurface,
              elevation: 3,
              shadowColor: colors.shadow,
              borderRadius: AppRadius.controlBorder,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.xs,
                  AppSpacing.sm,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Icon(icon, size: 20, color: iconColor),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Text(
                        widget.message,
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: colors.onInverseSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    IconButton(
                      tooltip: 'Dismiss',
                      iconSize: 18,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      color: colors.onInverseSurface,
                      onPressed: _dismiss,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
