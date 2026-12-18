import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/timezone_provider.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../domain/entities/nutrition_entities.dart';
import '../../domain/repositories/nutrition_repository.dart';

/// Bottom sheet for previewing and copying meals from a previous date (`CU-19`).
class CopyMealsBottomSheet extends StatefulWidget {
  const CopyMealsBottomSheet({
    super.key,
    required this.nutritionRepository,
    required this.timezoneProvider,
    required this.targetDate,
  });

  final NutritionRepository nutritionRepository;
  final TimezoneProvider timezoneProvider;
  final DateTime targetDate;

  @override
  State<CopyMealsBottomSheet> createState() => _CopyMealsBottomSheetState();
}

class _CopyMealsBottomSheetState extends State<CopyMealsBottomSheet> {
  late DateTime _sourceDate;
  MealType? _filterMealType;
  bool _isLoadingPreview = true;
  bool _isCopying = false;
  String? _errorMessage;
  List<MealLog> _previewMeals = const [];

  @override
  void initState() {
    super.initState();
    _sourceDate = widget.targetDate.subtract(const Duration(days: 1));
    _loadPreview();
  }

  static String _formatDateApi(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  Future<void> _loadPreview() async {
    setState(() {
      _isLoadingPreview = true;
      _errorMessage = null;
    });
    final tzName = await widget.timezoneProvider.getLocalTimezone();
    final res = await widget.nutritionRepository.getDailyIntake(
      date: _formatDateApi(_sourceDate),
      tz: tzName,
    );
    if (!mounted) return;
    res.fold(
      (failure) => setState(() {
        _isLoadingPreview = false;
        _errorMessage = failure.message;
      }),
      (summary) => setState(() {
        _isLoadingPreview = false;
        _previewMeals = summary.meals;
      }),
    );
  }

  Future<void> _pickSourceDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _sourceDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked == null || !mounted) return;
    setState(() => _sourceDate = picked);
    await _loadPreview();
  }

  Future<void> _copyMeals() async {
    setState(() {
      _isCopying = true;
      _errorMessage = null;
    });
    final tzOffsetMinutes = DateTime.now().timeZoneOffset.inMinutes;
    final res = await widget.nutritionRepository.copyMealsFromDate(
      sourceDate: _formatDateApi(_sourceDate),
      targetDate: _formatDateApi(widget.targetDate),
      tzOffsetMinutes: tzOffsetMinutes,
      mealType: _filterMealType,
    );
    if (!mounted) return;
    res.fold(
      (failure) => setState(() {
        _isCopying = false;
        _errorMessage = failure.message;
      }),
      (copied) {
        HapticFeedback.mediumImpact();
        Navigator.of(context).pop(copied.length);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final filtered = _filterMealType == null
        ? _previewMeals
        : _previewMeals
            .where((m) => m.mealType == _filterMealType)
            .toList(growable: false);

    return Material(
      color: palette.surface,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadii.card),
      ),
      clipBehavior: Clip.antiAlias,
      child: FitCoreBottomSheetContainer(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.content_copy_rounded,
                    color: palette.accent,
                    size: AppIconSize.md,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Copiar de otro día',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                key: const ValueKey<String>('copy_meals_date_picker_btn'),
                onPressed: _pickSourceDate,
                icon: const Icon(Icons.calendar_today_rounded),
                label: Text('Fecha origen: ${_formatDateApi(_sourceDate)}'),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  ChoiceChip(
                    label: const Text('Todas'),
                    selected: _filterMealType == null,
                    onSelected: (_) => setState(() => _filterMealType = null),
                  ),
                  for (final mt in MealType.values)
                    ChoiceChip(
                      label: Text(mt.labelEs),
                      selected: _filterMealType == mt,
                      onSelected: (_) => setState(() => _filterMealType = mt),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (_isLoadingPreview)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Text(
                    'No hay comidas registradas para esta fecha.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final meal = filtered[index];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          meal.name,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${meal.mealType.labelEs} • ${meal.calories.toStringAsFixed(0)} kcal',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (_errorMessage != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _errorMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.danger,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                key: const ValueKey<String>('confirm_copy_meals_button'),
                onPressed:
                    _isCopying || filtered.isEmpty ? null : _copyMeals,
                icon: const Icon(Icons.copy_all_rounded),
                label: Text(
                  _isCopying
                      ? 'Copiando...'
                      : 'Copiar ${filtered.length} comida(s)',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
