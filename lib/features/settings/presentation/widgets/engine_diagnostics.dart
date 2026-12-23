import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../../data/torrent_engine/engine_probe.dart';

/// Reports engine initialization status, capabilities and limitations.
class EngineDiagnostics extends ConsumerWidget {
  const EngineDiagnostics({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(engineCapabilitiesProvider);

    return capabilities.when(
      loading: () => const _EngineLoading(),
      error: (error, stackTrace) => _EngineFailure(
        message: 'Could not check the engine: $error',
        onRetry: () => ref.invalidate(engineCapabilitiesProvider),
      ),
      data: (result) => _EngineReport(
        capabilities: result,
        onRetry: () => ref.invalidate(engineCapabilitiesProvider),
      ),
    );
  }
}

class _EngineLoading extends StatelessWidget {
  const _EngineLoading();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: <Widget>[
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: AppSpacing.md),
            Text('Checking engine…', style: context.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _EngineFailure extends StatelessWidget {
  const _EngineFailure({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.error_outline_rounded,
                  color: colors.error,
                  size: 22,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    message,
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            SecondaryButton(
              label: 'Retry',
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

class _EngineReport extends StatelessWidget {
  const _EngineReport({required this.capabilities, required this.onRetry});

  final EngineCapabilities capabilities;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;
    final semanticColors = context.semanticColors;
    final ready = capabilities.isReady;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                ready
                    ? Icons.check_circle_outline_rounded
                    : Icons.warning_amber_rounded,
                color: ready ? semanticColors.success : semanticColors.warning,
                size: 22,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      ready ? 'Engine initialized' : 'Engine unavailable',
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ready
                          ? 'melon_libtorrent on ${capabilities.platform} · '
                                'libtorrent ${capabilities.libraryVersion ?? 'unknown'}'
                          : capabilities.error ?? 'Engine is not initialized.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!ready) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            SecondaryButton(
              label: 'Retry',
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
            ),
          ],
          if (capabilities.supportedFeatures.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            Text('Available', style: textTheme.labelMedium),
            const SizedBox(height: AppSpacing.sm),
            ...capabilities.supportedFeatures.map(
              (feature) => _FeatureRow(feature: feature, supported: true),
            ),
          ],
          if (capabilities.unsupportedFeatures.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            Text('Not provided by the engine', style: textTheme.labelMedium),
            const SizedBox(height: AppSpacing.sm),
            ...capabilities.unsupportedFeatures.map(
              (feature) => _FeatureRow(feature: feature, supported: false),
            ),
          ],
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.feature, required this.supported});

  final EngineFeature feature;
  final bool supported;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final textTheme = context.textTheme;
    final semanticColors = context.semanticColors;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              supported ? Icons.check_rounded : Icons.remove_rounded,
              size: 18,
              color: supported
                  ? semanticColors.success
                  : colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  feature.label,
                  style: textTheme.bodyMedium?.copyWith(
                    color: supported
                        ? colors.onSurface
                        : colors.onSurfaceVariant,
                  ),
                ),
                if (feature.note != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(feature.note!, style: textTheme.bodySmall),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
