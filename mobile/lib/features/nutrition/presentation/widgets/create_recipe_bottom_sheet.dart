import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/repositories/food_catalog_repository.dart';
import '../../domain/services/voice_input_service.dart';
import '../bloc/recipes_cubit.dart';

/// Bottom sheet for creating a multi-ingredient recipe with live per-serving preview (`CU-18`).
class CreateRecipeBottomSheet extends StatefulWidget {
  const CreateRecipeBottomSheet({
    super.key,
    this.foodCatalogRepository,
    this.voiceInputService,
  });

  final FoodCatalogRepository? foodCatalogRepository;
  final VoiceInputService? voiceInputService;

  @override
  State<CreateRecipeBottomSheet> createState() =>
      _CreateRecipeBottomSheetState();
}

class _CreateRecipeBottomSheetState extends State<CreateRecipeBottomSheet> {
  final _nameCtrl = TextEditingController();
  final _servingsCtrl = TextEditingController(text: '2');
  final _ingNameCtrl = TextEditingController();
  final _ingGramsCtrl = TextEditingController(text: '100');
  final _ingKcalCtrl = TextEditingController();
  final _ingProteinCtrl = TextEditingController(text: '0');
  final _ingCarbsCtrl = TextEditingController(text: '0');
  final _ingFatCtrl = TextEditingController(text: '0');
  final _aiTextCtrl = TextEditingController();

