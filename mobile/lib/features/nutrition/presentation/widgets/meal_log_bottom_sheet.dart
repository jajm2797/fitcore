import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../domain/entities/nutrition_entities.dart';
import '../../domain/repositories/nutrition_repository.dart';
import '../../domain/services/meal_photo_picker.dart';
import '../bloc/meal_entry_bloc.dart';

/// Modal bottom sheet for logging a meal manually or via Gemini AI photo estimation.
class MealLogBottomSheet extends StatefulWidget {
  const MealLogBottomSheet({
    super.key,
    required this.photoPicker,
    this.initialTab = 0,
  });

  final MealPhotoPicker photoPicker;
  final int initialTab;

  @override
  State<MealLogBottomSheet> createState() => _MealLogBottomSheetState();
}

class _MealLogBottomSheetState extends State<MealLogBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _caloriesCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatsCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _hintCtrl = TextEditingController();

  late int _selectedTab;
  MealType _mealType = MealType.lunch;
  MealSource _source = MealSource.manual;
  String? _aiConfidence;
  bool _hasAiEstimate = false;
  String? _pickerError;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _caloriesCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatsCtrl.dispose();
    _notesCtrl.dispose();
    _hintCtrl.dispose();
    super.dispose();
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

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    HapticFeedback.mediumImpact();

    final calories = double.parse(_caloriesCtrl.text.trim().replaceAll(',', '.'));
    final protein = _parseOptionalMacro(_proteinCtrl.text);
    final carbs = _parseOptionalMacro(_carbsCtrl.text);
    final fats = _parseOptionalMacro(_fatsCtrl.text);

    context.read<MealEntryBloc>().add(
          MealLogSubmitted(
            LogMealParams(
              mealType: _mealType,
              name: _nameCtrl.text.trim(),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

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
        final showForm = _selectedTab == 0 || _hasAiEstimate;

        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.lg + bottomInset,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                Text('Registrar comida', style: theme.textTheme.headlineMedium),
                const SizedBox(height: AppSpacing.sm),
                _ModeSegmentedBar(
                  selectedIndex: _selectedTab,
                  onChanged: isBusy
                      ? null
                      : (idx) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedTab = idx;
                            if (idx == 0 && !_hasAiEstimate) {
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
                if (_selectedTab == 1) ...[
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
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: AppIconSize.md,
                            height: AppIconSize.md,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: AppColors.accent,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Analizando tu comida con IA...',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppColors.textPrimary,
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
                        color: AppColors.secondarySoft,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        border: Border.all(color: AppColors.secondary),
                      ),
                      child: Text(
                        'Estimación IA · ${_confidenceLabel(_aiConfidence!)} — Revisa antes de guardar',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                ],
                if (showForm)
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Momento del día',
                          style: theme.textTheme.labelMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: MealType.values.map((type) {
                            final selected = _mealType == type;
                            return ChoiceChip(
                              label: Text(type.labelEs),
                              selected: selected,
                              onSelected: isBusy
                                  ? null
                                  : (_) => setState(() => _mealType = type),
                              selectedColor: AppColors.accentSoft,
                              backgroundColor: AppColors.surfaceElevated,
                              side: BorderSide(
                                color: selected
                                    ? AppColors.accent
                                    : AppColors.border,
                              ),
                              labelStyle: theme.textTheme.labelMedium?.copyWith(
                                color: selected
                                    ? AppColors.accent
                                    : AppColors.textSecondary,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            );
                          }).toList(growable: false),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextFormField(
                          controller: _nameCtrl,
                          enabled: !isBusy,
                          maxLength: 160,
                          decoration: const InputDecoration(
                            labelText: 'Nombre de la comida',
                            hintText: 'Ej. Pollo a la plancha con arroz',
                            counterText: '',
                          ),
                          validator: (v) {
                            final trimmed = v?.trim() ?? '';
                            if (trimmed.isEmpty) {
                              return 'Ingresa el nombre de la comida.';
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
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Calorías (kcal)',
                                  hintText: '520',
                                ),
                                validator: (v) {
                                  final trimmed =
                                      v?.trim().replaceAll(',', '.') ?? '';
                                  final val = double.tryParse(trimmed);
                                  if (val == null || val < 0 || val > 10000) {
                                    return '0–10000 kcal';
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
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Proteína (g)',
                                  hintText: '38',
                                ),
                                validator: (v) =>
                                    _validateNonNegative(v, 'Proteína', 500),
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
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Carbohidratos (g)',
                                  hintText: '55',
                                ),
                                validator: (v) =>
                                    _validateNonNegative(v, 'Carbs', 1000),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: TextFormField(
                                controller: _fatsCtrl,
                                enabled: !isBusy,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Grasas (g)',
                                  hintText: '14',
                                ),
                                validator: (v) =>
                                    _validateNonNegative(v, 'Grasas', 500),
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
                        const SizedBox(height: AppSpacing.md),
                        FilledButton(
                          onPressed: isBusy ? null : _submit,
                          child: state is MealEntrySubmitting
                              ? const SizedBox(
                                  width: AppIconSize.md,
                                  height: AppIconSize.md,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: AppColors.onAccent,
                                  ),
                                )
                              : Text(
                                  _hasAiEstimate
                                      ? 'Confirmar y guardar'
                                      : 'Guardar comida',
                                ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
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
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentButton(
              icon: Icons.edit_note_rounded,
              label: 'Manual',
              selected: selectedIndex == 0,
              onTap: onChanged == null ? null : () => onChanged!(0),
            ),
          ),
          const SizedBox(width: AppSpacing.xxs),
          Expanded(
            child: _SegmentButton(
              icon: Icons.auto_awesome_rounded,
              label: 'Foto IA',
              selected: selectedIndex == 1,
              onTap: onChanged == null ? null : () => onChanged!(1),
            ),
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
      color: selected ? AppColors.accent : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadii.readout),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.readout),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: AppIconSize.sm,
                color: selected ? AppColors.onAccent : AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color:
                      selected ? AppColors.onAccent : AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
