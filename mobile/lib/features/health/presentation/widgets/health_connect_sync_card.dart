import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../domain/entities/health_daily_metric.dart';
import '../bloc/health_sync_bloc.dart';

/// Card on the "Hoy" tab displaying Health Connect wearable metrics and sync trigger.
class HealthConnectSyncCard extends StatelessWidget {
  const HealthConnectSyncCard({
    super.key,
    this.onMetricsSaved,
  });

  final VoidCallback? onMetricsSaved;

  Future<void> _openManualEntrySheet(
    BuildContext context,
    HealthDailyMetric? existing,
  ) async {
    HapticFeedback.lightImpact();
    final healthBloc = context.read<HealthSyncBloc>();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider<HealthSyncBloc>.value(
        value: healthBloc,
        child: _ManualHealthMetricSheet(existing: existing),
      ),
    );
    if (saved == true && context.mounted) {
      onMetricsSaved?.call();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Métricas del wearable guardadas'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return BlocConsumer<HealthSyncBloc, HealthSyncState>(
      listenWhen: (prev, curr) =>
          prev.status == HealthSyncUiStatus.syncing &&
          curr.status == HealthSyncUiStatus.synced,
      listener: (_, _) => onMetricsSaved?.call(),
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
                              ? '${metric.sourceApp == "manual" ? "Manual" : "Health Connect"} · ${metric.steps} pasos hoy'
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
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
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
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    child: OutlinedButton.icon(
                      key: const ValueKey<String>('health_manual_entry_button'),
                      onPressed: state.isBusy
                          ? null
                          : () => _openManualEntrySheet(context, metric),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, AppSpacing.minTouchTarget),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xs,
                        ),
                        foregroundColor: palette.textPrimary,
                        side: BorderSide(color: palette.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadii.control),
                        ),
                      ),
                      icon: const Icon(
                        Icons.edit_note_rounded,
                        size: AppIconSize.sm,
                      ),
                      label: const Text('Cargar manual'),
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

class _ManualHealthMetricSheet extends StatefulWidget {
  const _ManualHealthMetricSheet({this.existing});

  final HealthDailyMetric? existing;

  @override
  State<_ManualHealthMetricSheet> createState() =>
      _ManualHealthMetricSheetState();
}

