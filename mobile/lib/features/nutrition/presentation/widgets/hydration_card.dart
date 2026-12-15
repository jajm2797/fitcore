import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';

/// Compact hydration telemetry card with quick +250 ml and +500 ml chips.
class HydrationCard extends StatelessWidget {
  const HydrationCard({
    super.key,
    required this.consumedMl,
    required this.targetMl,
    required this.isMutating,
    required this.onQuickAdd,
    this.onReminderSettingsTap,
  });

  final int consumedMl;
  final int targetMl;
  final bool isMutating;
  final ValueChanged<int> onQuickAdd;
  final VoidCallback? onReminderSettingsTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final progress =
        targetMl > 0 ? (consumedMl / targetMl).clamp(0.0, 1.0) : 0.0;
    final goalMet = targetMl > 0 && consumedMl >= targetMl;
    final duration = AppMotion.resolve(context, AppMotion.medium);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(
          color: goalMet ? palette.secondary : palette.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: AppSpacing.xl,
                height: AppSpacing.xl,
                decoration: BoxDecoration(
                  color: palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppRadii.readout),
                  border: Border.all(color: palette.border),
                ),
                child: ExcludeSemantics(
                  child: Icon(
                    Icons.water_drop_rounded,
                    color: palette.hydration,
                    size: AppIconSize.sm,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('Hidratación', style: theme.textTheme.titleMedium),
                        if (goalMet) ...[
                          const SizedBox(width: AppSpacing.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.secondarySoft,
                              borderRadius: BorderRadius.circular(AppRadii.pill),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: AppIconSize.xs,
                                  color: palette.secondary,
                                ),
                                const SizedBox(width: AppSpacing.xxs),
                                Text(
                                  'Meta cumplida',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: palette.secondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      '$consumedMl / $targetMl ml',
                      style: AppTheme.tabularFigures(
                        theme.textTheme.bodyMedium?.copyWith(
                          color: palette.hydration,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (onReminderSettingsTap != null)
                IconButton(
                  onPressed: isMutating ? null : onReminderSettingsTap,
                  tooltip: 'Recordatorios de agua',
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  icon: Icon(
                    Icons.notifications_active_outlined,
                    color: palette.textSecondary,
                    size: AppIconSize.sm,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: progress),
            duration: duration,
            curve: AppMotion.standardCurve,
            builder: (context, animatedValue, _) {
              return Semantics(
                label: 'Hidratación: $consumedMl de $targetMl ml',
                value: '${(progress * 100).round()} %',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: LinearProgressIndicator(
                    value: animatedValue,
                    minHeight: AppSpacing.xs,
                    backgroundColor: palette.surfaceMuted,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      palette.hydration,
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _QuickWaterChip(
                  label: '+250 ml',
                  enabled: !isMutating,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onQuickAdd(250);
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _QuickWaterChip(
                  label: '+500 ml',
                  enabled: !isMutating,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onQuickAdd(500);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickWaterChip extends StatelessWidget {
  const _QuickWaterChip({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(color: palette.borderStrong),
          ),
          child: Text(
            label,
            style: AppTheme.tabularFigures(
              theme.textTheme.labelMedium?.copyWith(
                color: enabled ? palette.textPrimary : palette.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
