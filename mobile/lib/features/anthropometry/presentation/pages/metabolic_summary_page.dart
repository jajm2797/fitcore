import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fitcore_skeleton_box.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../../analytics/domain/entities/analytics_entities.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/entities/biometrics_entities.dart';
import '../bloc/weight_log_bloc.dart';

/// Live Metabolic Summary Dashboard ("Hoy" body) displayed inside [DashboardShellPage].
class MetabolicSummaryPage extends StatelessWidget {
  const MetabolicSummaryPage({
    super.key,
    required this.user,
    required this.summary,
    required this.weightLogBlocFactory,
    this.isRefreshing = false,
    this.isSwitchingDay = false,
    this.consumedCalories = 0,
    this.burnedCalories = 0,
    this.consumedProteinG = 0,
    this.consumedCarbsG = 0,
    this.consumedFatsG = 0,
    this.onLogMeal,
    this.onLogWater,
    this.onLogActivity,
    this.onRefreshExtra,
    this.hydrationSection,
    this.wearableSection,
    this.mealsSection,
    this.activitiesSection,
    this.calorieCardKey,
    this.quickActionsKey,
    this.hydrationCardKey,
    this.wearableCardKey,
    this.calorieAdvisory,
    this.onReviewAdvisory,
    this.onDismissAdvisory,
    this.coldStartBanner,
    this.weeklyRingsStrip,
  });

  final AuthUser user;
  final BiometricSummary summary;
  final WeightLogBloc Function() weightLogBlocFactory;
  final bool isRefreshing;
  final bool isSwitchingDay;
  final int consumedCalories;
  final double burnedCalories;
  final int consumedProteinG;
  final int consumedCarbsG;
  final int consumedFatsG;
  final VoidCallback? onLogMeal;
  final VoidCallback? onLogWater;
  final VoidCallback? onLogActivity;
  final Future<void> Function()? onRefreshExtra;
  final Widget? hydrationSection;
  final Widget? wearableSection;
  final Widget? mealsSection;
  final Widget? activitiesSection;
  final GlobalKey? calorieCardKey;
  final GlobalKey? quickActionsKey;
  final GlobalKey? hydrationCardKey;
  final GlobalKey? wearableCardKey;
  final CalorieAdvisory? calorieAdvisory;
  final VoidCallback? onReviewAdvisory;
  final VoidCallback? onDismissAdvisory;
  final Widget? coldStartBanner;
  final Widget? weeklyRingsStrip;

  Color _bmiColor(BmiCategory category, AppPalette palette) {
    return switch (category) {
      BmiCategory.normal => palette.secondary,
      BmiCategory.underweight => palette.hydration,
      BmiCategory.overweight => palette.warning,
      BmiCategory.obese => palette.danger,
    };
  }

  Future<void> _openWeightLogSheet(BuildContext context) =>
      showWeightLogSheet(
        context,
        weightLogBlocFactory: weightLogBlocFactory,
        initialWeightKg: summary.latestWeight.weightKg,
        onRefreshExtra: onRefreshExtra,
      );

