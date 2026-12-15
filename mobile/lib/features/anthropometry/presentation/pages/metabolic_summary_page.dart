import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../nutrition/domain/services/meal_photo_picker.dart';
import '../../../nutrition/presentation/bloc/daily_intake_bloc.dart';
import '../../../nutrition/presentation/bloc/meal_entry_bloc.dart';
import '../../../nutrition/presentation/widgets/daily_meals_section.dart';
import '../../../nutrition/presentation/widgets/hydration_card.dart';
import '../../../nutrition/presentation/widgets/hydration_log_bottom_sheet.dart';
import '../../../nutrition/presentation/widgets/meal_log_bottom_sheet.dart';
import '../../domain/entities/biometrics_entities.dart';
import '../bloc/weight_log_bloc.dart';

/// Live Metabolic Summary Dashboard displayed once authentication and onboarding succeed.
class MetabolicSummaryPage extends StatelessWidget {
  const MetabolicSummaryPage({
    super.key,
    required this.user,
    required this.summary,
    required this.weightLogBlocFactory,
    this.dailyIntakeBlocFactory,
    this.mealEntryBlocFactory,
    this.mealPhotoPicker,
    this.isRefreshing = false,
  });

  final AuthUser user;
  final BiometricSummary summary;
  final WeightLogBloc Function() weightLogBlocFactory;
  final DailyIntakeBloc Function()? dailyIntakeBlocFactory;
  final MealEntryBloc Function()? mealEntryBlocFactory;
  final MealPhotoPicker? mealPhotoPicker;
  final bool isRefreshing;

  Color _bmiColor(BmiCategory category) {
    return switch (category) {
      BmiCategory.normal => AppColors.secondary,
      BmiCategory.underweight => AppColors.macroFat,
      BmiCategory.overweight => AppColors.warning,
      BmiCategory.obese => AppColors.danger,
    };
  }

