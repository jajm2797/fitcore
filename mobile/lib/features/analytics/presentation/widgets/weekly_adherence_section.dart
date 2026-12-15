import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/entities/analytics_entities.dart';

/// Weekly adherence summary card and plateau alert banner on the "Progreso" tab.
class WeeklyAdherenceSection extends StatelessWidget {
  const WeeklyAdherenceSection({
    super.key,
    required this.report,
  });

  final WeeklyAdherenceReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final motionDuration = AppMotion.resolve(context, AppMotion.medium);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (report.plateau.triggered) ...[
          _PlateauAlertBanner(plateau: report.plateau),
          const SizedBox(height: AppSpacing.md),
        ],
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: AppSpacing.iconBoxSm,
                    height: AppSpacing.iconBoxSm,
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft,
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                    child: const Icon(
                      Icons.insights_rounded,
                      color: AppColors.accent,
                      size: AppIconSize.sm,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Resumen semanal y adherencia',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Últimos 7 días (${report.startDate} – ${report.endDate})',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _AdherenceBarRow(
                label: 'Calorías',
                pct: report.calorieAdherencePct,
                color: AppColors.accent,
                duration: motionDuration,
              ),
              const SizedBox(height: AppSpacing.sm),
              _AdherenceBarRow(
                label: 'Hidratación',
                pct: report.hydrationAdherencePct,
                color: AppColors.macroFat,
                duration: motionDuration,
              ),
              const SizedBox(height: AppSpacing.sm),
              _AdherenceBarRow(
                label:
                    'Entrenamiento (${report.trainingSessionsCompleted}/${report.trainingSessionsPlanned} sesiones)',
                pct: report.trainingAdherencePct,
                color: AppColors.secondary,
                duration: motionDuration,
              ),
              if (report.wearableSummary.daysSynced > 0) ...[
                const SizedBox(height: AppSpacing.md),
                const Divider(color: AppColors.border, height: 1),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: _WearableAvgChip(
                        icon: Icons.directions_walk_rounded,
                        label: 'Pasos prom.',
                        value: '${report.wearableSummary.avgSteps}',
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: _WearableAvgChip(
                        icon: Icons.local_fire_department_rounded,
                        label: 'Kcal activas',
                        value:
                            '${report.wearableSummary.avgActiveCalories.round()}',
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: _WearableAvgChip(
                        icon: Icons.bedtime_rounded,
                        label: 'Sueño prom.',
                        value: _formatSleep(
                          report.wearableSummary.avgSleepMinutes,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static String _formatSleep(int? minutes) {
    if (minutes == null || minutes <= 0) return '—';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }
}

class _PlateauAlertBanner extends StatelessWidget {
  const _PlateauAlertBanner({required this.plateau});

  final PlateauAlert plateau;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deltaStr = plateau.weightDeltaKg != null
        ? '${plateau.weightDeltaKg! >= 0 ? "+" : ""}${plateau.weightDeltaKg!.toStringAsFixed(2)} kg'
        : 'estable';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.warning),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.warning,
            size: AppIconSize.md,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Alerta de estancamiento',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppColors.warning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Tu peso varió $deltaStr en los últimos 14 días con '
                  '${plateau.calorieAdherencePct.toStringAsFixed(0)}% de adherencia calórica. '
                  'Considera ajustar tu objetivo o aumentar tu gasto diario.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textPrimary,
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

class _AdherenceBarRow extends StatelessWidget {
  const _AdherenceBarRow({
    required this.label,
    required this.pct,
    required this.color,
    required this.duration,
  });

  final String label;
  final double pct;
  final Color color;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clamped = pct.clamp(0, 100) / 100.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            Text(
              '${pct.round()}%',
              style: AppTheme.tabularFigures(
                theme.textTheme.labelLarge?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: clamped),
            duration: duration,
            curve: AppMotion.standardCurve,
            builder: (context, value, _) {
              return LinearProgressIndicator(
                value: value,
                minHeight: AppSpacing.xs,
                backgroundColor: AppColors.surfaceMuted,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _WearableAvgChip extends StatelessWidget {
  const _WearableAvgChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.readout),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: AppIconSize.xs,
                color: AppColors.secondary,
              ),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTheme.tabularFigures(
              theme.textTheme.titleSmall?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