  /// Opens the reusable weight logging modal bottom sheet.
  static Future<void> showWeightLogSheet(
    BuildContext context, {
    required WeightLogBloc Function() weightLogBlocFactory,
    required double initialWeightKg,
    Future<void> Function()? onRefreshExtra,
  }) async {
    HapticFeedback.lightImpact();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.card),
        ),
      ),
      builder: (sheetContext) => BlocProvider<WeightLogBloc>(
        create: (_) => weightLogBlocFactory(),
        child: _WeightLogBottomSheet(
          initialWeightKg: initialWeightKg,
        ),
      ),
    );

    if (saved == true && context.mounted) {
      context.read<AuthBloc>().add(const AuthSummaryRefreshRequested());
      await onRefreshExtra?.call();
      if (!context.mounted) return;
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
    final palette = context.palette;
    final metrics = summary.metrics;
    final profile = summary.profile;
    final weight = summary.latestWeight;

    return RefreshIndicator(
      color: palette.accent,
      backgroundColor: palette.surfaceElevated,
      onRefresh: () async {
        final authBloc = context.read<AuthBloc>()
          ..add(const AuthSummaryRefreshRequested());
        await onRefreshExtra?.call();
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
          if (coldStartBanner != null) ...[
            coldStartBanner!,
            const SizedBox(height: AppSpacing.sm),
          ],
          if (weeklyRingsStrip != null) ...[
            weeklyRingsStrip!,
            const SizedBox(height: AppSpacing.md),
          ],
          Container(
            key: calorieCardKey,
            child: isSwitchingDay
                ? const _DaySwitchSkeletonCard()
                : _CalorieProgressHeroCard(
                    consumedCalories: consumedCalories,
                    burnedCalories: burnedCalories,
                    targetCalories: metrics.targetCalories,
                    tdee: metrics.tdee,
                    goalType: profile.goalType,
                    activityLevel: profile.activityLevel,
                  ),
          ),
          if (calorieAdvisory != null && calorieAdvisory!.shouldReview) ...[
            const SizedBox(height: AppSpacing.md),
            _CalorieAdvisoryCard(
              advisory: calorieAdvisory!,
              onReview: onReviewAdvisory,
              onDismiss: onDismissAdvisory,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Container(
            key: quickActionsKey,
            child: _QuickActionsRow(
              onLogWeight: () => _openWeightLogSheet(context),
              onLogMeal: onLogMeal ?? () {},
              onLogWater: onLogWater ?? () {},
              onLogActivity: onLogActivity ?? () {},
            ),
          ),
          if (hydrationSection != null) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              key: hydrationCardKey,
              child: isSwitchingDay
                  ? const _SectionSkeletonCard(
                      key: ValueKey<String>('today_hydration_skeleton'),
                      titleWidth: 120,
                      lineCount: 2,
                    )
                  : hydrationSection!,
            ),
          ],
          if (wearableSection != null) ...[
            const SizedBox(height: AppSpacing.md),
            Container(key: wearableCardKey, child: wearableSection!),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: MetricReadoutTile(
                  label: 'Índice corporal',
                  value: metrics.bmi.toStringAsFixed(1),
                  badge: metrics.bmiCategory.labelEs,
                  accentColor: _bmiColor(metrics.bmiCategory, palette),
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
                  accentColor: palette.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (isSwitchingDay)
            const _SectionSkeletonCard(
              key: ValueKey<String>('today_macros_skeleton'),
              titleWidth: 160,
              lineCount: 3,
            )
          else
            _MacroTargetsCard(
              macros: metrics.macros,
              targetCalories: metrics.targetCalories,
              consumedProteinG: consumedProteinG,
              consumedCarbsG: consumedCarbsG,
              consumedFatsG: consumedFatsG,
            ),
          if (mealsSection != null) ...[
            const SizedBox(height: AppSpacing.lg),
            if (isSwitchingDay)
              const _SectionSkeletonCard(
                key: ValueKey<String>('today_meals_skeleton'),
                titleWidth: 140,
                lineCount: 2,
              )
            else
              mealsSection!,
          ],
          if (activitiesSection != null) ...[
            const SizedBox(height: AppSpacing.lg),
            activitiesSection!,
          ],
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
    );
  }
}

class _DaySwitchSkeletonCard extends StatelessWidget {
  const _DaySwitchSkeletonCard();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      key: const ValueKey<String>('today_day_switch_skeleton'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FitCoreSkeletonBox(width: 140, height: 16),
          SizedBox(height: AppSpacing.md),
          FitCoreSkeletonBox(width: 210, height: 36),
          SizedBox(height: AppSpacing.md),
          FitCoreSkeletonBox(
            height: 10,
            borderRadius: AppRadii.pill,
          ),
        ],
      ),
    );
  }
}

class _SectionSkeletonCard extends StatelessWidget {
  const _SectionSkeletonCard({
    super.key,
    required this.titleWidth,
    required this.lineCount,
  });

  final double titleWidth;
  final int lineCount;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FitCoreSkeletonBox(width: titleWidth, height: 16),
          for (var i = 0; i < lineCount; i++) ...[
            const SizedBox(height: AppSpacing.sm),
            const FitCoreSkeletonBox(height: 14),
          ],
        ],
      ),
    );
  }
}

class _CalorieProgressHeroCard extends StatelessWidget {
  const _CalorieProgressHeroCard({
    required this.consumedCalories,
    required this.burnedCalories,
    required this.targetCalories,
    required this.tdee,
    required this.goalType,
    required this.activityLevel,
  });

  final int consumedCalories;
  final double burnedCalories;
  final int targetCalories;
  final double tdee;
  final GoalType goalType;
  final ActivityLevel activityLevel;

