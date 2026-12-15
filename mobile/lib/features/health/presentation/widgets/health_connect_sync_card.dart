import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/entities/health_daily_metric.dart';
import '../bloc/health_sync_bloc.dart';

/// Card on the "Hoy" tab displaying Health Connect wearable metrics and sync trigger.
class HealthConnectSyncCard extends StatelessWidget {
  const HealthConnectSyncCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return BlocBuilder<HealthSyncBloc, HealthSyncState>(
      builder: (context, state) {
        final metric = state.metric;
        return Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: AppSpacing.iconBoxMd,
                    height: AppSpacing.iconBoxMd,
                    decoration: BoxDecoration(
                      color: palette.secondarySoft,
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                    child: Icon(
                      Icons.watch_rounded,
                      color: palette.secondary,
                      size: AppIconSize.md,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reloj y anillo',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          metric != null
                              ? 'Health Connect · ${metric.steps} pasos hoy'
                              : 'Health Connect · pasos, sueño y FC',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    child: FilledButton.tonalIcon(
                      onPressed: state.isBusy
                          ? null
                          : () {
                              HapticFeedback.lightImpact();
                              context
                                  .read<HealthSyncBloc>()
                                  .add(const HealthSyncTriggered());
                            },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, AppSpacing.minTouchTarget),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xs,
                        ),
                        backgroundColor: palette.surfaceElevated,
                        foregroundColor: palette.secondary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadii.control),
                          side: BorderSide(color: palette.border),
                        ),
                      ),
                      icon: state.status == HealthSyncUiStatus.syncing
                          ? SizedBox(
                              width: AppIconSize.spinner,
                              height: AppIconSize.spinner,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: palette.secondary,
                              ),
                            )
                          : const Icon(Icons.sync_rounded, size: AppIconSize.sm),
                      label: Text(
                        state.status == HealthSyncUiStatus.syncing
                            ? 'Sincronizando'
                            : 'Sincronizar',
                      ),
                    ),
                  ),
                ],
              ),
              if (state.message != null &&
                  (state.status == HealthSyncUiStatus.unavailable ||
                      state.status == HealthSyncUiStatus.permissionDenied ||
                      state.status == HealthSyncUiStatus.error)) ...[
                const SizedBox(height: AppSpacing.sm),
                _HealthFallbackBanner(
                  status: state.status,
                  message: state.message!,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              AnimatedSwitcher(
                duration: AppMotion.resolve(context, AppMotion.medium),
                switchInCurve: AppMotion.standardCurve,
                child: _WearableReadoutGrid(
                  key: ValueKey<String>(
                    '${metric?.metricDate ?? "empty"}_${metric?.steps ?? 0}_${metric?.activeCalories ?? 0}',
                  ),
                  metric: metric,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HealthFallbackBanner extends StatelessWidget {
  const _HealthFallbackBanner({
    required this.status,
    required this.message,
  });

  final HealthSyncUiStatus status;
  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isError = status == HealthSyncUiStatus.error;
    final tint = isError ? palette.dangerSoft : palette.accentSoft;
    final accent = isError ? palette.danger : palette.warning;
    final icon = isError
        ? Icons.error_outline_rounded
        : Icons.info_outline_rounded;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppRadii.readout),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(icon, color: accent, size: AppIconSize.sm),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textPrimary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WearableReadoutGrid extends StatelessWidget {
  const _WearableReadoutGrid({
    super.key,
    required this.metric,
  });

  final HealthDailyMetric? metric;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final stepsText = metric != null ? '${metric!.steps}' : '—';
    final kcalText = metric != null
        ? '${metric!.activeCalories.round()} kcal'
        : '—';
    final hrText = metric?.avgHeartRate != null
        ? '${metric!.avgHeartRate} lpm'
        : '—';
    final sleepText = _formatSleep(metric?.sleepMinutes);

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricCell(
                icon: Icons.directions_walk_rounded,
                iconColor: palette.secondary,
                label: 'Pasos',
                value: stepsText,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _MetricCell(
                icon: Icons.local_fire_department_rounded,
                iconColor: palette.accent,
                label: 'Calorías activas',
                value: kcalText,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Expanded(
              child: _MetricCell(
                icon: Icons.favorite_rounded,
                iconColor: palette.macroProtein,
                label: 'Ritmo cardíaco',
                value: hrText,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _MetricCell(
                icon: Icons.bedtime_rounded,
                iconColor: palette.hydration,
                label: 'Sueño',
                value: sleepText,
              ),
            ),
          ],
        ),
      ],
    );
  }

  static String _formatSleep(int? minutes) {
    if (minutes == null || minutes <= 0) return '—';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '${m}m';
    return '${h}h ${m}m';
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.readout),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(icon, color: iconColor, size: AppIconSize.sm),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: palette.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTheme.tabularFigures(
                    theme.textTheme.titleMedium?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
