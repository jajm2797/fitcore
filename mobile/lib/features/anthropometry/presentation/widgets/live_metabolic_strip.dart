import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/entities/biometrics_entities.dart';

/// Pinned live telemetry bar displaying real-time BMI, WHO category, TDEE, and daily target kcal
/// as the user modifies controls in the Biometric Onboarding Stepper.
class LiveMetabolicStrip extends StatelessWidget {
  const LiveMetabolicStrip({
    super.key,
    required this.metrics,
  });

  final MetabolicMetrics metrics;

  Color _bmiAccent(BmiCategory category, AppPalette palette) {
    return switch (category) {
      BmiCategory.normal => palette.secondary,
      BmiCategory.underweight => palette.hydration,
      BmiCategory.overweight => palette.warning,
      BmiCategory.obese => palette.danger,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final bmiColor = _bmiAccent(metrics.bmiCategory, palette);

    return Semantics(
      container: true,
      label:
          'Vista previa metabólica: IMC ${metrics.bmi.toStringAsFixed(1)} (${metrics.bmiCategory.labelEs}), '
          'TDEE ${metrics.tdee.round()} kilocalorías, meta diaria ${metrics.targetCalories} kilocalorías.',
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(color: palette.borderStrong),
        ),
        child: ExcludeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'IMC · ${metrics.bmiCategory.labelEs}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: bmiColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      metrics.bmi.toStringAsFixed(1),
                      style: AppTheme.tabularFigures(
                        theme.textTheme.headlineMedium?.copyWith(
                          color: bmiColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: AppSpacing.iconBoxMd,
                margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                color: palette.border,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TDEE ${metrics.tdee.round()} kcal',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${metrics.targetCalories} kcal',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.tabularFigures(
                        theme.textTheme.headlineMedium?.copyWith(
                          color: palette.accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
