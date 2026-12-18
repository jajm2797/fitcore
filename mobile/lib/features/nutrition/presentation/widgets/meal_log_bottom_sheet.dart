import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/timezone_provider.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../domain/entities/food_entities.dart';
import '../../domain/entities/nutrition_entities.dart';
import '../../domain/entities/parsed_food_item.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/repositories/food_catalog_repository.dart';
import '../../domain/repositories/nutrition_repository.dart';
import '../../domain/services/meal_photo_picker.dart';
import '../../domain/services/voice_input_service.dart';
import '../bloc/barcode_lookup_cubit.dart';
import '../bloc/food_catalog_bloc.dart';
import '../bloc/meal_entry_bloc.dart';
import '../bloc/recipes_cubit.dart';
import 'barcode_scanner_sheet.dart';
import 'copy_meals_bottom_sheet.dart';
import 'create_recipe_bottom_sheet.dart';

/// Modal bottom sheet for logging a meal from catalog, favorites, manual entry,
/// or Gemini AI photo estimation.
class MealLogBottomSheet extends StatefulWidget {
  const MealLogBottomSheet({
    super.key,
    required this.photoPicker,
    this.initialTab = 0,
    this.barcodeLookupCubitFactory,
    this.voiceInputService,
    this.foodCatalogRepository,
    this.recipesCubitFactory,
    this.nutritionRepository,
    this.timezoneProvider,
    this.targetDate,
  });

  final MealPhotoPicker photoPicker;
  final int initialTab;
  final BarcodeLookupCubit Function()? barcodeLookupCubitFactory;
  final VoiceInputService? voiceInputService;
  final FoodCatalogRepository? foodCatalogRepository;
  final RecipesCubit Function()? recipesCubitFactory;
  final NutritionRepository? nutritionRepository;
  final TimezoneProvider? timezoneProvider;
  final DateTime? targetDate;

  @override
  State<MealLogBottomSheet> createState() => _MealLogBottomSheetState();
}

class _MealLogBottomSheetState extends State<MealLogBottomSheet> {
  static const int _tabCatalog = 0;
  static const int _tabFavorites = 1;
  static const int _tabManual = 2;
  static const int _tabAiPhoto = 3;
  static const int _tabVoice = 4;
  static const int _tabRecipes = 5;

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _caloriesCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatsCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _hintCtrl = TextEditingController();

  // Catalog & portion controls.
  final _searchCtrl = TextEditingController();
  final _gramsCtrl = TextEditingController(text: '100');
  Timer? _searchDebounce;
  FoodItem? _selectedFood;
  bool _showCreateFoodForm = false;

  // Custom food inline form controllers.
  final _customFormKey = GlobalKey<FormState>();
  final _customNameCtrl = TextEditingController();
  final _customBrandCtrl = TextEditingController();
  final _customCalCtrl = TextEditingController();
  final _customProteinCtrl = TextEditingController();
  final _customCarbsCtrl = TextEditingController();
  final _customFatCtrl = TextEditingController();

  // Voice / natural-language parsing state.
  final _voiceTextCtrl = TextEditingController();
  bool _isVoiceListening = false;
  bool _isVoiceAnalyzing = false;
  String? _voiceError;
  List<ParsedFoodItem> _parsedVoiceItems = const [];
  RecipesCubit? _recipesCubit;

  late int _selectedTab;
  MealType _mealType = MealType.lunch;
  MealSource _source = MealSource.manual;
  String? _aiConfidence;
  bool _hasAiEstimate = false;
  bool _saveAsFavorite = false;
  String? _pickerError;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab;
    _gramsCtrl.addListener(_onGramsChanged);
    if (widget.recipesCubitFactory != null) {
      _recipesCubit = widget.recipesCubitFactory!()..loadRecipes();
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _gramsCtrl.removeListener(_onGramsChanged);
    _nameCtrl.dispose();
    _caloriesCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatsCtrl.dispose();
    _notesCtrl.dispose();
    _hintCtrl.dispose();
    _searchCtrl.dispose();
    _gramsCtrl.dispose();
    _customNameCtrl.dispose();
    _customBrandCtrl.dispose();
    _customCalCtrl.dispose();
    _customProteinCtrl.dispose();
    _customCarbsCtrl.dispose();
    _customFatCtrl.dispose();
    _voiceTextCtrl.dispose();
    _recipesCubit?.close();
    super.dispose();
  }

  void _onGramsChanged() {
    if (mounted) setState(() {});
  }

