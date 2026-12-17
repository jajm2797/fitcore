import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../domain/entities/food_entities.dart';
import '../../domain/entities/nutrition_entities.dart';
import '../../domain/repositories/nutrition_repository.dart';
import '../bloc/barcode_lookup_cubit.dart';

/// Full-featured modal sheet for scanning product barcodes (camera + manual fallback)
/// and adjusting grams/portions before logging the meal.
class BarcodeScannerSheet extends StatefulWidget {
  const BarcodeScannerSheet({
    super.key,
    this.scannerPreviewOverride,
  });

  /// Optional widget replacing [MobileScanner] in headless widget tests.
  final Widget? scannerPreviewOverride;

  @override
  State<BarcodeScannerSheet> createState() => _BarcodeScannerSheetState();
}

class _BarcodeScannerSheetState extends State<BarcodeScannerSheet> {
  MobileScannerController? _scannerController;
  final TextEditingController _manualCodeCtrl = TextEditingController();
  final TextEditingController _gramsCtrl = TextEditingController(text: '100');

  bool _torchOn = false;
  MealType _mealType = MealType.lunch;
  String? _gramsError;

  @override
  void initState() {
    super.initState();
    if (widget.scannerPreviewOverride == null) {
      _scannerController = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    }
    _gramsCtrl.addListener(() {
      if (mounted) setState(() => _gramsError = null);
    });
  }

