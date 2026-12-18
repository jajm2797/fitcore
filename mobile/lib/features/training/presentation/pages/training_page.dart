import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../data/services/local_rest_timer_notification_service.dart';
import '../../domain/entities/training_entities.dart';
import '../../domain/services/rest_timer_notification_service.dart';
import '../bloc/training_bloc.dart';
import '../widgets/exercise_catalog_sheet.dart';
import '../widgets/rest_countdown_banner.dart';

enum TrainingSection { routine, live, spinning }

/// Training hub page with Weekly Routine planner, Live Progressive Overload
/// session tracker, and Spinning cardio logger.
class TrainingPage extends StatefulWidget {
  const TrainingPage({
    super.key,
    required this.userWeightKg,
    this.onSpinningLogged,
  });

  final double userWeightKg;
  final VoidCallback? onSpinningLogged;

  @override
  State<TrainingPage> createState() => _TrainingPageState();
}

class _TrainingPageState extends State<TrainingPage> {
  static const List<String> _weekdayLabels = [
    'Lun',
    'Mar',
    'Mié',
    'Jue',
    'Vie',
    'Sáb',
    'Dom',
  ];

  TrainingSection _section = TrainingSection.routine;
  int _selectedWeekday = DateTime.now().weekday;

  // Routine editor draft state
  final TextEditingController _routineTitleController = TextEditingController();
  bool _includeDailySpinning = false;
  List<RoutineExerciseSlot> _draftSlots = [];
  int? _hydratedWeekday;

  // Live workout state
  String? _selectedExerciseId;
  WeightUnit _weightUnit = WeightUnit.kg;
  final TextEditingController _repsController =
      TextEditingController(text: '10');
  final TextEditingController _weightController =
      TextEditingController(text: '40');
  final TextEditingController _rpeController = TextEditingController();
  int? _activeRestSeconds;
  int _selectedRestPresetSeconds = 90;
  int _restTimerEpoch = 0;
  late final RestTimerNotificationService _restNotificationService =
      LocalRestTimerNotificationService();

  // Spinning state
  int _spinDurationMinutes = 35;
  int _spinResistance = 6;
  final TextEditingController _spinHrController = TextEditingController();

  @override
  void dispose() {
    _routineTitleController.dispose();
    _repsController.dispose();
    _weightController.dispose();
    _rpeController.dispose();
    _spinHrController.dispose();
    super.dispose();
  }

  void _syncDraftFromState(TrainingState state) {
    if (state.isLoading || _hydratedWeekday == _selectedWeekday) return;
    _hydratedWeekday = _selectedWeekday;
    final routine = state.routineForWeekday(_selectedWeekday);
    if (routine != null) {
      _routineTitleController.text = routine.title;
      _includeDailySpinning = routine.includeDailySpinning;
      _draftSlots = List<RoutineExerciseSlot>.from(routine.exercises);
    } else {
      _routineTitleController.text =
          'Rutina ${_weekdayLabels[_selectedWeekday - 1]}';
      _includeDailySpinning = false;
      _draftSlots = [];
    }
  }