  FoodCatalogBloc? _maybeCatalogBloc(BuildContext context) {
    try {
      return context.read<FoodCatalogBloc>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  void _onSearchChanged(String value) {
    final bloc = _maybeCatalogBloc(context);
    if (bloc == null) return;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        bloc.add(FoodCatalogSearchRequested(value));
      }
    });
  }

  Future<void> _pickAndEstimate(MealPhotoSource source) async {
    HapticFeedback.lightImpact();
    setState(() => _pickerError = null);
    try {
      final path = await widget.photoPicker.pickCompressedPhoto(source);
      if (path == null || !mounted) return;
      context.read<MealEntryBloc>().add(
            MealPhotoEstimateRequested(
              filePath: path,
              hint: _hintCtrl.text.trim(),
            ),
          );
    } on PlatformException {
      if (!mounted) return;
      setState(() {
        _pickerError =
            'No pudimos acceder a la cámara o galería. Verifica los permisos en la configuración de tu dispositivo.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _pickerError =
            'No se pudo seleccionar la imagen. Inténtalo de nuevo.';
      });
    }
  }

  void _applyEstimate(MealEstimate estimate) {
    setState(() {
      _source = MealSource.aiPhoto;
      _aiConfidence = estimate.confidence;
      _hasAiEstimate = true;
      _nameCtrl.text = estimate.name;
      _caloriesCtrl.text = estimate.calories.round().toString();
      _proteinCtrl.text = estimate.proteinG.toStringAsFixed(1);
      _carbsCtrl.text = estimate.carbsG.toStringAsFixed(1);
      _fatsCtrl.text = estimate.fatsG.toStringAsFixed(1);
      _notesCtrl.text = estimate.notes;
    });
  }

  void _submitManualOrAi() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    HapticFeedback.mediumImpact();

    final calories = double.parse(_caloriesCtrl.text.trim().replaceAll(',', '.'));
    final protein = _parseOptionalMacro(_proteinCtrl.text);
    final carbs = _parseOptionalMacro(_carbsCtrl.text);
    final fats = _parseOptionalMacro(_fatsCtrl.text);
    final mealName = _nameCtrl.text.trim();

    if (_saveAsFavorite) {
      _maybeCatalogBloc(context)?.add(
        FoodCatalogFavoriteAdded(
          CreateFavoriteMealParams(
            mealType: _mealType,
            name: mealName,
            calories: calories,
            proteinG: protein,
            carbsG: carbs,
            fatsG: fats,
          ),
        ),
      );
    }

    context.read<MealEntryBloc>().add(
          MealLogSubmitted(
            LogMealParams(
              mealType: _mealType,
              name: mealName,
              source: _source,
              calories: calories,
              proteinG: protein,
              carbsG: carbs,
              fatsG: fats,
              notes: _notesCtrl.text.trim().isEmpty
                  ? null
                  : _notesCtrl.text.trim(),
            ),
          ),
        );
  }

  void _submitCatalogPortion() {
    final food = _selectedFood;
    if (food == null) return;
    final grams = double.tryParse(_gramsCtrl.text.trim().replaceAll(',', '.'));
    if (grams == null || grams <= 0 || grams > 5000) return;

    HapticFeedback.mediumImpact();
    final portion = food.calculateForGrams(grams);
    final mealName = '${food.name} (${portion.grams.round()} g)';

    if (_saveAsFavorite) {
      _maybeCatalogBloc(context)?.add(
        FoodCatalogFavoriteAdded(
          CreateFavoriteMealParams(
            mealType: _mealType,
            name: mealName,
            calories: portion.calories,
            proteinG: portion.proteinG,
            carbsG: portion.carbsG,
            fatsG: portion.fatsG,
          ),
        ),
      );
    }

    context.read<MealEntryBloc>().add(
          MealLogSubmitted(
            LogMealParams(
              mealType: _mealType,
              name: mealName,
              source: MealSource.manual,
              calories: portion.calories,
              proteinG: portion.proteinG,
              carbsG: portion.carbsG,
              fatsG: portion.fatsG,
            ),
          ),
        );
  }

  void _submitOneTapFavorite(FavoriteMeal fav) {
    HapticFeedback.mediumImpact();
    context.read<MealEntryBloc>().add(
          MealLogSubmitted(
            LogMealParams(
              mealType: fav.mealType,
              name: fav.name,
              source: MealSource.manual,
              calories: fav.calories,
              proteinG: fav.proteinG,
              carbsG: fav.carbsG,
              fatsG: fav.fatsG,
            ),
          ),
        );
  }

  Future<void> _openBarcodeScanner() async {
    final factory = widget.barcodeLookupCubitFactory;
    if (factory == null) return;
    HapticFeedback.lightImpact();
    final mealParams = await showModalBottomSheet<LogMealParams>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider<BarcodeLookupCubit>(
        create: (_) => factory(),
        child: BarcodeScannerSheet(photoPicker: widget.photoPicker),
      ),
    );
    if (mealParams != null && mounted) {
      context.read<MealEntryBloc>().add(MealLogSubmitted(mealParams));
    }
  }

  void _submitCustomFood() {
    if (!(_customFormKey.currentState?.validate() ?? false)) return;
    final bloc = _maybeCatalogBloc(context);
    if (bloc == null) return;
    HapticFeedback.mediumImpact();

    bloc.add(
      FoodCatalogCustomFoodCreated(
        CreateFoodParams(
          name: _customNameCtrl.text.trim(),
          brand: _customBrandCtrl.text.trim().isEmpty
              ? null
              : _customBrandCtrl.text.trim(),
          caloriesPer100g: double.parse(
            _customCalCtrl.text.trim().replaceAll(',', '.'),
          ),
          proteinPer100g: _parseOptionalMacro(_customProteinCtrl.text),
          carbsPer100g: _parseOptionalMacro(_customCarbsCtrl.text),
          fatPer100g: _parseOptionalMacro(_customFatCtrl.text),
        ),
      ),
    );
  }

  double _parseOptionalMacro(String raw) {
    final trimmed = raw.trim().replaceAll(',', '.');
    if (trimmed.isEmpty) return 0;
    return double.tryParse(trimmed) ?? 0;
  }

  String? _validateNonNegative(String? raw, String label, double maxVal) {
    final trimmed = raw?.trim().replaceAll(',', '.') ?? '';
    if (trimmed.isEmpty) return null;
    final val = double.tryParse(trimmed);
    if (val == null || val < 0 || val > maxVal) {
      return '$label: 0–${maxVal.round()}';
    }
    return null;
  }

  String _confidenceLabel(String raw) {
    return switch (raw) {
      'high' => 'Confianza alta',
      'low' => 'Confianza baja',
      _ => 'Confianza media',
    };
  }

  void _prefillFromFrequent(FrequentFood item) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedTab = _tabManual;
      _source = MealSource.manual;
      _hasAiEstimate = false;
      _aiConfidence = null;
      _mealType = item.mealType;
      _nameCtrl.text = item.name;
      _caloriesCtrl.text = item.calories.round().toString();
      _proteinCtrl.text = item.proteinG.toStringAsFixed(1);
      _carbsCtrl.text = item.carbsG.toStringAsFixed(1);
      _fatsCtrl.text = item.fatsG.toStringAsFixed(1);
      if (item.servingLabel != null && item.servingLabel!.isNotEmpty) {
        _notesCtrl.text = item.servingLabel!;
      }
    });
  }

  Widget _buildFrequentFoodsRow(
    BuildContext context,
    ThemeData theme,
    FoodCatalogBloc catalogBloc,
    bool isBusy,
  ) {
    return BlocBuilder<FoodCatalogBloc, FoodCatalogState>(
      bloc: catalogBloc,
      builder: (context, catState) {
        if (catState.frequentFoods.isEmpty) {
          return const SizedBox.shrink();
        }
        final palette = context.palette;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Frecuentes',
              style: theme.textTheme.labelMedium?.copyWith(
                color: palette.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              key: const ValueKey<String>('frequent_foods_row'),
              height: AppSpacing.minTouchTarget,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: catState.frequentFoods.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.xs),
                itemBuilder: (context, index) {
                  final item = catState.frequentFoods[index];
                  final subtitle = item.servingLabel != null
                      ? '${item.calories.round()} kcal · ${item.servingLabel}'
                      : '${item.calories.round()} kcal';
                  return ActionChip(
                    avatar: Icon(
                      Icons.history_rounded,
                      size: AppIconSize.xs,
                      color: palette.accent,
                    ),
                    label: Text('${item.name} ($subtitle)'),
                    onPressed:
                        isBusy ? null : () => _prefillFromFrequent(item),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final catalogBloc = _maybeCatalogBloc(context);

    return BlocConsumer<MealEntryBloc, MealEntryState>(
      listener: (context, state) {
        if (state is MealEntryEstimated) {
          HapticFeedback.selectionClick();
          _applyEstimate(state.estimate);
        } else if (state is MealEntrySuccess) {
          Navigator.of(context).pop(true);
        }
      },
      builder: (context, state) {
        final isBusy =
            state is MealEntryEstimating || state is MealEntrySubmitting;
        final showManualForm =
            _selectedTab == _tabManual || (_selectedTab == _tabAiPhoto && _hasAiEstimate);

        return FitCoreBottomSheetContainer(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Registrar comida',
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                    if (widget.barcodeLookupCubitFactory != null)
                      OutlinedButton.icon(
                        key: const ValueKey<String>('meal_scan_barcode_button'),
                        onPressed: isBusy ? null : _openBarcodeScanner,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, AppSpacing.minTouchTarget),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                        ),
                        icon: const Icon(
                          Icons.qr_code_scanner_rounded,
                          size: AppIconSize.sm,
                        ),
                        label: const Text('Escanear código'),
                      ),
                  ],
                ),
                if (widget.nutritionRepository != null &&
                    widget.timezoneProvider != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const ValueKey<String>('copy_from_other_day_button'),
                      onPressed: isBusy ? null : _openCopyMealsSheet,
                      icon: const Icon(
                        Icons.content_copy_rounded,
                        size: AppIconSize.sm,
                      ),
                      label: const Text('Copiar de ayer / otro día'),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                if (catalogBloc != null)
                  _buildFrequentFoodsRow(context, theme, catalogBloc, isBusy),
                _ModeSegmentedBar(
                  selectedIndex: _selectedTab,
                  onChanged: isBusy
                      ? null
                      : (idx) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedTab = idx;
                            if (idx == _tabManual && !_hasAiEstimate) {
                              _source = MealSource.manual;
                            }
                          });
                        },
                ),
                const SizedBox(height: AppSpacing.md),
                if (_pickerError != null) ...[
                  InlineErrorBanner(message: _pickerError!),
                  const SizedBox(height: AppSpacing.md),
                ] else if (state is MealEntryError) ...[
                  InlineErrorBanner(message: state.message),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (_selectedTab == _tabCatalog)
                  _buildCatalogSection(context, theme, catalogBloc, isBusy),
                if (_selectedTab == _tabFavorites)
                  _buildFavoritesSection(context, theme, catalogBloc, isBusy),
                if (_selectedTab == _tabVoice)
                  _buildVoiceSection(context, theme, isBusy),
                if (_selectedTab == _tabRecipes)
                  _buildRecipesSection(context, theme, isBusy),
                if (_selectedTab == _tabAiPhoto) ...[
                  TextField(
                    controller: _hintCtrl,
                    enabled: !isBusy,
                    maxLength: 200,
                    decoration: const InputDecoration(
                      labelText: 'Contexto adicional (opcional)',
                      hintText: 'Ej. Pechuga de pollo con arroz integral',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isBusy
                              ? null
                              : () => _pickAndEstimate(MealPhotoSource.camera),
                          icon: const Icon(Icons.camera_alt_rounded),
                          label: const Text('Cámara'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isBusy
                              ? null
                              : () => _pickAndEstimate(MealPhotoSource.gallery),
                          icon: const Icon(Icons.photo_library_rounded),
                          label: const Text('Galería'),
                        ),
                      ),
                    ],
                  ),
                  if (state is MealEntryEstimating) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: context.palette.surfaceElevated,
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        border: Border.all(color: context.palette.border),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: AppIconSize.md,
                            height: AppIconSize.md,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: context.palette.accent,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Analizando tu comida con IA...',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: context.palette.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_hasAiEstimate && _aiConfidence != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: context.palette.secondarySoft,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        border: Border.all(color: context.palette.secondary),
                      ),
                      child: Text(
                        'Estimación IA · ${_confidenceLabel(_aiConfidence!)} — Revisa antes de guardar',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: context.palette.secondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                ],
                if (showManualForm)
                  _buildManualOrAiForm(theme, state, isBusy),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCatalogSection(
    BuildContext context,
    ThemeData theme,
    FoodCatalogBloc? catalogBloc,
    bool isBusy,
  ) {
    if (catalogBloc == null) {
      return Text(
        'Catálogo no disponible en este contexto.',
        style: theme.textTheme.bodyMedium,
      );
    }

    return BlocConsumer<FoodCatalogBloc, FoodCatalogState>(
      listener: (context, catState) {
        if (catState.lastCreatedFood != null) {
          setState(() {
            _selectedFood = catState.lastCreatedFood;
            _showCreateFoodForm = false;
            _customNameCtrl.clear();
            _customBrandCtrl.clear();
            _customCalCtrl.clear();
            _customProteinCtrl.clear();
            _customCarbsCtrl.clear();
            _customFatCtrl.clear();
          });
        }
      },
      builder: (context, catState) {
        final gramsVal =
            double.tryParse(_gramsCtrl.text.trim().replaceAll(',', '.'));
        final validGrams =
            gramsVal != null && gramsVal > 0 && gramsVal <= 5000;
        final preview = (_selectedFood != null && validGrams)
            ? _selectedFood!.calculateForGrams(gramsVal)
            : null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (catState.errorMessage != null) ...[
              InlineErrorBanner(message: catState.errorMessage!),
              const SizedBox(height: AppSpacing.sm),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    enabled: !isBusy,
                    onChanged: _onSearchChanged,
                    decoration: const InputDecoration(
                      labelText: 'Buscar alimento',
                      hintText: 'Ej. arepa, pollo, avena',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                SizedBox(
                  height: AppSpacing.buttonHeight,
                  child: OutlinedButton.icon(
                    onPressed: isBusy
                        ? null
                        : () => setState(
                              () => _showCreateFoodForm = !_showCreateFoodForm,
                            ),
                    icon: Icon(
                      _showCreateFoodForm
                          ? Icons.close_rounded
                          : Icons.add_rounded,
                    ),
                    label: Text(_showCreateFoodForm ? 'Cerrar' : 'Nuevo'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_showCreateFoodForm) ...[
              _buildCreateCustomFoodForm(theme, catState.isMutating),
              const SizedBox(height: AppSpacing.md),
            ],
            if (catState.isLoadingFoods)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Center(
                  child: CircularProgressIndicator(color: context.palette.accent),
                ),
              )
            else if (catState.foods.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Text(
                  'No encontramos alimentos con ese nombre. Crea uno personalizado con "+ Nuevo".',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: context.palette.textSecondary,
                  ),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: catState.foods.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final food = catState.foods[index];
                    final selected = _selectedFood?.id == food.id;
                    return Material(
                      color: selected
                          ? context.palette.accentSoft
                          : context.palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      child: InkWell(
                        onTap: isBusy
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                setState(() => _selectedFood = food);
                              },
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: AppSpacing.minTouchTarget,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(AppRadii.control),
                            border: Border.all(
                              color: selected
                                  ? context.palette.accent
                                  : context.palette.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      food.name,
                                      style:
                                          theme.textTheme.titleSmall?.copyWith(
                                        color: context.palette.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${food.caloriesPer100g.round()} kcal / 100g · P ${food.proteinPer100g.toStringAsFixed(1)}g · C ${food.carbsPer100g.toStringAsFixed(1)}g · G ${food.fatPer100g.toStringAsFixed(1)}g',
                                      style: AppTheme.tabularFigures(
                                        theme.textTheme.bodySmall?.copyWith(
                                          color: context.palette.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (food.source == FoodSource.custom)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xs,
                                    vertical: AppSpacing.xxs,
                                  ),
                                  decoration: BoxDecoration(
                                    color: context.palette.surfaceMuted,
                                    borderRadius:
                                        BorderRadius.circular(AppRadii.pill),
                                  ),
                                  child: Text(
                                    'Propio',
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (_selectedFood != null) ...[
              const SizedBox(height: AppSpacing.md),
              _buildMealTypeSelector(theme, isBusy),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _gramsCtrl,
                enabled: !isBusy,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Porción (gramos)',
                  hintText: '100',
                  errorText: validGrams ? null : 'Ingresa entre 1 y 5000 g',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                children: [50, 100, 150, 200].map((g) {
                  return ActionChip(
                    label: Text('$g g'),
                    onPressed: isBusy
                        ? null
                        : () {
                            HapticFeedback.selectionClick();
                            _gramsCtrl.text = '$g';
                          },
                  );
                }).toList(growable: false),
              ),
              if (preview != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: context.palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: context.palette.borderStrong),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${preview.calories.round()} kcal',
                        style: AppTheme.tabularFigures(
                          theme.textTheme.headlineSmall?.copyWith(
                            color: context.palette.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        'Prot ${preview.proteinG.toStringAsFixed(1)} g · Carb ${preview.carbsG.toStringAsFixed(1)} g · Gras ${preview.fatsG.toStringAsFixed(1)} g',
                        style: AppTheme.tabularFigures(
                          theme.textTheme.bodyMedium?.copyWith(
                            color: context.palette.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              _buildSaveFavoriteSwitch(theme, isBusy),
              const SizedBox(height: AppSpacing.sm),
              FilledButton(
                onPressed: (!isBusy && validGrams) ? _submitCatalogPortion : null,
                child: isBusy
                    ? SizedBox(
                        width: AppIconSize.md,
                        height: AppIconSize.md,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: context.palette.onAccent,
                        ),
                      )
                    : const Text('Registrar porción'),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildCreateCustomFoodForm(ThemeData theme, bool isMutating) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: context.palette.borderStrong),
      ),
      child: Form(
        key: _customFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nuevo alimento (por 100 g)', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _customNameCtrl,
              enabled: !isMutating,
              decoration: const InputDecoration(
                labelText: 'Nombre del alimento',
                hintText: 'Ej. Pan de yuca casero',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Ingresa un nombre' : null,
            ),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _customBrandCtrl,
              enabled: !isMutating,
              decoration: const InputDecoration(
                labelText: 'Marca (opcional)',
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _customCalCtrl,
                    enabled: !isMutating,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'kcal / 100g'),
                    validator: (v) {
                      final val =
                          double.tryParse((v ?? '').trim().replaceAll(',', '.'));
                      if (val == null || val < 0 || val > 1000) {
                        return '0–1000';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: TextFormField(
                    controller: _customProteinCtrl,
                    enabled: !isMutating,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Prot / 100g'),
                    validator: (v) => _validateNonNegative(v, 'Prot', 100),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _customCarbsCtrl,
                    enabled: !isMutating,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Carb / 100g'),
                    validator: (v) => _validateNonNegative(v, 'Carb', 100),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: TextFormField(
                    controller: _customFatCtrl,
                    enabled: !isMutating,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Gras / 100g'),
                    validator: (v) => _validateNonNegative(v, 'Gras', 100),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(
              onPressed: isMutating ? null : _submitCustomFood,
              child: isMutating
                  ? SizedBox(
                      width: AppIconSize.md,
                      height: AppIconSize.md,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: context.palette.onAccent,
                      ),
                    )
                  : const Text('Guardar alimento'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFavoritesSection(
    BuildContext context,
    ThemeData theme,
    FoodCatalogBloc? catalogBloc,
    bool isBusy,
  ) {
    if (catalogBloc == null) {
      return Text(
        'Favoritos no disponibles en este contexto.',
        style: theme.textTheme.bodyMedium,
      );
    }

    return BlocBuilder<FoodCatalogBloc, FoodCatalogState>(
      builder: (context, catState) {
        if (catState.isLoadingFavorites) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Center(
              child: CircularProgressIndicator(color: context.palette.accent),
            ),
          );
        }

        if (catState.favorites.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: context.palette.surfaceElevated,
              borderRadius: BorderRadius.circular(AppRadii.control),
              border: Border.all(color: context.palette.border),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.bookmark_border_rounded,
                  color: context.palette.textMuted,
                  size: AppIconSize.lg,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Sin favoritos guardados',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Activa "Guardar como favorito" en Catálogo o Manual para registrar tus platos frecuentes en un toque.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: context.palette.textSecondary,
                  ),
                ),
              ],
            ),
          );
        }

        return ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: catState.favorites.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
            itemBuilder: (context, index) {
              final fav = catState.favorites[index];
              return Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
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
                            '${fav.mealType.labelEs} · ${fav.name}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: context.palette.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            '${fav.calories.round()} kcal · P ${fav.proteinG.toStringAsFixed(0)}g · C ${fav.carbsG.toStringAsFixed(0)}g · G ${fav.fatsG.toStringAsFixed(0)}g',
                            style: AppTheme.tabularFigures(
                              theme.textTheme.bodySmall?.copyWith(
                                color: context.palette.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: isBusy
                          ? null
                          : () => catalogBloc.add(
                                FoodCatalogFavoriteDeleted(fav.id),
                              ),
                      tooltip: 'Eliminar favorito',
                      constraints: const BoxConstraints(
                        minWidth: AppSpacing.minTouchTarget,
                        minHeight: AppSpacing.minTouchTarget,
                      ),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: context.palette.textMuted,
                        size: AppIconSize.sm,
                      ),
                    ),
                    FilledButton(
                      onPressed:
                          isBusy ? null : () => _submitOneTapFavorite(fav),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, AppSpacing.minTouchTarget),
                      ),
                      child: const Text('Registrar'),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildMealTypeSelector(ThemeData theme, bool isBusy) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Momento del día', style: theme.textTheme.labelMedium),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: MealType.values.map((type) {
            final selected = _mealType == type;
            return ChoiceChip(
              label: Text(type.labelEs),
              selected: selected,
              onSelected:
                  isBusy ? null : (_) => setState(() => _mealType = type),
              selectedColor: context.palette.accentSoft,
              backgroundColor: context.palette.surfaceElevated,
              side: BorderSide(
                color: selected ? context.palette.accent : context.palette.border,
              ),
              labelStyle: theme.textTheme.labelMedium?.copyWith(
                color: selected ? context.palette.accent : context.palette.textSecondary,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            );
          }).toList(growable: false),
        ),
      ],
    );
  }

  Widget _buildSaveFavoriteSwitch(ThemeData theme, bool isBusy) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      title: Text(
        'Guardar como favorito',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: context.palette.textPrimary,
        ),
      ),
      activeThumbColor: context.palette.accent,
      value: _saveAsFavorite,
      onChanged: isBusy
          ? null
          : (val) {
              HapticFeedback.selectionClick();
              setState(() => _saveAsFavorite = val);
            },
    );
  }

  Widget _buildManualOrAiForm(
    ThemeData theme,
    MealEntryState state,
    bool isBusy,
  ) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildMealTypeSelector(theme, isBusy),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _nameCtrl,
            enabled: !isBusy,
            maxLength: 160,
            decoration: const InputDecoration(
              labelText: 'Nombre de la comida',
              hintText: 'Ej. Pollo con arroz y ensalada',
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) {
                return 'Ingresa el nombre de la comida';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _caloriesCtrl,
                  enabled: !isBusy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Calorías (kcal)',
                    hintText: '520',
                  ),
                  validator: (v) {
                    final raw = v?.trim().replaceAll(',', '.') ?? '';
                    final val = double.tryParse(raw);
                    if (val == null || val < 0 || val > 10000) {
                      return '0–10000';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextFormField(
                  controller: _proteinCtrl,
                  enabled: !isBusy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Proteína (g)',
                    hintText: '42',
                  ),
                  validator: (v) => _validateNonNegative(v, 'Proteína', 500),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _carbsCtrl,
                  enabled: !isBusy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Carbohidratos (g)',
                    hintText: '55',
                  ),
                  validator: (v) => _validateNonNegative(v, 'Carbs', 1000),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextFormField(
                  controller: _fatsCtrl,
                  enabled: !isBusy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Grasas (g)',
                    hintText: '14',
                  ),
                  validator: (v) => _validateNonNegative(v, 'Grasas', 500),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          TextFormField(
            controller: _notesCtrl,
            enabled: !isBusy,
            maxLines: 2,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Notas (opcional)',
              hintText: 'Ingredientes o porción aproximada',
            ),
          ),
          if (_maybeCatalogBloc(context) != null)
            _buildSaveFavoriteSwitch(theme, isBusy),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: isBusy ? null : _submitManualOrAi,
            child: state is MealEntrySubmitting
                ? SizedBox(
                    width: AppIconSize.md,
                    height: AppIconSize.md,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: context.palette.onAccent,
                    ),
                  )
                : Text(
                    _hasAiEstimate ? 'Confirmar y guardar' : 'Guardar comida',
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _openCopyMealsSheet() async {
    final repo = widget.nutritionRepository;
    final tzProvider = widget.timezoneProvider;
    if (repo == null || tzProvider == null) return;
    HapticFeedback.lightImpact();
    final copiedCount = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CopyMealsBottomSheet(
        nutritionRepository: repo,
        timezoneProvider: tzProvider,
        targetDate: widget.targetDate ?? DateTime.now(),
      ),
    );
    if (copiedCount != null && copiedCount > 0 && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _toggleVoiceDictation() async {
    final voice = widget.voiceInputService;
    if (voice == null) {
      setState(() => _voiceError = 'El dictado por voz no está disponible.');
      return;
    }
    if (_isVoiceListening) {
      await voice.stopListening();
      if (mounted) setState(() => _isVoiceListening = false);
      return;
    }
    setState(() {
      _isVoiceListening = true;
      _voiceError = null;
    });
    await voice.startListening(
      onResult: (text, isFinal) {
        if (!mounted) return;
        setState(() {
          _voiceTextCtrl.text = text;
          if (isFinal) _isVoiceListening = false;
        });
      },
      onError: (msg) {
        if (!mounted) return;
        setState(() {
          _isVoiceListening = false;
          _voiceError = msg;
        });
      },
      onDone: () {
        if (mounted) setState(() => _isVoiceListening = false);
      },
    );
  }

  Future<void> _analyzeVoiceText() async {
    final repo = widget.foodCatalogRepository;
    final text = _voiceTextCtrl.text.trim();
    if (text.isEmpty) {
      setState(() => _voiceError = 'Describe o dicta tu comida primero.');
      return;
    }
    if (repo == null) {
      setState(() => _voiceError = 'Análisis de texto no disponible.');
      return;
    }
    setState(() {
      _isVoiceAnalyzing = true;
      _voiceError = null;
    });
    final res = await repo.parseMealText(text);
    if (!mounted) return;
    res.fold(
      (failure) => setState(() {
        _isVoiceAnalyzing = false;
        _voiceError = failure.message;
      }),
      (items) => setState(() {
        _isVoiceAnalyzing = false;
        _parsedVoiceItems = items;
      }),
    );
  }

  void _saveParsedVoiceItems() {
    if (_parsedVoiceItems.isEmpty) return;
    HapticFeedback.mediumImpact();
    final mealBloc = context.read<MealEntryBloc>();
    for (final item in _parsedVoiceItems) {
      mealBloc.add(
        MealLogSubmitted(
          LogMealParams(
            mealType: _mealType,
            name: '${item.name} (${item.grams.round()}g)',
            source: MealSource.manual,
            calories: item.kcal,
            proteinG: item.proteinG,
            carbsG: item.carbsG,
            fatsG: item.fatG,
          ),
        ),
      );
    }
  }

  Widget _buildVoiceSection(
    BuildContext context,
    ThemeData theme,
    bool isBusy,
  ) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildMealTypeSelector(theme, isBusy),
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey<String>('voice_meal_text_field'),
                controller: _voiceTextCtrl,
                maxLines: 3,
                maxLength: 500,
                enabled: !isBusy && !_isVoiceAnalyzing,
                decoration: const InputDecoration(
                  labelText: 'Describe tu comida',
                  hintText:
                      'Ej. Dos huevos revueltos con una arepa y queso blanco',
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            IconButton.filledTonal(
              key: const ValueKey<String>('voice_mic_button'),
              onPressed: isBusy ? null : _toggleVoiceDictation,
              style: IconButton.styleFrom(
                minimumSize: const Size(
                  AppSpacing.minTouchTarget,
                  AppSpacing.minTouchTarget,
                ),
              ),
              icon: Icon(
                _isVoiceListening ? Icons.stop_rounded : Icons.mic_rounded,
                color: _isVoiceListening ? palette.danger : palette.accent,
              ),
              tooltip: _isVoiceListening ? 'Detener dictado' : 'Dictar comida',
            ),
          ],
        ),
        if (_isVoiceListening) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Escuchando en español...',
            style: theme.textTheme.labelMedium?.copyWith(color: palette.accent),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        FilledButton.icon(
          key: const ValueKey<String>('voice_analyze_button'),
          onPressed: isBusy || _isVoiceAnalyzing ? null : _analyzeVoiceText,
          icon: _isVoiceAnalyzing
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: palette.onAccent,
                  ),
                )
              : const Icon(Icons.auto_awesome_rounded),
          label: Text(_isVoiceAnalyzing ? 'Analizando...' : 'Analizar'),
        ),
        if (_voiceError != null) ...[
          const SizedBox(height: AppSpacing.sm),
          InlineErrorBanner(message: _voiceError!),
        ],
        if (_parsedVoiceItems.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            'Alimentos detectados (ajusta las porciones si deseas):',
            style: theme.textTheme.labelMedium?.copyWith(
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (var i = 0; i < _parsedVoiceItems.length; i++)
            _ParsedFoodItemCard(
              index: i,
              item: _parsedVoiceItems[i],
              onGramsChanged: (newGrams) {
                setState(() {
                  final next = List<ParsedFoodItem>.from(_parsedVoiceItems);
                  next[i] = next[i].scaledToGrams(newGrams);
                  _parsedVoiceItems = next;
                });
              },
              onRemove: () {
                setState(() {
                  final next = List<ParsedFoodItem>.from(_parsedVoiceItems);
                  next.removeAt(i);
                  _parsedVoiceItems = next;
                });
              },
            ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            key: const ValueKey<String>('voice_save_meals_button'),
            onPressed: isBusy ? null : _saveParsedVoiceItems,
            icon: const Icon(Icons.check_rounded),
            label: Text('Guardar ${_parsedVoiceItems.length} ítem(s)'),
          ),
        ],
      ],
    );
  }

  Future<void> _openCreateRecipeSheet() async {
    final cubit = _recipesCubit;
    if (cubit == null) return;
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider<RecipesCubit>.value(
        value: cubit,
        child: CreateRecipeBottomSheet(
          foodCatalogRepository: widget.foodCatalogRepository,
          voiceInputService: widget.voiceInputService,
        ),
      ),
    );
  }

  Future<void> _openLogRecipeDialog(Recipe recipe) async {
    final cubit = _recipesCubit;
    if (cubit == null) return;
    double servingsEaten = 1.0;
    MealType selectedType = _mealType;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final scaled = recipe.scaleForServings(servingsEaten);
            final palette = ctx.palette;
            return AlertDialog(
              title: Text(recipe.name),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Porciones consumidas:',
                    style: Theme.of(ctx).textTheme.labelMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: [
                      for (final p in const [0.5, 1.0, 1.5, 2.0])
                        ChoiceChip(
                          label: Text(p == p.roundToDouble()
                              ? p.toStringAsFixed(0)
                              : p.toString()),
                          selected: servingsEaten == p,
                          onSelected: (_) =>
                              setDialogState(() => servingsEaten = p),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: [
                      for (final t in MealType.values)
                        ChoiceChip(
                          label: Text(t.labelEs),
                          selected: selectedType == t,
                          onSelected: (_) =>
                              setDialogState(() => selectedType = t),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    '${scaled.kcal.toStringAsFixed(0)} kcal • P ${scaled.proteinG.toStringAsFixed(1)}g • C ${scaled.carbsG.toStringAsFixed(1)}g • G ${scaled.fatG.toStringAsFixed(1)}g',
                    style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                          color: palette.accent,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  key: const ValueKey<String>('confirm_log_recipe_btn'),
                  onPressed: () => Navigator.of(dialogCtx).pop(true),
                  child: const Text('Registrar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true && mounted) {
      final ok = await cubit.logRecipe(
        recipeId: recipe.id,
        mealType: selectedType,
        servingsEaten: servingsEaten,
      );
      if (ok && mounted) {
        Navigator.of(context).pop(true);
      }
    }
  }

  Widget _buildRecipesSection(
    BuildContext context,
    ThemeData theme,
    bool isBusy,
  ) {
    final palette = context.palette;
    final cubit = _recipesCubit;
    if (cubit == null) {
      return Text(
        'Módulo de recetas no disponible.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: palette.textSecondary,
        ),
      );
    }

    return BlocBuilder<RecipesCubit, RecipesState>(
      bloc: cubit,
      builder: (context, state) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.tonalIcon(
              key: const ValueKey<String>('open_create_recipe_button'),
              onPressed: isBusy ? null : _openCreateRecipeSheet,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Crear receta'),
            ),
            const SizedBox(height: AppSpacing.md),
            if (state.status == RecipesStatus.loading && state.recipes.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state.recipes.isEmpty)
              Text(
                'Aún no tienes recetas guardadas. Crea una para calcular sus macros por porción automáticamente.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: palette.textSecondary,
                ),
              )
            else
              for (final recipe in state.recipes)
                Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: ListTile(
                    key: ValueKey<String>('recipe_item_${recipe.id}'),
                    onTap: () => _openLogRecipeDialog(recipe),
                    title: Text(
                      recipe.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '${recipe.perServingMacros.kcal.toStringAsFixed(0)} kcal / porción • P ${recipe.perServingMacros.proteinG.toStringAsFixed(1)}g • C ${recipe.perServingMacros.carbsG.toStringAsFixed(1)}g • G ${recipe.perServingMacros.fatG.toStringAsFixed(1)}g',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                    trailing: IconButton(
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: palette.danger,
                      ),
                      onPressed: () => cubit.deleteRecipe(recipe.id),
                    ),
                  ),
                ),
            if (state.errorMessage != null) ...[
              const SizedBox(height: AppSpacing.sm),
              InlineErrorBanner(message: state.errorMessage!),
            ],
          ],
        );
      },
    );
  }
}

class _ParsedFoodItemCard extends StatelessWidget {
  const _ParsedFoodItemCard({
    required this.index,
    required this.item,
    required this.onGramsChanged,
    required this.onRemove,
  });

  final int index;
  final ParsedFoodItem item;
  final ValueChanged<double> onGramsChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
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
                Text(
                  item.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.kcal.toStringAsFixed(0)} kcal • P ${item.proteinG.toStringAsFixed(1)}g • C ${item.carbsG.toStringAsFixed(1)}g • G ${item.fatG.toStringAsFixed(1)}g',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 72,
            child: TextFormField(
              key: ValueKey<String>('voice_item_grams_$index'),
              initialValue: item.grams.round().toString(),
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                isDense: true,
                suffixText: 'g',
              ),
              onChanged: (raw) {
                final g = double.tryParse(raw.trim().replaceAll(',', '.'));
                if (g != null && g > 0) {
                  onGramsChanged(g);
                }
              },
            ),
          ),
          IconButton(
            onPressed: onRemove,
            icon: Icon(Icons.close_rounded, color: palette.textMuted),
            tooltip: 'Quitar',
          ),
        ],
      ),
    );
  }
}

