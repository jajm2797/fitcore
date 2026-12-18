import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../domain/entities/meal_schedule.dart';
import '../bloc/meal_schedule_cubit.dart';

/// Bottom sheet for configuring daily meal schedules and local reminders (`CU-33`).
class MealSchedulesBottomSheet extends StatefulWidget {
  const MealSchedulesBottomSheet({super.key});

  @override
  State<MealSchedulesBottomSheet> createState() =>
      _MealSchedulesBottomSheetState();
}

class _MealSchedulesBottomSheetState extends State<MealSchedulesBottomSheet> {
  Future<void> _pickTime(int index, MealSchedule schedule) async {
    final parts = schedule.scheduledTime.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.isNotEmpty ? parts[0] : '8') ?? 8,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null || !mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    context.read<MealScheduleCubit>().updateScheduleAt(
          index,
          schedule.copyWith(scheduledTime: '$hh:$mm'),
        );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);

    return BlocConsumer<MealScheduleCubit, MealScheduleState>(
      listener: (context, state) {
        if (state.status == MealScheduleStatus.saved) {
          HapticFeedback.mediumImpact();
          Navigator.of(context).pop(true);
        }
      },
      builder: (context, state) {
        final isSaving = state.status == MealScheduleStatus.saving;
        final isLoading =
            state.status == MealScheduleStatus.loading && state.schedules.isEmpty;

        return Material(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.card),
          ),
          clipBehavior: Clip.antiAlias,
          child: FitCoreBottomSheetContainer(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        color: palette.accent,
                        size: AppIconSize.md,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Horarios de comida',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Cerrar',
                      ),
                    ],
                  ),
                  Text(
                    'Activa recordatorios diarios para no olvidar tus comidas principales.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else ...[
                    for (var i = 0; i < state.schedules.length; i++) ...[
                      _MealScheduleRow(
                        index: i,
                        schedule: state.schedules[i],
                        onToggle: (enabled) {
                          HapticFeedback.selectionClick();
                          context.read<MealScheduleCubit>().updateScheduleAt(
                                i,
                                state.schedules[i].copyWith(enabled: enabled),
                              );
                        },
                        onPickTime: () => _pickTime(i, state.schedules[i]),
                      ),
                      if (i < state.schedules.length - 1)
                        const SizedBox(height: AppSpacing.xs),
                    ],
                  ],
                  if (state.errorMessage != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      state.errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.danger,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton.icon(
                    key: const ValueKey<String>('save_meal_schedules_button'),
                    onPressed: isSaving || isLoading
                        ? null
                        : () =>
                            context.read<MealScheduleCubit>().saveSchedules(),
                    icon: isSaving
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: palette.onAccent,
                            ),
                          )
                        : const Icon(Icons.notifications_active_rounded),
                    label: Text(
                      isSaving ? 'Guardando...' : 'Guardar horarios',
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MealScheduleRow extends StatelessWidget {
  const _MealScheduleRow({
    required this.index,
    required this.schedule,
    required this.onToggle,
    required this.onPickTime,
  });

  final int index;
  final MealSchedule schedule;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPickTime;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(
          color: schedule.enabled ? palette.accent : palette.border,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  schedule.label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                InkWell(
                  key: ValueKey<String>('meal_schedule_time_$index'),
                  onTap: onPickTime,
                  borderRadius: BorderRadius.circular(AppRadii.readout),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: AppIconSize.xs,
                          color: palette.accent,
                        ),
                        const SizedBox(width: AppSpacing.xxs),
                        Text(
                          schedule.scheduledTime,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: palette.accent,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Switch(
            key: ValueKey<String>('meal_schedule_switch_$index'),
            value: schedule.enabled,
            onChanged: onToggle,
          ),
        ],
      ),
    );
  }
}
