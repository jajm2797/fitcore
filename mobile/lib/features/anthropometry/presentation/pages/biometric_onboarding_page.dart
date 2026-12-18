import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../domain/entities/biometrics_entities.dart';
import '../bloc/onboarding_bloc.dart';
import '../widgets/live_metabolic_strip.dart';

/// Guided 3-step Biometric Onboarding wizard with real-time BMI/TDEE telemetry preview.
class BiometricOnboardingPage extends StatelessWidget {
  const BiometricOnboardingPage({
    super.key,
    required this.userFullName,
    required this.onCompleted,
    required this.onSignOut,
  });

  final String userFullName;
  final ValueChanged<BiometricSummary> onCompleted;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<OnboardingBloc, OnboardingState>(
      listenWhen: (previous, current) =>
          previous.status != current.status &&
          current.status == OnboardingSubmissionStatus.success &&
          current.completedSummary != null,
      listener: (context, state) {
        HapticFeedback.mediumImpact();
        onCompleted(state.completedSummary!);
      },
      builder: (context, state) {
        final theme = Theme.of(context);
        final bloc = context.read<OnboardingBloc>();
        final stepDuration = AppMotion.resolve(context, AppMotion.medium);

        return TelemetryScaffold(
          appBar: AppBar(
            leading: state.isFirstStep
                ? null
                : IconButton(
                    tooltip: 'Paso anterior',
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: state.isSubmitting
                        ? null
                        : () => bloc.add(const OnboardingStepBackRequested()),
                  ),
            title: Text(
              'Paso ${state.currentStep + 1} de ${OnboardingState.totalSteps}',
              style: theme.textTheme.titleMedium,
            ),
            actions: [
              IconButton(
                tooltip: 'Cerrar sesión',
                icon: const Icon(Icons.logout_rounded),
                onPressed: state.isSubmitting ? null : onSignOut,
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xs,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _StepProgressBar(
                      currentStep: state.currentStep,
                      totalSteps: OnboardingState.totalSteps,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    LiveMetabolicStrip(metrics: state.livePreview),
                  ],
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: stepDuration,
                  switchInCurve: AppMotion.standardCurve,
                  child: SingleChildScrollView(
                    key: ValueKey<int>(state.currentStep),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.xs,
                      AppSpacing.lg,
                      AppSpacing.xl,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (state.errorMessage != null) ...[
                          InlineErrorBanner(message: state.errorMessage!),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        switch (state.currentStep) {
                          0 => _StepBaseBiometrics(
                              userFullName: userFullName,
                              state: state,
                            ),
                          1 => _StepActivityLevel(state: state),
                          _ => _StepGoalAndMacros(state: state),
                        },
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          bottomBar: SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              decoration: BoxDecoration(
                color: context.palette.canvas,
                border: Border(top: BorderSide(color: context.palette.border)),
              ),
              child: FilledButton(
                onPressed: state.isSubmitting
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        if (state.isLastStep) {
                          bloc.add(const OnboardingSubmitted());
                        } else {
                          bloc.add(const OnboardingStepNextRequested());
                        }
                      },
                child: state.isSubmitting
                    ? SizedBox(
                        width: AppIconSize.md,
                        height: AppIconSize.md,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: context.palette.onAccent,
                        ),
                      )
                    : Text(
                        state.isLastStep
                            ? 'Guardar perfil metabólico'
                            : 'Continuar',
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StepProgressBar extends StatelessWidget {
  const _StepProgressBar({
    required this.currentStep,
    required this.totalSteps,
  });

  final int currentStep;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.resolve(context, AppMotion.fast);
    return Row(
      children: List<Widget>.generate(totalSteps, (index) {
        final isActive = index <= currentStep;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: index == totalSteps - 1 ? 0 : AppSpacing.xs,
            ),
            child: AnimatedContainer(
              duration: duration,
              height: 5,
              decoration: BoxDecoration(
                color: isActive
                    ? context.palette.accent
                    : context.palette.surfaceMuted,
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _StepBaseBiometrics extends StatelessWidget {
  const _StepBaseBiometrics({
    required this.userFullName,
    required this.state,
  });

  final String userFullName;
  final OnboardingState state;

  Future<void> _pickBirthDate(BuildContext context) async {
    final now = DateTime.now();
    final lastDate = DateTime(
      now.year - BiometricBounds.minAgeYears,
      now.month,
      now.day,
    );
    final initialDate =
        state.birthDate.isAfter(lastDate) ? lastDate : state.birthDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(now.year - BiometricBounds.maxAgeYears, 1, 1),
      lastDate: lastDate,
      helpText: 'Selecciona tu fecha de nacimiento (mín. 13 años)',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (picked != null && context.mounted) {
      HapticFeedback.selectionClick();
      context.read<OnboardingBloc>().add(OnboardingBirthDateChanged(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bloc = context.read<OnboardingBloc>();
    final firstName = userFullName.trim().split(' ').first;
    final dob = state.birthDate;
    final formattedDob =
        '${dob.day.toString().padLeft(2, '0')}/${dob.month.toString().padLeft(2, '0')}/${dob.year}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Calibremos tus datos base, $firstName',
          style: theme.textTheme.displaySmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Usamos estos parámetros fisiológicos para calcular tu tasa metabólica basal exacta.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Sexo biológico', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: BiologicalSex.values.map((sex) {
            final selected = state.biologicalSex == sex;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: sex == BiologicalSex.male ? AppSpacing.sm : 0,
                ),
                child: _SelectableOptionCard(
                  selected: selected,
                  title: sex.labelEs,
                  icon: sex == BiologicalSex.male
                      ? Icons.male_rounded
                      : Icons.female_rounded,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    bloc.add(OnboardingSexChanged(sex));
                  },
                ),
              ),
            );
          }).toList(growable: false),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Fecha de nacimiento', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Semantics(
          button: true,
          label:
              'Fecha de nacimiento: $formattedDob, ${state.livePreview.ageYears} años. Toca para cambiar.',
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.control),
            onTap: () => _pickBirthDate(context),
            child: Container(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.buttonHeight,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: context.palette.border),
              ),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      Icons.calendar_today_rounded,
                      color: context.palette.accent,
                      size: AppIconSize.sm,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      formattedDob,
                      style: AppTheme.tabularFigures(
                        theme.textTheme.titleMedium,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: context.palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(
                      '${state.livePreview.ageYears} años',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: context.palette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _MeasurementSliderCard(
          label: 'Estatura',
          value: state.heightCm,
          unit: 'cm',
          min: BiometricBounds.minHeightCm,
          max: BiometricBounds.maxHeightCm,
          step: 0.5,
          onChanged: (val) => bloc.add(OnboardingHeightChanged(val)),
        ),
        const SizedBox(height: AppSpacing.md),
        _MeasurementSliderCard(
          label: 'Peso inicial',
          value: state.weightKg,
          unit: 'kg',
          min: BiometricBounds.minWeightKg,
          max: BiometricBounds.maxWeightKg,
          step: 0.5,
          onChanged: (val) => bloc.add(OnboardingWeightChanged(val)),
        ),
      ],
    );
  }
}

class _MeasurementSliderCard extends StatelessWidget {
  const _MeasurementSliderCard({
    required this.label,
    required this.value,
    required this.unit,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
  });

  final String label;
  final double value;
  final String unit;
  final double min;
  final double max;
  final double step;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clampedSliderValue = value.clamp(min, max);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: context.palette.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '${value.toStringAsFixed(1)} $unit',
                style: AppTheme.tabularFigures(
                  theme.textTheme.headlineMedium?.copyWith(
                    color: context.palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              IconButton(
                tooltip: 'Disminuir $label',
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
                onPressed: value > min
                    ? () {
                        HapticFeedback.selectionClick();
                        onChanged((value - step).clamp(min, max));
                      }
                    : null,
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
              Expanded(
                child: Slider(
                  value: clampedSliderValue,
                  min: min,
                  max: max,
                  divisions: ((max - min) / step).round(),
                  label: '${value.toStringAsFixed(1)} $unit',
                  onChanged: onChanged,
                ),
              ),
              IconButton(
                tooltip: 'Aumentar $label',
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
                onPressed: value < max
                    ? () {
                        HapticFeedback.selectionClick();
                        onChanged((value + step).clamp(min, max));
                      }
                    : null,
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepActivityLevel extends StatelessWidget {
  const _StepActivityLevel({required this.state});

  final OnboardingState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bloc = context.read<OnboardingBloc>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Nivel de actividad semanal',
          style: theme.textTheme.displaySmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Selecciona el ritmo que mejor describe tu movimiento actual para estimar tu gasto diario (TDEE).',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.lg),
        ...ActivityLevel.values.map((level) {
          final selected = state.activityLevel == level;
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _SelectableOptionCard(
              selected: selected,
              title: level.labelEs,
              subtitle: level.descriptionEs,
              trailingBadge: '${level.factor}x',
              onTap: () {
                HapticFeedback.selectionClick();
                bloc.add(OnboardingActivityChanged(level));
              },
            ),
          );
        }),
      ],
    );
  }
}

class _StepGoalAndMacros extends StatelessWidget {
  const _StepGoalAndMacros({required this.state});

  final OnboardingState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bloc = context.read<OnboardingBloc>();
    final macros = state.livePreview.macros;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Define tu objetivo principal',
          style: theme.textTheme.displaySmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Ajustamos automáticamente tu presupuesto calórico y reparto diario de macronutrientes.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.lg),
        ...GoalType.values.map((goal) {
          final selected = state.goalType == goal;
          final deltaText = goal.calorieDelta == 0
              ? 'Mantenimiento'
              : '${goal.calorieDelta > 0 ? '+' : ''}${goal.calorieDelta} kcal';
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _SelectableOptionCard(
              selected: selected,
              title: goal.labelEs,
              subtitle: goal.descriptionEs,
              trailingBadge: deltaText,
              onTap: () {
                HapticFeedback.selectionClick();
                bloc.add(OnboardingGoalChanged(goal));
              },
            ),
          );
        }),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: context.palette.surface,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: context.palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Distribución diaria proyectada',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _MacroPreviewPill(
                      label: 'Proteínas',
                      grams: macros.proteinGrams,
                      color: context.palette.macroProtein,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _MacroPreviewPill(
                      label: 'Carbohidratos',
                      grams: macros.carbsGrams,
                      color: context.palette.macroCarbs,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _MacroPreviewPill(
                      label: 'Grasas',
                      grams: macros.fatGrams,
                      color: context.palette.macroFat,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MacroPreviewPill extends StatelessWidget {
  const _MacroPreviewPill({
    required this.label,
    required this.grams,
    required this.color,
  });

  final String label;
  final int grams;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: context.palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.readout),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: 4),
          Text(
            '$grams g',
            style: AppTheme.tabularFigures(
              theme.textTheme.headlineMedium?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectableOptionCard extends StatelessWidget {
  const _SelectableOptionCard({
    required this.selected,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailingBadge,
    this.icon,
  });

  final bool selected;
  final String title;
  final String? subtitle;
  final String? trailingBadge;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final duration = AppMotion.resolve(context, AppMotion.fast);

    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.card),
          onTap: onTap,
          child: AnimatedContainer(
            duration: duration,
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: selected ? context.palette.accentSoft : context.palette.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(
                color: selected ? context.palette.accent : context.palette.border,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  ExcludeSemantics(
                    child: Icon(
                      icon,
                      color: selected
                          ? context.palette.accent
                          : context.palette.textSecondary,
                      size: AppIconSize.md,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: context.palette.textPrimary,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: theme.textTheme.bodyMedium),
                      ],
                    ],
                  ),
                ),
                if (trailingBadge != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: context.palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(
                      trailingBadge!,
                      style: AppTheme.tabularFigures(
                        theme.textTheme.labelMedium?.copyWith(
                          color: selected
                              ? context.palette.accent
                              : context.palette.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
