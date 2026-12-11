import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/entities/biometrics_entities.dart';

/// Live Metabolic Summary Dashboard displayed once authentication and onboarding succeed.
class MetabolicSummaryPage extends StatelessWidget {
  const MetabolicSummaryPage({
    super.key,
    required this.user,
    required this.summary,
    this.isRefreshing = false,
  });

  final AuthUser user;
  final BiometricSummary summary;
  final bool isRefreshing;

  Color _bmiColor(BmiCategory category) {
    return switch (category) {
      BmiCategory.normal => AppColors.secondary,
      BmiCategory.underweight => AppColors.macroFat,
      BmiCategory.overweight => AppColors.warning,
      BmiCategory.obese => AppColors.danger,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metrics = summary.metrics;
    final profile = summary.profile;
    final weight = summary.latestWeight;
    final firstName = user.fullName.trim().split(' ').first;

    return TelemetryScaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Hola, $firstName', style: theme.textTheme.titleLarge),
            Text(
              'Resumen metabólico activo',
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
                  },
            icon: isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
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
            _CalorieTargetHeroCard(
              targetCalories: metrics.targetCalories,
              goalType: profile.goalType,
              activityLevel: profile.activityLevel,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: MetricReadoutTile(
                    label: 'IMC actual',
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
                    label: 'TMB (Mifflin-St Jeor)',
                    value: '${metrics.bmr.round()}',
                    unit: 'kcal',
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: MetricReadoutTile(
                    label: 'Gasto total (TDEE)',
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

class _CalorieTargetHeroCard extends StatelessWidget {
  const _CalorieTargetHeroCard({
    required this.targetCalories,
    required this.goalType,
    required this.activityLevel,
  });

  final int targetCalories;
  final GoalType goalType;
  final ActivityLevel activityLevel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                label: '${activityLevel.labelEs} (${activityLevel.factor}x)',
                color: AppColors.secondary,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Meta energética diaria',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: AppSpacing.xxs),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: '$targetCalories',
                  style: AppTheme.tabularFigures(
                    theme.textTheme.displayLarge?.copyWith(
                      color: AppColors.accent,
                    ),
                  ),
                ),
                TextSpan(
                  text: ' kcal / día',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppColors.textSecondary,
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
        vertical: 6,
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
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 6),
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
  });

  final MacroTargets macros;
  final int targetCalories;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final proteinCals = macros.proteinGrams * 4;
    final carbsCals = macros.carbsGrams * 4;
    final fatCals = macros.fatGrams * 9;
    final total = (proteinCals + carbsCals + fatCals).clamp(1, 100000);

    final pPct = ((proteinCals / total) * 100).round();
    final cPct = ((carbsCals / total) * 100).round();
    final fPct = (100 - pPct - cPct).clamp(0, 100);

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
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Calculados sobre tu meta de $targetCalories kcal.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  Expanded(
                    flex: proteinCals,
                    child: const ColoredBox(color: AppColors.macroProtein),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    flex: carbsCals,
                    child: const ColoredBox(color: AppColors.macroCarbs),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    flex: fatCals,
                    child: const ColoredBox(color: AppColors.macroFat),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _MacroDetailRow(
            label: 'Proteínas',
            grams: macros.proteinGrams,
            percentage: pPct,
            color: AppColors.macroProtein,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Divider(),
          ),
          _MacroDetailRow(
            label: 'Carbohidratos',
            grams: macros.carbsGrams,
            percentage: cPct,
            color: AppColors.macroCarbs,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Divider(),
          ),
          _MacroDetailRow(
            label: 'Grasas saludables',
            grams: macros.fatGrams,
            percentage: fPct,
            color: AppColors.macroFat,
          ),
        ],
      ),
    );
  }
}

class _MacroDetailRow extends StatelessWidget {
  const _MacroDetailRow({
    required this.label,
    required this.grams,
    required this.percentage,
    required this.color,
  });

  final String label;
  final int grams;
  final int percentage;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(label, style: theme.textTheme.titleMedium),
        ),
        Text(
          '$percentage %',
          style: AppTheme.tabularFigures(theme.textTheme.labelMedium),
        ),
        const SizedBox(width: AppSpacing.md),
        Text(
          '$grams g',
          style: AppTheme.tabularFigures(
            theme.textTheme.headlineMedium?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
