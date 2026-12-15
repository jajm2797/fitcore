import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/entities/activity_entities.dart';

/// Displays today's logged workouts and physical activities with swipe-to-delete.
class DailyActivitiesSection extends StatelessWidget {
  const DailyActivitiesSection({
    super.key,
    required this.activities,
    required this.totalCaloriesBurned,
    required this.onDeleteActivity,
    this.isMutating = false,
  });

  final List<ActivityLog> activities;
  final double totalCaloriesBurned;
  final Future<bool> Function(String activityId) onDeleteActivity;
  final bool isMutating;

  IconData _iconForType(ActivityType type) {
    return switch (type) {
      ActivityType.strength => Icons.fitness_center_rounded,
      ActivityType.cardio => Icons.directions_run_rounded,
      ActivityType.hiit => Icons.flash_on_rounded,
      ActivityType.walking => Icons.directions_walk_rounded,
      ActivityType.mobility => Icons.self_improvement_rounded,
      ActivityType.sport => Icons.sports_soccer_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Actividades de hoy',
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (totalCaloriesBurned > 0)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xxs,
                ),
                decoration: BoxDecoration(
                  color: context.palette.secondarySoft,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: context.palette.secondary),
                ),
                child: Text(
                  '${totalCaloriesBurned.round()} kcal quemadas',
                  style: AppTheme.tabularFigures(
                    theme.textTheme.labelMedium?.copyWith(
                          color: context.palette.secondary,
                          fontWeight: FontWeight.w700,
                        ) ??
                        TextStyle(color: context.palette.secondary),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (activities.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: context.palette.border),
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.directions_run_rounded,
                    color: context.palette.textMuted,
                    size: AppIconSize.md,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Sin entrenamientos registrados hoy. Usa "Registrar actividad" para sumar gasto activo.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: context.palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Column(
            children: activities
                .map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Dismissible(
                      key: ValueKey<String>('activity_${entry.id}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: AppSpacing.md),
                        decoration: BoxDecoration(
                          color: context.palette.dangerSoft,
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          border: Border.all(color: context.palette.danger),
                        ),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          color: context.palette.danger,
                        ),
                      ),
                      confirmDismiss: (_) {
                        HapticFeedback.mediumImpact();
                        return onDeleteActivity(entry.id);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: context.palette.surface,
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          border: Border.all(color: context.palette.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: AppSpacing.minTouchTarget,
                              height: AppSpacing.minTouchTarget,
                              decoration: BoxDecoration(
                                color: context.palette.secondarySoft,
                                borderRadius:
                                    BorderRadius.circular(AppRadii.control),
                              ),
                              child: ExcludeSemantics(
                                child: Icon(
                                  _iconForType(entry.activityType),
                                  color: context.palette.secondary,
                                  size: AppIconSize.md,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.title,
                                    style: theme.textTheme.titleSmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  Text(
                                    '${entry.activityType.labelEs} • ${entry.durationMinutes} min',
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      color: context.palette.textSecondary,
                                    ),
                                  ),
                                  if (entry.notes != null &&
                                      entry.notes!.isNotEmpty) ...[
                                    const SizedBox(height: AppSpacing.xxs),
                                    Text(
                                      entry.notes!,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: context.palette.textMuted,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '-${entry.caloriesBurned.round()} kcal',
                                  style: AppTheme.tabularFigures(
                                    theme.textTheme.titleSmall?.copyWith(
                                          color: context.palette.secondary,
                                        ) ??
                                        TextStyle(
                                          color: context.palette.secondary,
                                        ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Eliminar actividad',
                                  constraints: const BoxConstraints(
                                    minWidth: AppSpacing.minTouchTarget,
                                    minHeight: AppSpacing.minTouchTarget,
                                  ),
                                  onPressed: isMutating
                                      ? null
                                      : () => onDeleteActivity(entry.id),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    size: AppIconSize.sm,
                                    color: context.palette.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
                .toList(growable: false),
          ),
      ],
    );
  }
}