  @override
  void dispose() {
    _scannerController?.dispose();
    _manualCodeCtrl.dispose();
    _gramsCtrl.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    final cubit = context.read<BarcodeLookupCubit>();
    if (cubit.state.status != BarcodeLookupStatus.idle) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && BarcodeFood.validateBarcode(raw) != null) {
        HapticFeedback.mediumImpact();
        cubit.lookupBarcode(raw);
        break;
      }
    }
  }

  Future<void> _toggleTorch() async {
    final controller = _scannerController;
    if (controller == null) return;
    HapticFeedback.selectionClick();
    try {
      await controller.toggleTorch();
      if (mounted) {
        setState(() => _torchOn = !_torchOn);
      }
    } catch (_) {
      // Ignore torch failures when camera permission or hardware flash is unavailable.
    }
  }

  void _submitManualCode() {
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    context.read<BarcodeLookupCubit>().lookupBarcode(_manualCodeCtrl.text);
  }

  void _confirmScannedMeal(BarcodeFood food) {
    final grams = double.tryParse(_gramsCtrl.text.trim().replaceAll(',', '.'));
    if (grams == null || grams <= 0 || grams > 5000) {
      setState(() {
        _gramsError = 'Ingresa una porción válida (1 a 5000 g).';
      });
      return;
    }

    final portion = food.calculateForGrams(grams);
    final labelName = food.brand != null && food.brand!.trim().isNotEmpty
        ? '${food.name} (${food.brand})'
        : food.name;
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop(
      LogMealParams(
        mealType: _mealType,
        name: labelName,
        source: MealSource.manual,
        calories: portion.calories,
        proteinG: portion.proteinG,
        carbsG: portion.carbsG,
        fatsG: portion.fatsG,
        notes: 'Código de barras ${food.barcode} · ${portion.grams.round()} g',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Material(
      color: palette.surface,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadii.card),
      ),
      clipBehavior: Clip.antiAlias,
      child: FitCoreBottomSheetContainer(
        child: BlocBuilder<BarcodeLookupCubit, BarcodeLookupState>(
          builder: (context, state) {
            return SingleChildScrollView(
              child: switch (state.status) {
                BarcodeLookupStatus.loading => _buildLoadingView(
                    theme,
                    palette,
                    state.scannedCode ?? '',
                  ),
                BarcodeLookupStatus.found when state.food != null =>
                  _buildConfirmationView(theme, palette, state.food!),
                BarcodeLookupStatus.notFound || BarcodeLookupStatus.error =>
                  _buildErrorOrNotFoundView(theme, palette, state),
                BarcodeLookupStatus.idle || _ =>
                  _buildScannerView(theme, palette),
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildScannerView(ThemeData theme, AppPalette palette) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Escanear código de barras',
                style: theme.textTheme.headlineMedium,
              ),
            ),
            if (_scannerController != null)
              IconButton(
                key: const ValueKey<String>('barcode_torch_button'),
                tooltip: _torchOn ? 'Apagar linterna' : 'Encender linterna',
                onPressed: _toggleTorch,
                icon: Icon(
                  _torchOn
                      ? Icons.flash_on_rounded
                      : Icons.flash_off_rounded,
                  color: _torchOn ? palette.accent : palette.textSecondary,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Apunta al código de barras del empaque o ingrésalo manualmente.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: palette.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: Container(
            height: 220,
            decoration: BoxDecoration(
              color: palette.surfaceElevated,
              border: Border.all(color: palette.borderStrong),
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.scannerPreviewOverride != null)
                  widget.scannerPreviewOverride!
                else
                  MobileScanner(
                    controller: _scannerController,
                    onDetect: _onDetect,
                    errorBuilder: (context, error) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.videocam_off_rounded,
                                color: palette.warning,
                                size: AppIconSize.lg,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'No pudimos acceder a la cámara. Activa el permiso en Ajustes o escribe el código abajo.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: palette.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                IgnorePointer(
                  child: Center(
                    child: Container(
                      width: 220,
                      height: 110,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        border: Border.all(
                          color: palette.accent,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey<String>('barcode_manual_input'),
                controller: _manualCodeCtrl,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _submitManualCode(),
                decoration: const InputDecoration(
                  labelText: 'Código manual (8–14 dígitos)',
                  hintText: '7501055300075',
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            FilledButton(
              key: const ValueKey<String>('barcode_manual_submit'),
              onPressed: _submitManualCode,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, AppSpacing.minTouchTarget),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
              ),
              child: const Text('Buscar'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLoadingView(
    ThemeData theme,
    AppPalette palette,
    String code,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: palette.accent),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Buscando producto $code...',
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Consultando información nutricional en Open Food Facts.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: palette.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorOrNotFoundView(
    ThemeData theme,
    AppPalette palette,
    BarcodeLookupState state,
  ) {
    final isNotFound = state.status == BarcodeLookupStatus.notFound;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isNotFound ? 'Producto no encontrado' : 'No se pudo consultar',
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          key: const ValueKey<String>('barcode_error_banner'),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: isNotFound ? palette.accentSoft : palette.dangerSoft,
            borderRadius: BorderRadius.circular(AppRadii.control),
            border: Border.all(
              color: isNotFound ? palette.warning : palette.danger,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isNotFound
                    ? Icons.search_off_rounded
                    : Icons.error_outline_rounded,
                color: isNotFound ? palette.warning : palette.danger,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  state.errorMessage ?? 'Intenta con otro código.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton.icon(
          key: const ValueKey<String>('barcode_retry_button'),
          onPressed: () {
            HapticFeedback.lightImpact();
            context.read<BarcodeLookupCubit>().reset();
          },
          icon: const Icon(Icons.qr_code_scanner_rounded),
          label: const Text('Escanear otro código'),
        ),
      ],
    );
  }

  Widget _buildConfirmationView(
    ThemeData theme,
    AppPalette palette,
    BarcodeFood food,
  ) {
    final rawGrams = double.tryParse(_gramsCtrl.text.trim().replaceAll(',', '.'));
    final validGrams = rawGrams != null && rawGrams > 0 && rawGrams <= 5000
        ? rawGrams
        : 100.0;
    final portion = food.calculateForGrams(validGrams);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    food.name,
                    key: const ValueKey<String>('barcode_found_name'),
                    style: theme.textTheme.headlineMedium,
                  ),
                  if (food.brand != null && food.brand!.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.hairline),
                    Text(
                      food.brand!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: 'Escanear otro',
              onPressed: () => context.read<BarcodeLookupCubit>().reset(),
              icon: const Icon(Icons.qr_code_scanner_rounded),
            ),
          ],
        ),
        if (food.servingSize != null && food.servingSize!.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Porción sugerida: ${food.servingSize} · Base 100 g',
            style: theme.textTheme.bodySmall?.copyWith(
              color: palette.textMuted,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: MealType.values.map((type) {
            final selected = _mealType == type;
            return ChoiceChip(
              label: Text(type.labelEs),
              selected: selected,
              onSelected: (_) {
                HapticFeedback.selectionClick();
                setState(() => _mealType = type);
              },
              selectedColor: palette.accentSoft,
              backgroundColor: palette.surfaceElevated,
              side: BorderSide(
                color: selected ? palette.accent : palette.border,
              ),
            );
          }).toList(growable: false),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          key: const ValueKey<String>('barcode_grams_input'),
          controller: _gramsCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Cantidad consumida',
            suffixText: 'g',
            errorText: _gramsError,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          children: [50, 100, 150, 200].map((g) {
            return ActionChip(
              label: Text('$g g'),
              onPressed: () {
                HapticFeedback.selectionClick();
                _gramsCtrl.text = '$g';
              },
            );
          }).toList(growable: false),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: palette.surfaceElevated,
            borderRadius: BorderRadius.circular(AppRadii.readout),
            border: Border.all(color: palette.borderStrong),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${portion.calories.round()} kcal',
                key: const ValueKey<String>('barcode_portion_calories'),
                style: AppTheme.tabularFigures(
                  theme.textTheme.displaySmall?.copyWith(color: palette.accent),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Proteínas ${portion.proteinG.toStringAsFixed(1)} g · '
                'Carbohidratos ${portion.carbsG.toStringAsFixed(1)} g · '
                'Grasas ${portion.fatsG.toStringAsFixed(1)} g',
                style: AppTheme.tabularFigures(
                  theme.textTheme.bodySmall?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          key: const ValueKey<String>('barcode_confirm_save_button'),
          onPressed: () => _confirmScannedMeal(food),
          child: const Text('Registrar comida'),
        ),
      ],
    );
  }
}
