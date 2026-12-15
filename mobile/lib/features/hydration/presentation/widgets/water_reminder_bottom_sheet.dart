import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../domain/entities/water_reminder.dart';
import '../../domain/repositories/water_reminder_repository.dart';
import '../bloc/water_reminder_bloc.dart';

/// Modal bottom sheet for configuring smart hydration reminders.
class WaterReminderBottomSheet extends StatefulWidget {
  const WaterReminderBottomSheet({
    super.key,
    required this.consumedMl,
    required this.targetMl,
  });

  final int consumedMl;
  final int targetMl;

  @override
  State<WaterReminderBottomSheet> createState() =>
      _WaterReminderBottomSheetState();
}

class _WaterReminderBottomSheetState extends State<WaterReminderBottomSheet> {
  late bool _isEnabled;
  late int _startMinute;
  late int _endMinute;
  late int _intervalMinutes;
  bool _syncedInitial = false;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    const defaults = WaterReminder.defaults();
    _isEnabled = defaults.isEnabled;
    _startMinute = defaults.startMinute;
    _endMinute = defaults.endMinute;
    _intervalMinutes = defaults.intervalMinutes;
  }

  void _syncFromReminder(WaterReminder reminder) {
    if (_syncedInitial) return;
    _syncedInitial = true;
    _isEnabled = reminder.isEnabled;
    _startMinute = reminder.startMinute;
    _endMinute = reminder.endMinute;
    _intervalMinutes = reminder.intervalMinutes;
  }

  Future<void> _pickTime({required bool isStart}) async {
    HapticFeedback.selectionClick();
    final currentMinute = isStart ? _startMinute : _endMinute;
    final initial = TimeOfDay(
      hour: (currentMinute % 1440) ~/ 60,
      minute: currentMinute % 60,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null || !mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    setState(() {
      _validationError = null;
      if (isStart) {
        _startMinute = minutes;
      } else {
        _endMinute = minutes == 0 ? 1440 : minutes;
      }
    });
  }

  void _save() {
    if (_endMinute <= _startMinute) {
      setState(() {
        _validationError =
            'La hora de fin debe ser posterior a la hora de inicio.';
      });
      return;
    }
    HapticFeedback.mediumImpact();
    context.read<WaterReminderBloc>().add(
          WaterReminderSaved(
            params: UpsertWaterReminderParams(
              startMinute: _startMinute,
              endMinute: _endMinute,
              intervalMinutes: _intervalMinutes,
              isEnabled: _isEnabled,
            ),
            consumedMl: widget.consumedMl,
            targetMl: widget.targetMl,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return BlocConsumer<WaterReminderBloc, WaterReminderState>(
      listener: (context, state) {
        if (!state.isLoading && !_syncedInitial) {
          setState(() => _syncFromReminder(state.reminder));
        }
        if (state.savedSuccess && mounted) {
          Navigator.of(context).pop(state.permissionDenied ? 'denied' : 'saved');
        }
      },
      builder: (context, state) {
        if (!state.isLoading && !_syncedInitial) {
          _syncFromReminder(state.reminder);
        }
        final isBusy = state.isLoading || state.isSaving;

        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.lg + bottomInset,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: AppSpacing.xl,
                    height: AppSpacing.xxs,
                    decoration: BoxDecoration(
                      color: AppColors.borderStrong,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Recordatorios de hidratación',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Se pausan automáticamente al completar tu meta diaria.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_validationError != null) ...[
                  InlineErrorBanner(message: _validationError!),
                  const SizedBox(height: AppSpacing.md),
                ] else if (state.errorMessage != null) ...[
                  InlineErrorBanner(message: state.errorMessage!),
                  const SizedBox(height: AppSpacing.md),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Activar recordatorios',
                      style: theme.textTheme.titleMedium,
                    ),
                    subtitle: Text(
                      _isEnabled ? 'Activos en tu ventana' : 'Desactivados',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: _isEnabled
                            ? AppColors.secondary
                            : AppColors.textMuted,
                      ),
                    ),
                    activeThumbColor: AppColors.macroFat,
                    value: _isEnabled,
                    onChanged: isBusy
                        ? null
                        : (val) {
                            HapticFeedback.selectionClick();
                            setState(() => _isEnabled = val);
                          },
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Ventana horaria',
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: _TimePickerTile(
                        label: 'Inicio',
                        timeText: WaterReminder.formatMinute(_startMinute),
                        enabled: !isBusy,
                        onTap: () => _pickTime(isStart: true),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _TimePickerTile(
                        label: 'Fin',
                        timeText: _endMinute == 1440
                            ? '24:00'
                            : WaterReminder.formatMinute(_endMinute),
                        enabled: !isBusy,
                        onTap: () => _pickTime(isStart: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Frecuencia',
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: WaterReminder.allowedIntervals.map((mins) {
                    final selected = _intervalMinutes == mins;
                    return ChoiceChip(
                      label: Text('$mins min'),
                      selected: selected,
                      onSelected: isBusy
                          ? null
                          : (_) {
                              HapticFeedback.selectionClick();
                              setState(() => _intervalMinutes = mins);
                            },
                      selectedColor: AppColors.accentSoft,
                      backgroundColor: AppColors.surfaceElevated,
                      side: BorderSide(
                        color: selected ? AppColors.accent : AppColors.border,
                      ),
                      labelStyle: AppTheme.tabularFigures(
                        theme.textTheme.labelMedium?.copyWith(
                          color: selected
                              ? AppColors.accent
                              : AppColors.textSecondary,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: isBusy ? null : _save,
                  child: state.isSaving
                      ? const SizedBox(
                          width: AppIconSize.md,
                          height: AppIconSize.md,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: AppColors.onAccent,
                          ),
                        )
                      : const Text('Guardar recordatorios'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TimePickerTile extends StatelessWidget {
  const _TimePickerTile({
    required this.label,
    required this.timeText,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final String timeText;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: AppColors.surfaceElevated,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadii.control),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.control),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      timeText,
                      style: AppTheme.tabularFigures(
                        theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.schedule_rounded,
                size: AppIconSize.sm,
                color: AppColors.macroFat,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
