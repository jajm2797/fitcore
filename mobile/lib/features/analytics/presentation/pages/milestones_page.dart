import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/entities/analytics_entities.dart';

/// Two side-by-side summary cards on Progreso for current streak and unlocked badges.
class MilestonesSummaryRow extends StatelessWidget {
  const MilestonesSummaryRow({
    super.key,
    required this.report,
    required this.onTap,
  });

  final MilestonesReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final weekDays = report.weekDays.length == 7
        ? report.weekDays
        : const [false, false, false, false, false, false, false];

    return Row(
      children: [
        Expanded(
          child: Material(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadii.card),
            child: InkWell(
              key: const ValueKey<String>('streak_summary_card'),
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              borderRadius: BorderRadius.circular(AppRadii.card),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: palette.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.local_fire_department_rounded,
                          size: AppIconSize.sm,
                          color: palette.accent,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            'Días de racha',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${report.currentStreak}',
                      style: AppTheme.tabularFigures(
                        theme.textTheme.headlineMedium?.copyWith(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: weekDays.map((active) {
                        return Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: active
                                ? palette.accent
                                : palette.surfaceMuted,
                          ),
                        );
                      }).toList(growable: false),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Material(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadii.card),
            child: InkWell(
              key: const ValueKey<String>('badges_summary_card'),
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              borderRadius: BorderRadius.circular(AppRadii.card),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: palette.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.military_tech_rounded,
                          size: AppIconSize.sm,
                          color: palette.secondary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            'Insignias ganadas',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${report.unlockedCount} / ${report.totalCount}',
                      style: AppTheme.tabularFigures(
                        theme.textTheme.headlineMedium?.copyWith(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Icon(
                          Icons.emoji_events_outlined,
                          size: AppIconSize.xs,
                          color: palette.secondary,
                        ),
                        const SizedBox(width: AppSpacing.xxs),
                        Expanded(
                          child: Text(
                            'Ver hitos',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: palette.secondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Full-screen "Hitos" page showing streaks, badge progress bar, and locked/unlocked badges.
class MilestonesPage extends StatelessWidget {
  const MilestonesPage({
    super.key,
    required this.report,
  });

  final MilestonesReport report;

  IconData _categoryIcon(String category) {
    return switch (category) {
      'streak' => Icons.local_fire_department_rounded,
      'hydration' => Icons.water_drop_rounded,
      'nutrition' => Icons.restaurant_rounded,
      'training' => Icons.fitness_center_rounded,
      _ => Icons.military_tech_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final ratio = report.totalCount > 0
        ? (report.unlockedCount / report.totalCount).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        title: const Text('Hitos'),
        backgroundColor: palette.canvas,
        foregroundColor: palette.textPrimary,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: palette.borderStrong),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Racha actual',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: palette.textSecondary,
                            ),
                          ),
                          Text(
                            '${report.currentStreak} días',
                            style: AppTheme.tabularFigures(
                              theme.textTheme.headlineMedium?.copyWith(
                                color: palette.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Mejor racha',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: palette.textSecondary,
                            ),
                          ),
                          Text(
                            '${report.longestStreak} días',
                            style: AppTheme.tabularFigures(
                              theme.textTheme.headlineMedium?.copyWith(
                                color: palette.secondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Progreso de insignias',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    Text(
                      '${report.unlockedCount}/${report.totalCount} Insignias',
                      key: const ValueKey<String>('milestones_progress_label'),
                      style: AppTheme.tabularFigures(
                        theme.textTheme.labelLarge?.copyWith(
                          color: palette.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: AppSpacing.xs,
                    backgroundColor: palette.surfaceMuted,
                    valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: AppSpacing.sm,
              crossAxisSpacing: AppSpacing.sm,
              childAspectRatio: 0.95,
            ),
            itemCount: report.badges.length,
            itemBuilder: (context, index) {
              final badge = report.badges[index];
              final unlocked = badge.unlocked;
              return Container(
                key: ValueKey<String>('badge_card_${badge.id}'),
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: unlocked ? palette.surfaceElevated : palette.surface,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(
                    color: unlocked ? palette.accent : palette.border,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          decoration: BoxDecoration(
                            color: unlocked
                                ? palette.accentSoft
                                : palette.surfaceMuted,
                            borderRadius: BorderRadius.circular(
                              AppRadii.control,
                            ),
                          ),
                          child: Icon(
                            _categoryIcon(badge.category),
                            size: AppIconSize.sm,
                            color: unlocked
                                ? palette.accent
                                : palette.textMuted,
                          ),
                        ),
                        Icon(
                          unlocked
                              ? Icons.verified_rounded
                              : Icons.lock_outline_rounded,
                          size: AppIconSize.sm,
                          color: unlocked
                              ? palette.secondary
                              : palette.textMuted,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      badge.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: unlocked
                            ? palette.textPrimary
                            : palette.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Expanded(
                      child: Text(
                        badge.description,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.textMuted,
                        ),
                      ),
                    ),
                    Text(
                      '${badge.progress}/${badge.target}',
                      style: AppTheme.tabularFigures(
                        theme.textTheme.labelSmall?.copyWith(
                          color: unlocked ? palette.accent : palette.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