  String _goalExplanation() {
    final tdeeRounded = tdee.round();
    final diff = (tdeeRounded - targetCalories).abs();
    return switch (goalType) {
      GoalType.loseFat => diff > 0
          ? 'Meta: déficit de $diff kcal respecto a tu gasto ($tdeeRounded kcal)'
          : 'Meta: déficit calórico frente a tu gasto ($tdeeRounded kcal)',
      GoalType.gainMuscle => diff > 0
          ? 'Meta: superávit de +$diff kcal sobre tu gasto ($tdeeRounded kcal)'
          : 'Meta: superávit calórico sobre tu gasto ($tdeeRounded kcal)',
      GoalType.maintain =>
        'Meta: mantenimiento equilibrado con tu gasto ($tdeeRounded kcal)',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final isSurplus = consumedCalories > targetCalories;
    final delta = (targetCalories - consumedCalories).abs();
    final progress = targetCalories > 0
        ? (consumedCalories / targetCalories).clamp(0.0, 1.0)
        : 0.0;
    final progressColor = isSurplus ? palette.warning : palette.accent;
    final duration = AppMotion.resolve(context, AppMotion.medium);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.borderStrong),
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
                color: palette.accent,
              ),
              _StatusChip(
                icon: Icons.directions_run_rounded,
                label: activityLevel.labelEs,
                color: palette.secondary,
              ),
              if (burnedCalories > 0)
                _StatusChip(
                  icon: Icons.local_fire_department_rounded,
                  label: '+${burnedCalories.round()} kcal quemadas',
                  color: palette.secondary,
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
                      color: palette.accent,
                    ),
                  ),
                ),
                TextSpan(
                  text: ' / $targetCalories kcal',
                  style: AppTheme.tabularFigures(
                    theme.textTheme.headlineMedium?.copyWith(
                      color: palette.textSecondary,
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
                    backgroundColor: palette.surfaceMuted,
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
              color: isSurplus ? palette.warning : palette.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            _goalExplanation(),
            key: const ValueKey<String>('calorie_goal_explanation'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: palette.textMuted,
            ),
          ),
          if (goalType == GoalType.loseFat &&
              targetCalories > 0 &&
              consumedCalories >= targetCalories) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              key: const ValueKey<String>('deficit_limit_warning'),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: palette.warning),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: AppIconSize.sm,
                    color: palette.warning,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Has alcanzado tu presupuesto calórico diario para mantener el déficit.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CalorieAdvisoryCard extends StatelessWidget {
  const _CalorieAdvisoryCard({
    required this.advisory,
    this.onReview,
    this.onDismiss,
  });

  final CalorieAdvisory advisory;
  final VoidCallback? onReview;
  final VoidCallback? onDismiss;

  String _message() {
    final delta = advisory.suggestedDeltaKcal;
    final deltaHint = delta == null
        ? ''
        : ' (referencia sugerida: ${delta > 0 ? '+$delta' : '$delta'} kcal/día)';
    return switch (advisory.reason) {
      'plateau' =>
        'Tus últimos 14 días muestran estabilidad de peso con buena adherencia. Puedes revisar tu objetivo calórico$deltaHint.',
      'excessive_loss' =>
        'Tu ritmo de pérdida supera 1 kg por semana en los últimos 14 días. Considera revisar tu meta para proteger masa muscular$deltaHint.',
      'excessive_gain' =>
        'Tu peso ha subido más rápido de lo previsto en los últimos 14 días. Puedes revisar tu superávit$deltaHint.',
      _ =>
        'Tus últimos 14 días sugieren revisar tu meta calórica$deltaHint.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Container(
      key: const ValueKey<String>('calorie_advisory_card'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.borderStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_graph_rounded,
                size: AppIconSize.sm,
                color: palette.accent,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Sugerencia semanal de ajuste',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _message(),
            style: theme.textTheme.bodySmall?.copyWith(
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                key: const ValueKey<String>('advisory_keep_current_button'),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  onDismiss?.call();
                },
                style: TextButton.styleFrom(
                  minimumSize: const Size(
                    AppSpacing.minTouchTarget,
                    AppSpacing.minTouchTarget,
                  ),
                ),
                child: const Text('Mantener actual'),
              ),
              const SizedBox(width: AppSpacing.xs),
              FilledButton.tonal(
                key: const ValueKey<String>('advisory_review_button'),
                onPressed: onReview == null
                    ? null
                    : () {
                        HapticFeedback.lightImpact();
                        onReview!.call();
                      },
                style: FilledButton.styleFrom(
                  minimumSize: const Size(
                    AppSpacing.minTouchTarget,
                    AppSpacing.minTouchTarget,
                  ),
                ),
                child: const Text('Revisar ajuste'),
              ),
            ],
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
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: palette.surface,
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
              border: Border.all(color: palette.border),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    icon,
                    size: AppIconSize.md,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w500,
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
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: palette.border),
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
              color: palette.textPrimary,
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
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.border),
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
            color: palette.macroProtein,
          ),
          const SizedBox(height: AppSpacing.md),
          _MacroProgressRow(
            label: 'Carbohidratos',
            consumedGrams: consumedCarbsG,
            targetGrams: macros.carbsGrams,
            color: palette.macroCarbs,
          ),
          const SizedBox(height: AppSpacing.md),
          _MacroProgressRow(
            label: 'Grasas saludables',
            consumedGrams: consumedFatsG,
            targetGrams: macros.fatGrams,
            color: palette.macroFat,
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
            backgroundColor: context.palette.surfaceMuted,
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

    return BlocConsumer<WeightLogBloc, WeightLogState>(
      listener: (context, state) {
        if (state is WeightLogSuccess) {
          Navigator.of(context).pop(true);
        }
      },
      builder: (context, state) {
        final isSubmitting = state is WeightLogSubmitting;
        final palette = context.palette;
        return FitCoreBottomSheetContainer(
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                        ? SizedBox(
                            width: AppIconSize.sm,
                            height: AppIconSize.sm,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: palette.onAccent,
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
