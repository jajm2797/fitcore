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
        final palette = context.palette;

        return FitCoreBottomSheetContainer(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recordatorios de hidratación',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Se pausan automáticamente al completar tu meta diaria.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_validationError != null) ...[
                  InlineErrorBanner(message: _validationError!),
                  const SizedBox(height: AppSpacing.md),
                ] else if (state.errorMessage != null) ...[
                  InlineErrorBanner(message: state.errorMessage!),
                  const SizedBox(height: AppSpacing.md),
                ] else if (_isEnabled && state.permissionDenied) ...[
                  Container(
                    key: const ValueKey<String>(
                      'water_reminder_permission_denied_banner',
                    ),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: palette.accentSoft,
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      border: Border.all(
                        color: palette.warning.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.notifications_off_outlined,
                          color: palette.warning,
                          size: AppIconSize.md,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Permiso de notificaciones denegado. Actívalo en los ajustes de Android para recibir recordatorios.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: palette.border),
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
                            ? palette.secondary
                            : palette.textMuted,
                      ),
                    ),
                    activeThumbColor: palette.hydration,
                    value: _isEnabled,
                    onChanged: isBusy
                        ? null
                        : (val) {
                            HapticFeedback.selectionClick();
                            setState(() => _isEnabled = val);
                            if (val) {
                              context.read<WaterReminderBloc>().add(
                                    const WaterReminderPermissionRequested(),
                                  );
                            }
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
                      selectedColor: palette.accentSoft,
                      backgroundColor: palette.surfaceElevated,
                      side: BorderSide(
                        color: selected ? palette.accent : palette.border,
                      ),
                      labelStyle: AppTheme.tabularFigures(
                        theme.textTheme.labelMedium?.copyWith(
                          color: selected
                              ? palette.accent
                              : palette.textSecondary,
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
                      ? SizedBox(
                          width: AppIconSize.md,
                          height: AppIconSize.md,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: palette.onAccent,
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
    final palette = context.palette;
    return Material(
      color: palette.surfaceElevated,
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
            border: Border.all(color: palette.border),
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
                        color: palette.textMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      timeText,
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
              ExcludeSemantics(
                child: Icon(
                  Icons.schedule_rounded,
                  size: AppIconSize.sm,
                  color: palette.hydration,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
