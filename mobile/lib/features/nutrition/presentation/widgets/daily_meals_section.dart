import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/entities/nutrition_entities.dart';

/// Displays today's logged meals with swipe or button deletion.
class DailyMealsSection extends StatelessWidget {
  const DailyMealsSection({
    super.key,
    required this.meals,
    required this.isLoading,
    required this.onDeleteMeal,
    required this.onAddMealTap,
  });

  final List<MealLog> meals;
  final bool isLoading;
  final Future<bool> Function(String mealId) onDeleteMeal;
  final VoidCallback onAddMealTap;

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
          Row(
            children: [
              Expanded(
                child: Text(
                  'Comidas de hoy',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xxs,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: palette.border),
                ),
                child: Text(
                  '${meals.length}',
                  style: AppTheme.tabularFigures(
                    theme.textTheme.labelMedium?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (isLoading && meals.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: palette.accent,
                ),
              ),
            )
          else if (meals.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Aún no registras comidas hoy',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'Agrega una comida manualmente o toma una foto para estimarla con IA.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    onPressed: onAddMealTap,
                    icon: const ExcludeSemantics(
                      child: Icon(Icons.add_rounded),
                    ),
                    label: const Text('Registrar primera comida'),
                  ),
                ],
              ),
            )
          else
            Column(
              children: meals.map((meal) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Dismissible(
                    key: ValueKey<String>('meal_${meal.id}'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: AppSpacing.md),
                      decoration: BoxDecoration(
                        color: palette.dangerSoft,
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        border: Border.all(color: palette.danger),
                      ),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        color: palette.danger,
                      ),
                    ),
                    confirmDismiss: (_) => onDeleteMeal(meal.id),
                    child: _MealRowTile(
                      meal: meal,
                      onDelete: () {
                        HapticFeedback.lightImpact();
                        onDeleteMeal(meal.id);
                      },
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
        ],
      ),
    );
  }
}

class _MealRowTile extends StatelessWidget {
  const _MealRowTile({
    required this.meal,
    required this.onDelete,
  });

  final MealLog meal;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      meal.mealType.labelEs,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: palette.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (meal.source == MealSource.aiPhoto)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xxs,
                        ),
                        decoration: BoxDecoration(
                          color: palette.secondarySoft,
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                        ),
                        child: Text(
                          'IA',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: palette.secondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  meal.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${meal.calories.round()} kcal · P ${meal.proteinG.round()}g · C ${meal.carbsG.round()}g · G ${meal.fatsG.round()}g',
                  style: AppTheme.tabularFigures(
                    theme.textTheme.labelMedium?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Eliminar comida',
            onPressed: onDelete,
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            icon: Icon(
              Icons.delete_outline_rounded,
              color: palette.textMuted,
              size: AppIconSize.md,
            ),
          ),
        ],
      ),
    );
  }
}