class _ModeSegmentedBar extends StatelessWidget {
  const _ModeSegmentedBar({
    required this.selectedIndex,
    required this.onChanged,
  });

  final int selectedIndex;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xxs),
      decoration: BoxDecoration(
        color: context.palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: context.palette.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: _SegmentButton(
                  icon: Icons.restaurant_menu_rounded,
                  label: 'Catálogo',
                  selected: selectedIndex == 0,
                  onTap: onChanged == null ? null : () => onChanged!(0),
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: _SegmentButton(
                  icon: Icons.bookmark_rounded,
                  label: 'Favoritos',
                  selected: selectedIndex == 1,
                  onTap: onChanged == null ? null : () => onChanged!(1),
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: _SegmentButton(
                  icon: Icons.edit_note_rounded,
                  label: 'Manual',
                  selected: selectedIndex == 2,
                  onTap: onChanged == null ? null : () => onChanged!(2),
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: _SegmentButton(
                  icon: Icons.auto_awesome_rounded,
                  label: 'Foto IA',
                  selected: selectedIndex == 3,
                  onTap: onChanged == null ? null : () => onChanged!(3),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Row(
            children: [
              Expanded(
                child: _SegmentButton(
                  icon: Icons.mic_rounded,
                  label: 'Voz IA',
                  selected: selectedIndex == 4,
                  onTap: onChanged == null ? null : () => onChanged!(4),
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: _SegmentButton(
                  icon: Icons.menu_book_rounded,
                  label: 'Recetas',
                  selected: selectedIndex == 5,
                  onTap: onChanged == null ? null : () => onChanged!(5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected ? context.palette.accent : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadii.readout),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.readout),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: AppIconSize.sm,
                  color: selected ? context.palette.onAccent : context.palette.textSecondary,
                ),
                const SizedBox(width: AppSpacing.xxs),
                Text(
                  label,
                  maxLines: 1,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color:
                        selected ? context.palette.onAccent : context.palette.textSecondary,
                    fontWeight: FontWeight.w600,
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