  final List<RecipeIngredient> _ingredients = [];
  bool _isListening = false;
  bool _isParsingAI = false;
  String? _localError;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _servingsCtrl.dispose();
    _ingNameCtrl.dispose();
    _ingGramsCtrl.dispose();
    _ingKcalCtrl.dispose();
    _ingProteinCtrl.dispose();
    _ingCarbsCtrl.dispose();
    _ingFatCtrl.dispose();
    _aiTextCtrl.dispose();
    super.dispose();
  }

  double get _servings {
    final parsed = double.tryParse(_servingsCtrl.text.replaceAll(',', '.'));
    if (parsed == null || parsed <= 0) return 1;
    return parsed;
  }

  Recipe get _previewRecipe => Recipe(
        name: _nameCtrl.text.trim().isEmpty ? 'Receta' : _nameCtrl.text.trim(),
        servings: _servings,
        ingredients: _ingredients,
      );

  void _addManualIngredient() {
    final name = _ingNameCtrl.text.trim();
    final grams = double.tryParse(_ingGramsCtrl.text.replaceAll(',', '.')) ?? 0;
    final kcal = double.tryParse(_ingKcalCtrl.text.replaceAll(',', '.'));
    final p = double.tryParse(_ingProteinCtrl.text.replaceAll(',', '.')) ?? 0;
    final c = double.tryParse(_ingCarbsCtrl.text.replaceAll(',', '.')) ?? 0;
    final f = double.tryParse(_ingFatCtrl.text.replaceAll(',', '.')) ?? 0;

    if (name.isEmpty || kcal == null || kcal < 0) {
      setState(
        () => _localError = 'Ingresa nombre y calorías válidas del ingrediente.',
      );
      return;
    }

    setState(() {
      _localError = null;
      _ingredients.add(
        RecipeIngredient(
          name: name,
          grams: grams,
          kcal: kcal,
          proteinG: p,
          carbsG: c,
          fatG: f,
        ),
      );
      _ingNameCtrl.clear();
      _ingKcalCtrl.clear();
      _ingProteinCtrl.text = '0';
      _ingCarbsCtrl.text = '0';
      _ingFatCtrl.text = '0';
    });
  }

  Future<void> _toggleVoice() async {
    final voice = widget.voiceInputService;
    if (voice == null) return;
    if (_isListening) {
      await voice.stopListening();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    setState(() {
      _isListening = true;
      _localError = null;
    });
    await voice.startListening(
      onResult: (text, isFinal) {
        if (!mounted) return;
        setState(() {
          _aiTextCtrl.text = text;
          if (isFinal) _isListening = false;
        });
      },
      onError: (msg) {
        if (!mounted) return;
        setState(() {
          _isListening = false;
          _localError = msg;
        });
      },
      onDone: () {
        if (mounted) setState(() => _isListening = false);
      },
    );
  }

  Future<void> _parseAIIngredients() async {
    final repo = widget.foodCatalogRepository;
    final text = _aiTextCtrl.text.trim();
    if (repo == null || text.isEmpty) return;

    setState(() {
      _isParsingAI = true;
      _localError = null;
    });
    final res = await repo.parseMealText(text);
    if (!mounted) return;
    res.fold(
      (failure) => setState(() {
        _isParsingAI = false;
        _localError = failure.message;
      }),
      (items) => setState(() {
        _isParsingAI = false;
        for (final item in items) {
          _ingredients.add(
            RecipeIngredient(
              name: item.name,
              grams: item.grams,
              kcal: item.kcal,
              proteinG: item.proteinG,
              carbsG: item.carbsG,
              fatG: item.fatG,
            ),
          );
        }
        _aiTextCtrl.clear();
      }),
    );
  }

  Future<void> _saveRecipe() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _localError = 'Ingresa un nombre para la receta.');
      return;
    }
    if (_ingredients.isEmpty) {
      setState(() => _localError = 'Agrega al menos un ingrediente.');
      return;
    }
    final ok = await context.read<RecipesCubit>().createRecipe(
          name: name,
          servings: _servings,
          ingredients: _ingredients,
        );
    if (ok && mounted) {
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final perServing = _previewRecipe.perServingMacros;
    final total = _previewRecipe.totalMacros;

    return Material(
      color: palette.surface,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadii.card),
      ),
      clipBehavior: Clip.antiAlias,
      child: FitCoreBottomSheetContainer(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.menu_book_rounded,
                    color: palette.accent,
                    size: AppIconSize.md,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Crear receta',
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
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      key: const ValueKey<String>('recipe_name_field'),
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nombre de la receta',
                        hintText: 'Ej. Bowl de pollo y arroz',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: TextField(
                      key: const ValueKey<String>('recipe_servings_field'),
                      controller: _servingsCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Porciones',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                key: const ValueKey<String>('recipe_per_serving_preview'),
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
                      'Por porción (${_servings.toStringAsFixed(_servings % 1 == 0 ? 0 : 1)} porciones totales)',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${perServing.kcal.toStringAsFixed(0)} kcal  •  P ${perServing.proteinG.toStringAsFixed(1)}g  •  C ${perServing.carbsG.toStringAsFixed(1)}g  •  G ${perServing.fatG.toStringAsFixed(1)}g',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: palette.accent,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (_ingredients.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Total receta: ${total.kcal.toStringAsFixed(0)} kcal',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.foodCatalogRepository != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Agregar ingredientes por texto o voz',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _aiTextCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Ej. 200g pollo y 150g arroz blanco',
                        ),
                      ),
                    ),
                    if (widget.voiceInputService != null) ...[
                      const SizedBox(width: AppSpacing.xs),
                      IconButton.filledTonal(
                        onPressed: _toggleVoice,
                        icon: Icon(
                          _isListening
                              ? Icons.stop_rounded
                              : Icons.mic_rounded,
                          color: _isListening ? palette.danger : palette.accent,
                        ),
                        tooltip: 'Dictar ingredientes',
                      ),
                    ],
                    const SizedBox(width: AppSpacing.xs),
                    FilledButton.tonal(
                      onPressed: _isParsingAI ? null : _parseAIIngredients,
                      child: Text(_isParsingAI ? '...' : 'Añadir'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Text(
                'Agregar ingrediente manual',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      key: const ValueKey<String>('recipe_ing_name_field'),
                      controller: _ingNameCtrl,
                      decoration: const InputDecoration(labelText: 'Ingrediente'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: TextField(
                      key: const ValueKey<String>('recipe_ing_grams_field'),
                      controller: _ingGramsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'g'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: TextField(
                      key: const ValueKey<String>('recipe_ing_kcal_field'),
                      controller: _ingKcalCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'kcal'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ingProteinCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Prot (g)'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: TextField(
                      controller: _ingCarbsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Carbs (g)'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: TextField(
                      controller: _ingFatCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Grasa (g)'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  IconButton.filled(
                    key: const ValueKey<String>('recipe_add_ingredient_btn'),
                    onPressed: _addManualIngredient,
                    icon: const Icon(Icons.add_rounded),
                    tooltip: 'Agregar ingrediente',
                  ),
                ],
              ),
              if (_ingredients.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                for (var i = 0; i < _ingredients.length; i++)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${_ingredients[i].name} (${_ingredients[i].grams.toStringAsFixed(0)}g)',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      '${_ingredients[i].kcal.toStringAsFixed(0)} kcal • P ${_ingredients[i].proteinG}g • C ${_ingredients[i].carbsG}g • G ${_ingredients[i].fatG}g',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                    trailing: IconButton(
                      icon: Icon(Icons.delete_outline_rounded,
                          color: palette.danger),
                      onPressed: () =>
                          setState(() => _ingredients.removeAt(i)),
                    ),
                  ),
              ],
              if (_localError != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _localError!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.danger,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              BlocBuilder<RecipesCubit, RecipesState>(
                builder: (context, state) {
                  final saving = state.status == RecipesStatus.submitting;
                  return FilledButton.icon(
                    key: const ValueKey<String>('save_recipe_button'),
                    onPressed: saving ? null : _saveRecipe,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(saving ? 'Guardando...' : 'Guardar receta'),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
