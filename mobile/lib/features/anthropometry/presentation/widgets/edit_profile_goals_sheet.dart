import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../domain/entities/biometrics_entities.dart';
import '../../domain/entities/metabolic_preview_calculator.dart';
import '../../domain/repositories/anthropometry_repository.dart';

/// Callback signature for persisting updated biometric profile and goals.
typedef UpdateProfileGoalsCallback = Future<Either<Failure, BiometricSummary>>
    Function(UpsertBiometricProfileParams params);

/// Modal bottom sheet allowing users to edit their goal, activity level,
/// height, biological sex, or current weight and immediately recalculate
/// BMR, TDEE, daily calorie target, and macro split.
class EditProfileGoalsSheet extends StatefulWidget {
  const EditProfileGoalsSheet({
    super.key,
    required this.currentSummary,
    required this.onSave,
  });

  final BiometricSummary currentSummary;
  final UpdateProfileGoalsCallback onSave;

  @override
  State<EditProfileGoalsSheet> createState() => _EditProfileGoalsSheetState();
}

class _EditProfileGoalsSheetState extends State<EditProfileGoalsSheet> {
  late GoalType _goalType;
  late ActivityLevel _activityLevel;
  late BiologicalSex _biologicalSex;
  late final TextEditingController _heightCtrl;
  late final TextEditingController _weightCtrl;

  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final profile = widget.currentSummary.profile;
    _goalType = profile.goalType;
    _activityLevel = profile.activityLevel;
    _biologicalSex = profile.biologicalSex;
    _heightCtrl = TextEditingController(
      text: profile.heightCm.toStringAsFixed(0),
    );
    _weightCtrl = TextEditingController(
      text: widget.currentSummary.latestWeight.weightKg.toStringAsFixed(1),
    );
  }

  @override
  void dispose() {
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  double get _parsedHeightCm =>
      double.tryParse(_heightCtrl.text.trim().replaceAll(',', '.')) ??
      widget.currentSummary.profile.heightCm;

  double get _parsedWeightKg =>
      double.tryParse(_weightCtrl.text.trim().replaceAll(',', '.')) ??
      widget.currentSummary.latestWeight.weightKg;

  MetabolicMetrics get _livePreview => MetabolicPreviewCalculator.compute(
        birthDate: widget.currentSummary.profile.birthDate,
        sex: _biologicalSex,
        heightCm: _parsedHeightCm.clamp(100.0, 250.0),
        weightKg: _parsedWeightKg.clamp(30.0, 300.0),
        activityLevel: _activityLevel,
        goalType: _goalType,
      );

  Future<void> _submit() async {
    final heightCm = double.tryParse(
      _heightCtrl.text.trim().replaceAll(',', '.'),
    );
    if (heightCm == null || heightCm < 100 || heightCm > 250) {
      setState(() {
        _errorMessage = 'La altura debe estar entre 100 y 250 cm.';
      });
      return;
    }

    final weightKg = double.tryParse(
      _weightCtrl.text.trim().replaceAll(',', '.'),
    );
    if (weightKg == null || weightKg < 30 || weightKg > 300) {
      setState(() {
        _errorMessage = 'El peso debe estar entre 30 y 300 kg.';
      });
      return;
    }

    final prevWeight = widget.currentSummary.latestWeight.weightKg;
    final weightChanged = (weightKg - prevWeight).abs() >= 0.05;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    HapticFeedback.mediumImpact();

    final result = await widget.onSave(
      UpsertBiometricProfileParams(
        birthDate: widget.currentSummary.profile.birthDate,
        biologicalSex: _biologicalSex,
        heightCm: heightCm,
        activityLevel: _activityLevel,
        goalType: _goalType,
        initialWeightKg: weightChanged ? weightKg : null,
      ),
    );

    if (!mounted) return;
    result.fold(
      (failure) {
        setState(() {
          _isSaving = false;
          _errorMessage = failure.message;
        });
      },
      (updated) {
        Navigator.of(context).pop(updated);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final preview = _livePreview;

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
                'Editar metas y perfil',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Recalcula tu gasto diario, calorías objetivo y macros al instante.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (_errorMessage != null) ...[
                InlineErrorBanner(message: _errorMessage!),
                const SizedBox(height: AppSpacing.md),
              ],
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppRadii.readout),
                  border: Border.all(color: palette.borderStrong),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Meta diaria estimada',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${preview.targetCalories}',
                          key: const ValueKey<String>(
                            'edit_profile_preview_calories',
                          ),
                          style: AppTheme.tabularFigures(
                            theme.textTheme.displaySmall?.copyWith(
                              color: palette.accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          'kcal/día',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'TMB ${preview.bmr.round()} · TDEE ${preview.tdee.round()} kcal · '
                      'P ${preview.macros.proteinGrams}g · '
                      'C ${preview.macros.carbsGrams}g · '
                      'G ${preview.macros.fatGrams}g',
                      style: AppTheme.tabularFigures(
                        theme.textTheme.bodySmall?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Objetivo',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: GoalType.values.map((goal) {
                  final selected = _goalType == goal;
                  return ChoiceChip(
                    key: ValueKey<String>('edit_goal_${goal.apiValue}'),
                    label: Text(goal.labelEs),
                    selected: selected,
                    onSelected: _isSaving
                        ? null
                        : (_) {
                            HapticFeedback.selectionClick();
                            setState(() => _goalType = goal);
                          },
                    selectedColor: palette.accentSoft,
                    backgroundColor: palette.surfaceElevated,
                    side: BorderSide(
                      color: selected ? palette.accent : palette.border,
                    ),
                    labelStyle: theme.textTheme.labelMedium?.copyWith(
                      color: selected ? palette.accent : palette.textSecondary,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  );
                }).toList(growable: false),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Nivel de actividad',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: ActivityLevel.values.map((level) {
                  final selected = _activityLevel == level;
                  return ChoiceChip(
                    key: ValueKey<String>('edit_activity_${level.apiValue}'),
                    label: Text(level.labelEs),
                    selected: selected,
                    onSelected: _isSaving
                        ? null
                        : (_) {
                            HapticFeedback.selectionClick();
                            setState(() => _activityLevel = level);
                          },
                    selectedColor: palette.secondarySoft,
                    backgroundColor: palette.surfaceElevated,
                    side: BorderSide(
                      color: selected ? palette.secondary : palette.border,
                    ),
                    labelStyle: theme.textTheme.labelMedium?.copyWith(
                      color:
                          selected ? palette.secondary : palette.textSecondary,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  );
                }).toList(growable: false),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Sexo biológico',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<BiologicalSex>(
                style: SegmentedButton.styleFrom(
                  backgroundColor: palette.surfaceElevated,
                  foregroundColor: palette.textPrimary,
                  selectedBackgroundColor: palette.accentSoft,
                  selectedForegroundColor: palette.accent,
                  side: BorderSide(color: palette.border),
                ),
                segments: BiologicalSex.values
                    .map(
                      (sex) => ButtonSegment<BiologicalSex>(
                        value: sex,
                        label: Text(sex.labelEs),
                      ),
                    )
                    .toList(growable: false),
                selected: <BiologicalSex>{_biologicalSex},
                onSelectionChanged: _isSaving
                    ? null
                    : (selection) {
                        HapticFeedback.selectionClick();
                        setState(() => _biologicalSex = selection.first);
                      },
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey<String>('edit_profile_height'),
                      controller: _heightCtrl,
                      enabled: !_isSaving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Altura',
                        suffixText: 'cm',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: TextField(
                      key: const ValueKey<String>('edit_profile_weight'),
                      controller: _weightCtrl,
                      enabled: !_isSaving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Peso actual',
                        suffixText: 'kg',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                key: const ValueKey<String>('edit_profile_save_button'),
                onPressed: _isSaving ? null : _submit,
                child: _isSaving
                    ? const SizedBox(
                        width: AppIconSize.spinner,
                        height: AppIconSize.spinner,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Guardar cambios'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