  Future<void> _pickAndAddExercise(BuildContext context) async {
    final bloc = context.read<TrainingBloc>();
    final picked = await showModalBottomSheet<ExerciseItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.card)),
      ),
      builder: (_) => BlocProvider<TrainingBloc>.value(
        value: bloc,
        child: const ExerciseCatalogSheet(),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _draftSlots = [
        ..._draftSlots,
        RoutineExerciseSlot(
          exerciseId: picked.id,
          exercise: picked,
          sortOrder: _draftSlots.length,
          targetSets: 3,
          targetReps: '8-12',
          restSeconds: 90,
        ),
      ];
    });
  }

  Future<void> _saveRoutineDay(BuildContext context) async {
    final title = _routineTitleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa un título para la rutina.')),
      );
      return;
    }
    final completer = Completer<bool>();
    context.read<TrainingBloc>().add(
          TrainingRoutineDaySaved(
            weekday: _selectedWeekday,
            title: title,
            includeDailySpinning: _includeDailySpinning,
            exercises: [
              for (var i = 0; i < _draftSlots.length; i++)
                RoutineExerciseSlotInput(
                  exerciseId: _draftSlots[i].exerciseId,
                  sortOrder: i,
                  targetSets: _draftSlots[i].targetSets,
                  targetReps: _draftSlots[i].targetReps,
                  restSeconds: _draftSlots[i].restSeconds,
                ),
            ],
            resultCompleter: completer,
          ),
        );
    final ok = await completer.future;
    if (ok && context.mounted) {
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Rutina guardada correctamente'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  void _toggleWeightUnit(WeightUnit next) {
    if (next == _weightUnit) return;
    HapticFeedback.selectionClick();
    final current =
        double.tryParse(_weightController.text.trim().replaceAll(',', '.'));
    if (current != null && current >= 0) {
      final converted = convertWeight(current, _weightUnit, next);
      _weightController.text = converted.toStringAsFixed(
        converted.truncateToDouble() == converted ? 0 : 1,
      );
    }
    setState(() => _weightUnit = next);
  }

  Future<void> _logLiveSet(
    BuildContext context,
    TrainingState state,
    String exerciseId,
    int defaultRestSeconds,
  ) async {
    final reps = int.tryParse(_repsController.text.trim());
    final weight =
        double.tryParse(_weightController.text.trim().replaceAll(',', '.'));
    final rpeRaw = _rpeController.text.trim().replaceAll(',', '.');
    final rpe = rpeRaw.isEmpty ? null : double.tryParse(rpeRaw);

    if (reps == null || reps < 1 || reps > 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Repeticiones válidas: 1 a 200.')),
      );
      return;
    }
    if (weight == null || weight < 0 || weight > 1000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Peso válido: 0 a 1000.')),
      );
      return;
    }
    if (rpe != null && (rpe < 1 || rpe > 10)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('RPE válido: 1.0 a 10.0.')),
      );
      return;
    }

    final existingForExercise = (state.activeSession?.sets ?? const [])
        .where((s) => s.exerciseId == exerciseId)
        .length;
    final completer = Completer<bool>();
    context.read<TrainingBloc>().add(
          TrainingSetLogged(
            exerciseId: exerciseId,
            setNumber: existingForExercise + 1,
            reps: reps,
            weightValue: weight,
            weightUnit: _weightUnit,
            rpe: rpe,
            restSeconds: defaultRestSeconds,
            resultCompleter: completer,
          ),
        );
    final ok = await completer.future;
    if (ok && mounted) {
      HapticFeedback.mediumImpact();
      setState(() {
        _activeRestSeconds = defaultRestSeconds;
        _restTimerEpoch += 1;
      });
    }
  }

  Future<void> _submitSpinning(BuildContext context) async {
    final hrRaw = _spinHrController.text.trim();
    final hr = hrRaw.isEmpty ? null : int.tryParse(hrRaw);
    if (hrRaw.isNotEmpty && (hr == null || hr < 40 || hr > 230)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Frecuencia cardíaca promedio válida: 40 a 230 bpm.'),
        ),
      );
      return;
    }

    final completer = Completer<bool>();
    context.read<TrainingBloc>().add(
          TrainingSpinningLogged(
            durationMinutes: _spinDurationMinutes,
            resistanceLevel: _spinResistance,
            avgHeartRate: hr,
            resultCompleter: completer,
          ),
        );
    final ok = await completer.future;
    if (ok && context.mounted) {
      HapticFeedback.lightImpact();
      widget.onSpinningLogged?.call();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Sesión de spinning sincronizada con Hoy'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TrainingBloc, TrainingState>(
      listenWhen: (prev, curr) => prev.isLoading && !curr.isLoading,
      listener: (context, state) {
        _hydratedWeekday = null;
      },
      builder: (context, state) {
        _syncDraftFromState(state);

        return RefreshIndicator(
          color: context.palette.accent,
          backgroundColor: context.palette.surface,
          onRefresh: () async {
            final completer = Completer<void>();
            context.read<TrainingBloc>().add(
                  TrainingLoadRequested(silent: true, completer: completer),
                );
            await completer.future;
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            children: [
              _SectionTabs(
                selected: _section,
                hasActiveSession: state.activeSession != null,
                onChanged: (next) {
                  HapticFeedback.selectionClick();
                  setState(() => _section = next);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              if (state.errorMessage != null) ...[
                _ErrorBanner(message: state.errorMessage!),
                const SizedBox(height: AppSpacing.sm),
              ],
              if (state.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                switch (_section) {
                  TrainingSection.routine => _buildRoutineSection(context, state),
                  TrainingSection.live => _buildLiveSection(context, state),
                  TrainingSection.spinning =>
                    _buildSpinningSection(context, state),
                },
            ],
          ),
        );
      },
    );
  }

  Widget _buildRoutineSection(BuildContext context, TrainingState state) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var day = 1; day <= 7; day++)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: ChoiceChip(
                    label: Text(_weekdayLabels[day - 1]),
                    selected: _selectedWeekday == day,
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _selectedWeekday = day;
                        _hydratedWeekday = null;
                      });
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _routineTitleController,
                decoration: const InputDecoration(
                  labelText: 'Título del día',
                  hintText: 'Ej. Empuje — Pecho y Hombros',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Incluir spinning diario'),
                subtitle: Text(
                  'Recordatorio de cardio al finalizar fuerza',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: context.palette.textSecondary,
                  ),
                ),
                value: _includeDailySpinning,
                onChanged: (v) => setState(() => _includeDailySpinning = v),
              ),
              const SizedBox(height: AppSpacing.xs),
              if (_draftSlots.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Text(
                    'Aún no hay ejercicios asignados para este día.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: context.palette.textMuted,
                    ),
                  ),
                )
              else
                for (var i = 0; i < _draftSlots.length; i++) ...[
                  _RoutineSlotTile(
                    slot: _draftSlots[i],
                    onRemove: () {
                      setState(() {
                        _draftSlots = [
                          for (var j = 0; j < _draftSlots.length; j++)
                            if (j != i) _draftSlots[j],
                        ];
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
              const SizedBox(height: AppSpacing.xs),
              OutlinedButton.icon(
                onPressed: () => _pickAndAddExercise(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Agregar ejercicio'),
              ),
              const SizedBox(height: AppSpacing.sm),
              ElevatedButton(
                onPressed: state.isMutating
                    ? null
                    : () => _saveRoutineDay(context),
                child: const Text('Guardar rutina'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLiveSection(BuildContext context, TrainingState state) {
    final theme = Theme.of(context);
    final session = state.activeSession;
    final todayWeekday = DateTime.now().weekday;
    final todayRoutine = state.routineForWeekday(todayWeekday);

    if (session == null) {
      return _SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Sesión en vivo',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              todayRoutine != null
                  ? 'Hoy toca: ${todayRoutine.title} (${todayRoutine.exercises.length} ejercicios)'
                  : 'No hay rutina programada para hoy. Puedes iniciar una sesión libre.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.palette.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (todayRoutine != null) ...[
              ElevatedButton.icon(
                onPressed: state.isMutating
                    ? null
                    : () {
                        context.read<TrainingBloc>().add(
                              TrainingWorkoutStarted(
                                routineId: todayRoutine.id,
                                title: todayRoutine.title,
                              ),
                            );
                      },
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Iniciar rutina de hoy'),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            OutlinedButton.icon(
              onPressed: state.isMutating
                  ? null
                  : () {
                      context.read<TrainingBloc>().add(
                            const TrainingWorkoutStarted(
                              title: 'Entrenamiento libre',
                            ),
                          );
                    },
              icon: const Icon(Icons.bolt_rounded),
              label: const Text('Iniciar sesión libre'),
            ),
          ],
        ),
      );
    }

    final availableExercises = <ExerciseItem>[
      if (todayRoutine != null)
        for (final slot in todayRoutine.exercises)
          if (slot.exercise != null) slot.exercise!,
      for (final ex in state.exercises)
        if (todayRoutine == null ||
            !todayRoutine.exercises.any((s) => s.exerciseId == ex.id))
          ex,
    ];

    final activeExerciseId = _selectedExerciseId ??
        (availableExercises.isNotEmpty ? availableExercises.first.id : null);
    final activeSlot = todayRoutine?.exercises
        .where((s) => s.exerciseId == activeExerciseId)
        .firstOrNull;
    final restSeconds = activeSlot?.restSeconds ?? _selectedRestPresetSeconds;
    final history = activeExerciseId != null
        ? (state.exerciseHistory[activeExerciseId] ?? const <WorkoutSetLog>[])
        : const <WorkoutSetLog>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_activeRestSeconds != null) ...[
          RestCountdownBanner(
            key: ValueKey<int>(_restTimerEpoch),
            initialSeconds: _activeRestSeconds!,
            notificationService: _restNotificationService,
            onDismiss: () => setState(() => _activeRestSeconds = null),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        _SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.title,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          '${session.sets.length} series registradas',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: context.palette.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: state.isMutating
                        ? null
                        : () async {
                            final completer = Completer<bool>();
                            context.read<TrainingBloc>().add(
                                  TrainingWorkoutFinished(
                                    resultCompleter: completer,
                                  ),
                                );
                            final ok = await completer.future;
                            if (ok && context.mounted) {
                              setState(() => _activeRestSeconds = null);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Sesión finalizada'),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          },
                    child: const Text('Finalizar'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              if (availableExercises.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  initialValue: activeExerciseId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Ejercicio'),
                  items: availableExercises
                      .map(
                        (e) => DropdownMenuItem<String>(
                          value: e.id,
                          child: Text(
                            '${e.name} (${e.muscleGroup.labelEs})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() => _selectedExerciseId = val);
                    context
                        .read<TrainingBloc>()
                        .add(TrainingExerciseHistoryRequested(val));
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  key: const ValueKey<String>('rest_preset_selector'),
                  children: [
                    Text(
                      'Descanso:',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: context.palette.textSecondary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    for (final preset in const [60, 90, 120]) ...[
                      ChoiceChip(
                        label: Text('$preset s'),
                        selected: _selectedRestPresetSeconds == preset,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedRestPresetSeconds = preset);
                        },
                        selectedColor: context.palette.accentSoft,
                        backgroundColor: context.palette.surfaceElevated,
                        side: BorderSide(
                          color: _selectedRestPresetSeconds == preset
                              ? context.palette.accent
                              : context.palette.border,
                        ),
                      ),
                      if (preset != 120) const SizedBox(width: AppSpacing.xs),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                if (history.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: context.palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(AppRadii.readout),
                      border: Border.all(color: context.palette.border),
                    ),
                    child: Text(
                      'Última marca: ${history.first.weightValue} ${history.first.weightUnit.label} × ${history.first.reps} reps',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: context.palette.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _repsController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Reps'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: TextField(
                        controller: _weightController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Peso (${_weightUnit.label})',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    SegmentedButton<WeightUnit>(
                      segments: const [
                        ButtonSegment(
                          value: WeightUnit.kg,
                          label: Text('kg'),
                        ),
                        ButtonSegment(
                          value: WeightUnit.lb,
                          label: Text('lb'),
                        ),
                      ],
                      selected: {_weightUnit},
                      onSelectionChanged: (s) => _toggleWeightUnit(s.first),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: _rpeController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'RPE opcional (1–10)',
                    hintText: 'Ej. 8.5',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ElevatedButton.icon(
                  onPressed: state.isMutating || activeExerciseId == null
                      ? null
                      : () => _logLiveSet(
                            context,
                            state,
                            activeExerciseId,
                            restSeconds,
                          ),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Registrar serie'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSpinningSection(BuildContext context, TrainingState state) {
    final theme = Theme.of(context);
    final hr = int.tryParse(_spinHrController.text.trim());
    final previewCalories = estimateSpinningCaloriesPreview(
      weightKg: widget.userWeightKg,
      durationMinutes: _spinDurationMinutes,
      resistanceLevel: _spinResistance,
      avgHeartRate: hr,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tracker de spinning',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: context.palette.secondarySoft,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(
                      '~${previewCalories.round()} kcal',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: context.palette.secondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Duración: $_spinDurationMinutes min',
                style: theme.textTheme.labelLarge,
              ),
              Slider(
                min: 5,
                max: 120,
                divisions: 23,
                value: _spinDurationMinutes.toDouble().clamp(5, 120),
                onChanged: (v) =>
                    setState(() => _spinDurationMinutes = v.round()),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Resistencia: $_spinResistance / 10',
                style: theme.textTheme.labelLarge,
              ),
              Slider(
                min: 1,
                max: 10,
                divisions: 9,
                value: _spinResistance.toDouble(),
                onChanged: (v) => setState(() => _spinResistance = v.round()),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: _spinHrController,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'FC promedio opcional (bpm)',
                  hintText: 'Ej. 148',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              ElevatedButton.icon(
                onPressed:
                    state.isMutating ? null : () => _submitSpinning(context),
                icon: const Icon(Icons.directions_bike_rounded),
                label: const Text('Registrar spinning'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _SurfaceCard(
          child: Row(
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                color: context.palette.accent,
                size: AppIconSize.lg,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Spinning de hoy',
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      '${state.spinningSummary.totalDurationMinutes} min · ${state.spinningSummary.totalCaloriesBurned.round()} kcal quemadas',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: context.palette.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionTabs extends StatelessWidget {
  const _SectionTabs({
    required this.selected,
    required this.hasActiveSession,
    required this.onChanged,
  });

  final TrainingSection selected;
  final bool hasActiveSession;
  final ValueChanged<TrainingSection> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<TrainingSection>(
      segments: [
        const ButtonSegment<TrainingSection>(
          value: TrainingSection.routine,
          label: Text('Rutina'),
          icon: Icon(Icons.calendar_view_week_rounded),
        ),
        ButtonSegment<TrainingSection>(
          value: TrainingSection.live,
          label: Text(hasActiveSession ? 'En vivo*' : 'En vivo'),
          icon: const Icon(Icons.fitness_center_rounded),
        ),
        const ButtonSegment<TrainingSection>(
          value: TrainingSection.spinning,
          label: Text('Spinning'),
          icon: Icon(Icons.directions_bike_rounded),
        ),
      ],
      selected: {selected},
      onSelectionChanged: (set) => onChanged(set.first),
    );
  }
}

class _RoutineSlotTile extends StatelessWidget {
  const _RoutineSlotTile({
    required this.slot,
    required this.onRemove,
  });

  final RoutineExerciseSlot slot;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: context.palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  slot.exercise?.name ?? 'Ejercicio',
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  '${slot.targetSets} series × ${slot.targetReps} · ${slot.restSeconds}s descanso',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: context.palette.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Quitar ejercicio',
            onPressed: onRemove,
            icon: Icon(Icons.close_rounded, color: context.palette.textMuted),
          ),
        ],
      ),
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: context.palette.border),
      ),
      child: child,
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: context.palette.dangerSoft,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: context.palette.danger),
      ),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: context.palette.danger,
            ),
      ),
    );
  }
}