  void _showSprint4SnackBar(BuildContext context) {
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Disponible en Sprint 4'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _openMealLogSheet(BuildContext context) async {
    final factory = mealEntryBlocFactory;
    final picker = mealPhotoPicker;
    if (factory == null || picker == null) return;
    HapticFeedback.lightImpact();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.card),
        ),
      ),
      builder: (_) => BlocProvider<MealEntryBloc>(
        create: (_) => factory(),
        child: MealLogBottomSheet(photoPicker: picker),
      ),
    );

    if (saved == true && context.mounted) {
      context
          .read<DailyIntakeBloc?>()
          ?.add(const DailyIntakeLoadRequested(silent: true));
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Comida registrada correctamente'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _openWaterLogSheet(BuildContext context) async {
    final intakeBloc = context.read<DailyIntakeBloc?>();
    if (intakeBloc == null) return;
    HapticFeedback.lightImpact();
    final amountMl = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.card),
        ),
      ),
      builder: (_) => const HydrationLogBottomSheet(),
    );

    if (amountMl != null && context.mounted) {
      intakeBloc.add(DailyIntakeHydrationAdded(amountMl));
    }
  }

  Future<void> _openWeightLogSheet(BuildContext context) async {
    HapticFeedback.lightImpact();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.card),
        ),
      ),
      builder: (sheetContext) => BlocProvider<WeightLogBloc>(
        create: (_) => weightLogBlocFactory(),
        child: _WeightLogBottomSheet(
          initialWeightKg: summary.latestWeight.weightKg,
        ),
      ),
    );

    if (saved == true && context.mounted) {
      context.read<AuthBloc>().add(const AuthSummaryRefreshRequested());
      context
          .read<DailyIntakeBloc?>()
          ?.add(const DailyIntakeLoadRequested(silent: true));
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Peso registrado correctamente'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final factory = dailyIntakeBlocFactory;
    if (factory == null) {
      return _buildScaffold(context, const DailyIntakeState());
    }

    return BlocProvider<DailyIntakeBloc>(
      create: (_) => factory()..add(const DailyIntakeLoadRequested()),
      child: BlocConsumer<DailyIntakeBloc, DailyIntakeState>(
        listener: (context, intakeState) {
          final msg = intakeState.feedbackMessage ?? intakeState.errorMessage;
          if (msg != null && msg.isNotEmpty) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(msg),
                  behavior: SnackBarBehavior.floating,
                ),
              );
          }
        },
        builder: (context, intakeState) => _buildScaffold(context, intakeState),
      ),
    );
  }

  Widget _buildScaffold(BuildContext context, DailyIntakeState intakeState) {
    final theme = Theme.of(context);
    final metrics = summary.metrics;
    final profile = summary.profile;
    final weight = summary.latestWeight;
    final firstName = user.fullName.trim().split(' ').first;
    final intake = intakeState.summary;

    return TelemetryScaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Hola, $firstName', style: theme.textTheme.titleLarge),
            Text(
              'Tu resumen de hoy',
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar métricas',
            onPressed: isRefreshing
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    context
                        .read<AuthBloc>()
                        .add(const AuthSummaryRefreshRequested());
                    context
                        .read<DailyIntakeBloc?>()
                        ?.add(const DailyIntakeLoadRequested(silent: true));
                  },
            icon: isRefreshing
                ? const SizedBox(
                    width: AppIconSize.sm,
                    height: AppIconSize.sm,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: () {
              HapticFeedback.mediumImpact();
              context.read<AuthBloc>().add(const AuthSignOutRequested());
            },
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.accent,
        backgroundColor: AppColors.surfaceElevated,
        onRefresh: () async {
          final authBloc = context.read<AuthBloc>()
            ..add(const AuthSummaryRefreshRequested());
          context
              .read<DailyIntakeBloc?>()
              ?.add(const DailyIntakeLoadRequested(silent: true));
          await authBloc.stream.firstWhere(
            (s) => s is! AuthAuthenticated || !s.isRefreshing,
          );
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          children: [
            _CalorieProgressHeroCard(
              consumedCalories: intake.totalCalories.round(),
              targetCalories: metrics.targetCalories,
              goalType: profile.goalType,
              activityLevel: profile.activityLevel,
            ),
            const SizedBox(height: AppSpacing.md),
            _QuickActionsRow(
              onLogWeight: () => _openWeightLogSheet(context),
              onLogMeal: () => _openMealLogSheet(context),
              onLogWater: () => _openWaterLogSheet(context),
              onLogActivity: () => _showSprint4SnackBar(context),
            ),
            const SizedBox(height: AppSpacing.md),
            HydrationCard(
              consumedMl: intake.hydrationTotalMl,
              targetMl: intake.hydrationTargetMl,
              isMutating: intakeState.isMutating,
              onQuickAdd: (ml) {
                context
                    .read<DailyIntakeBloc?>()
                    ?.add(DailyIntakeHydrationAdded(ml));
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: MetricReadoutTile(
                    label: 'Índice corporal',
                    value: metrics.bmi.toStringAsFixed(1),
                    badge: metrics.bmiCategory.labelEs,
                    accentColor: _bmiColor(metrics.bmiCategory),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: MetricReadoutTile(
                    label: 'Peso registrado',
                    value: weight.weightKg.toStringAsFixed(1),
                    unit: 'kg',
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: MetricReadoutTile(
                    label: 'Quema en reposo',
                    subtitle: 'Sin actividad física',
                    value: '${metrics.bmr.round()}',
                    unit: 'kcal',
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: MetricReadoutTile(
                    label: 'Gasto diario estimado',
                    subtitle: 'Incluye tu actividad',
                    value: '${metrics.tdee.round()}',
                    unit: 'kcal',
                    accentColor: AppColors.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            _MacroTargetsCard(
              macros: metrics.macros,
              targetCalories: metrics.targetCalories,
              consumedProteinG: intake.totalProteinG.round(),
              consumedCarbsG: intake.totalCarbsG.round(),
              consumedFatsG: intake.totalFatsG.round(),
            ),
            const SizedBox(height: AppSpacing.lg),
            DailyMealsSection(
              meals: intake.meals,
              isLoading: intakeState.isLoading,
              onDeleteMeal: (mealId) {
                final bloc = context.read<DailyIntakeBloc?>();
                if (bloc == null) return Future.value(false);
                final completer = Completer<bool>();
                bloc.add(
                  DailyIntakeMealDeleted(mealId, resultCompleter: completer),
                );
                return completer.future;
              },
              onAddMealTap: () => _openMealLogSheet(context),
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              onPressed: () {
                HapticFeedback.mediumImpact();
                context.read<AuthBloc>().add(const AuthSignOutRequested());
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Cerrar sesión'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalorieProgressHeroCard extends StatelessWidget {
  const _CalorieProgressHeroCard({
    required this.consumedCalories,
    required this.targetCalories,
    required this.goalType,
    required this.activityLevel,
  });

  final int consumedCalories;
  final int targetCalories;
  final GoalType goalType;
  final ActivityLevel activityLevel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSurplus = consumedCalories > targetCalories;
    final delta = (targetCalories - consumedCalories).abs();
    final progress = targetCalories > 0
        ? (consumedCalories / targetCalories).clamp(0.0, 1.0)
        : 0.0;
    final progressColor = isSurplus ? AppColors.warning : AppColors.accent;
    final duration = AppMotion.resolve(context, AppMotion.medium);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.borderStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              _StatusChip(
                icon: Icons.flag_rounded,
                label: goalType.labelEs,
                color: AppColors.accent,
              ),
              _StatusChip(
                icon: Icons.directions_run_rounded,
                label: activityLevel.labelEs,
                color: AppColors.secondary,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Calorías consumidas hoy',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: AppSpacing.xxs),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: '$consumedCalories',
                  style: AppTheme.tabularFigures(
                    theme.textTheme.displayLarge?.copyWith(
                      color: AppColors.accent,
                    ),
                  ),
                ),
                TextSpan(
                  text: ' / $targetCalories kcal',
                  style: AppTheme.tabularFigures(
                    theme.textTheme.headlineMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: progress),
            duration: duration,
            curve: AppMotion.standardCurve,
            builder: (context, animatedValue, _) {
              return Semantics(
                label:
                    'Progreso calórico: $consumedCalories de $targetCalories kcal',
                value: '${(progress * 100).round()} %',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: LinearProgressIndicator(
                    value: animatedValue,
                    minHeight: AppSpacing.xs,
                    backgroundColor: AppColors.surfaceMuted,
                    valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            isSurplus
                ? 'Excedente de $delta kcal sobre tu meta'
                : 'Te quedan $delta kcal para tu meta',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: isSurplus ? AppColors.warning : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({
    required this.onLogWeight,
    required this.onLogMeal,
    required this.onLogWater,
    required this.onLogActivity,
  });

  final VoidCallback onLogWeight;
  final VoidCallback onLogMeal;
  final VoidCallback onLogWater;
  final VoidCallback onLogActivity;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _QuickActionButton(
            icon: Icons.monitor_weight_outlined,
            label: 'Registrar peso',
            isPrimary: true,
            onTap: onLogWeight,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _QuickActionButton(
            icon: Icons.restaurant_rounded,
            label: 'Registrar comida',
            onTap: onLogMeal,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _QuickActionButton(
            icon: Icons.water_drop_outlined,
            label: 'Registrar agua',
            onTap: onLogWater,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _QuickActionButton(
            icon: Icons.directions_run_rounded,
            label: 'Registrar actividad',
            onTap: onLogActivity,
          ),
        ),
      ],
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isPrimary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: isPrimary ? AppColors.accentSoft : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.control),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.control),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.xxl + AppSpacing.lg,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xxs,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.control),
              border: Border.all(
                color: isPrimary ? AppColors.accent : AppColors.border,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    icon,
                    size: AppIconSize.md,
                    color: isPrimary
                        ? AppColors.accent
                        : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: isPrimary
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                    fontWeight: isPrimary ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Icon(icon, size: AppIconSize.sm, color: color),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroTargetsCard extends StatelessWidget {
  const _MacroTargetsCard({
    required this.macros,
    required this.targetCalories,
    required this.consumedProteinG,
    required this.consumedCarbsG,
    required this.consumedFatsG,
  });

  final MacroTargets macros;
  final int targetCalories;
  final int consumedProteinG;
  final int consumedCarbsG;
  final int consumedFatsG;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Objetivos diarios de macronutrientes',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Meta diaria basada en $targetCalories kcal.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          _MacroProgressRow(
            label: 'Proteínas',
            consumedGrams: consumedProteinG,
            targetGrams: macros.proteinGrams,
            color: AppColors.macroProtein,
          ),
          const SizedBox(height: AppSpacing.md),
          _MacroProgressRow(
            label: 'Carbohidratos',
            consumedGrams: consumedCarbsG,
            targetGrams: macros.carbsGrams,
            color: AppColors.macroCarbs,
          ),
          const SizedBox(height: AppSpacing.md),
          _MacroProgressRow(
            label: 'Grasas saludables',
            consumedGrams: consumedFatsG,
            targetGrams: macros.fatGrams,
            color: AppColors.macroFat,
          ),
        ],
      ),
    );
  }
}

class _MacroProgressRow extends StatelessWidget {
  const _MacroProgressRow({
    required this.label,
    required this.consumedGrams,
    required this.targetGrams,
    required this.color,
  });

  final String label;
  final int consumedGrams;
  final int targetGrams;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = targetGrams > 0
        ? (consumedGrams / targetGrams).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: AppSpacing.xs,
              height: AppSpacing.xs,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(label, style: theme.textTheme.titleMedium),
            ),
            Text(
              '$consumedGrams / $targetGrams g',
              style: AppTheme.tabularFigures(
                theme.textTheme.titleMedium?.copyWith(color: color),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: AppSpacing.xs,
            backgroundColor: AppColors.surfaceMuted,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _WeightLogBottomSheet extends StatefulWidget {
  const _WeightLogBottomSheet({required this.initialWeightKg});

  final double initialWeightKg;

  @override
  State<_WeightLogBottomSheet> createState() => _WeightLogBottomSheetState();
}

class _WeightLogBottomSheetState extends State<_WeightLogBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _weightController;
  final _bodyFatController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _weightController = TextEditingController(
      text: widget.initialWeightKg.toStringAsFixed(1),
    );
  }

  @override
  void dispose() {
    _weightController.dispose();
    _bodyFatController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  double? _parseDecimal(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final weightKg = _parseDecimal(_weightController.text)!;
    final bodyFatPct = _parseDecimal(_bodyFatController.text);

    HapticFeedback.mediumImpact();
    context.read<WeightLogBloc>().add(
          WeightLogSubmitted(
            weightKg: weightKg,
            bodyFatPct: bodyFatPct,
            notes: _notesController.text,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return BlocConsumer<WeightLogBloc, WeightLogState>(
      listener: (context, state) {
        if (state is WeightLogSuccess) {
          Navigator.of(context).pop(true);
        }
      },
      builder: (context, state) {
        final isSubmitting = state is WeightLogSubmitting;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.lg + viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    'Registrar peso',
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'Actualiza tu peso corporal para recalcular tu balance.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (state is WeightLogFailure) ...[
                    InlineErrorBanner(message: state.message),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  TextFormField(
                    key: const ValueKey<String>('weight_input'),
                    controller: _weightController,
                    enabled: !isSubmitting,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Peso (kg)',
                      hintText: 'Ej. 78.5',
                      suffixText: 'kg',
                    ),
                    validator: (value) {
                      final parsed = _parseDecimal(value ?? '');
                      if (parsed == null ||
                          parsed < BiometricBounds.minWeightKg ||
                          parsed > BiometricBounds.maxWeightKg) {
                        return 'Ingresa un peso entre '
                            '${BiometricBounds.minWeightKg.toInt()} y '
                            '${BiometricBounds.maxWeightKg.toInt()} kg.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    key: const ValueKey<String>('body_fat_input'),
                    controller: _bodyFatController,
                    enabled: !isSubmitting,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: '% de grasa corporal (opcional)',
                      hintText: 'Ej. 16.5',
                      suffixText: '%',
                    ),
                    validator: (value) {
                      final trimmed = (value ?? '').trim();
                      if (trimmed.isEmpty) return null;
                      final parsed = _parseDecimal(trimmed);
                      if (parsed == null ||
                          parsed < BiometricBounds.minBodyFatPct ||
                          parsed > BiometricBounds.maxBodyFatPct) {
                        return 'Ingresa un porcentaje entre '
                            '${BiometricBounds.minBodyFatPct.toInt()} y '
                            '${BiometricBounds.maxBodyFatPct.toInt()} %.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    key: const ValueKey<String>('notes_input'),
                    controller: _notesController,
                    enabled: !isSubmitting,
                    maxLines: 2,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Notas (opcional)',
                      hintText: 'En ayunas, post-entreno...',
                    ),
                    validator: (value) {
                      final trimmed = (value ?? '').trim();
                      if (trimmed.length > BiometricBounds.maxWeightNotesLength) {
                        return 'Las notas no pueden superar '
                            '${BiometricBounds.maxWeightNotesLength} caracteres.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    key: const ValueKey<String>('save_weight_button'),
                    onPressed: isSubmitting ? null : _submit,
                    child: isSubmitting
                        ? const SizedBox(
                            width: AppIconSize.sm,
                            height: AppIconSize.sm,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onAccent,
                            ),
                          )
                        : const Text('Guardar peso'),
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