class _ManualHealthMetricSheetState extends State<_ManualHealthMetricSheet> {
  late final TextEditingController _stepsCtrl;
  late final TextEditingController _kcalCtrl;
  late final TextEditingController _hrCtrl;
  late final TextEditingController _sleepHoursCtrl;
  late final TextEditingController _sleepMinsCtrl;
  String? _validationError;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _stepsCtrl = TextEditingController(
      text: e != null ? '${e.steps}' : '',
    );
    _kcalCtrl = TextEditingController(
      text: e != null ? '${e.activeCalories.round()}' : '',
    );
    _hrCtrl = TextEditingController(
      text: e?.avgHeartRate != null ? '${e!.avgHeartRate}' : '',
    );
    final sleepMins = e?.sleepMinutes;
    _sleepHoursCtrl = TextEditingController(
      text: sleepMins != null ? '${sleepMins ~/ 60}' : '',
    );
    _sleepMinsCtrl = TextEditingController(
      text: sleepMins != null ? '${sleepMins % 60}' : '',
    );
  }

  @override
  void dispose() {
    _stepsCtrl.dispose();
    _kcalCtrl.dispose();
    _hrCtrl.dispose();
    _sleepHoursCtrl.dispose();
    _sleepMinsCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final steps = int.tryParse(_stepsCtrl.text.trim());
    if (steps == null || steps < 0 || steps > 200000) {
      setState(() {
        _validationError = 'Ingresa una cantidad válida de pasos (0 a 200 000).';
      });
      return;
    }

    final kcal = double.tryParse(
      _kcalCtrl.text.trim().replaceAll(',', '.'),
    );
    if (kcal == null || kcal < 0 || kcal > 15000) {
      setState(() {
        _validationError =
            'Ingresa calorías activas válidas (0 a 15 000 kcal).';
      });
      return;
    }

    int? hr;
    final hrRaw = _hrCtrl.text.trim();
    if (hrRaw.isNotEmpty) {
      hr = int.tryParse(hrRaw);
      if (hr == null || hr < 30 || hr > 240) {
        setState(() {
          _validationError =
              'El ritmo cardíaco promedio debe estar entre 30 y 240 lpm.';
        });
        return;
      }
    }

    int? totalSleepMins;
    final hRaw = _sleepHoursCtrl.text.trim();
    final mRaw = _sleepMinsCtrl.text.trim();
    if (hRaw.isNotEmpty || mRaw.isNotEmpty) {
      final h = hRaw.isEmpty ? 0 : int.tryParse(hRaw);
      final m = mRaw.isEmpty ? 0 : int.tryParse(mRaw);
      if (h == null || m == null || h < 0 || h > 24 || m < 0 || m > 59) {
        setState(() {
          _validationError = 'Ingresa un tiempo de sueño válido (0–24 h, 0–59 min).';
        });
        return;
      }
      totalSleepMins = h * 60 + m;
      if (totalSleepMins > 1440) {
        setState(() {
          _validationError = 'El sueño diario no puede superar 24 horas.';
        });
        return;
      }
    }

    setState(() {
      _validationError = null;
      _submitted = true;
    });
    HapticFeedback.mediumImpact();
    context.read<HealthSyncBloc>().add(
          HealthManualMetricSubmitted(
            steps: steps,
            activeCalories: kcal,
            avgHeartRate: hr,
            sleepMinutes: totalSleepMins,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return BlocConsumer<HealthSyncBloc, HealthSyncState>(
      listener: (context, state) {
        if (_submitted && state.status == HealthSyncUiStatus.synced && mounted) {
          Navigator.of(context).pop(true);
        } else if (_submitted &&
            state.status == HealthSyncUiStatus.error &&
            mounted) {
          setState(() => _submitted = false);
        }
      },
      builder: (context, state) {
        final isSaving = state.isBusy;
        return Material(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.card),
          ),
          clipBehavior: Clip.antiAlias,
          child: FitCoreBottomSheetContainer(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Carga manual de actividad',
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'Registra tus métricas de hoy desde tu reloj o anillo.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (_validationError != null) ...[
                    InlineErrorBanner(message: _validationError!),
                    const SizedBox(height: AppSpacing.md),
                  ] else if (state.status == HealthSyncUiStatus.error &&
                      state.message != null) ...[
                    InlineErrorBanner(message: state.message!),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey<String>('manual_health_steps'),
                          controller: _stepsCtrl,
                          enabled: !isSaving,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Pasos',
                            hintText: '8500',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: TextField(
                          key: const ValueKey<String>('manual_health_kcal'),
                          controller: _kcalCtrl,
                          enabled: !isSaving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Calorías activas',
                            suffixText: 'kcal',
                            hintText: '420',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    key: const ValueKey<String>('manual_health_hr'),
                    controller: _hrCtrl,
                    enabled: !isSaving,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Ritmo cardíaco promedio (opcional)',
                      suffixText: 'lpm',
                      hintText: '68',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey<String>(
                            'manual_health_sleep_hours',
                          ),
                          controller: _sleepHoursCtrl,
                          enabled: !isSaving,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Sueño · horas (opc.)',
                            suffixText: 'h',
                            hintText: '7',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: TextField(
                          key: const ValueKey<String>(
                            'manual_health_sleep_mins',
                          ),
                          controller: _sleepMinsCtrl,
                          enabled: !isSaving,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Minutos (opc.)',
                            suffixText: 'min',
                            hintText: '30',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    key: const ValueKey<String>('manual_health_submit_button'),
                    onPressed: isSaving ? null : _submit,
                    child: isSaving
                        ? const SizedBox(
                            width: AppIconSize.spinner,
                            height: AppIconSize.spinner,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Guardar métricas'),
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
