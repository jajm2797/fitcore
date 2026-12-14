import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_tokens.dart';

/// Modal bottom sheet for logging water intake via preset chips or a custom ml amount.
class HydrationLogBottomSheet extends StatefulWidget {
  const HydrationLogBottomSheet({super.key});

  @override
  State<HydrationLogBottomSheet> createState() =>
      _HydrationLogBottomSheetState();
}

class _HydrationLogBottomSheetState extends State<HydrationLogBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController(text: '250');
  static const List<int> _presets = [250, 500, 750, 1000];

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _selectPreset(int ml) {
    HapticFeedback.selectionClick();
    setState(() {
      _amountCtrl.text = '$ml';
    });
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    HapticFeedback.mediumImpact();
    final amount = int.parse(_amountCtrl.text.trim());
    Navigator.of(context).pop(amount);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg + bottomInset,
      ),
      child: Form(
        key: _formKey,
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
            Text('Registrar agua', style: theme.textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Elige una porción rápida o ingresa una cantidad personalizada.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: _presets.map((ml) {
                final selected = _amountCtrl.text.trim() == '$ml';
                return ChoiceChip(
                  label: Text('+$ml ml'),
                  selected: selected,
                  onSelected: (_) => _selectPreset(ml),
                  selectedColor: AppColors.secondarySoft,
                  backgroundColor: AppColors.surfaceElevated,
                  side: BorderSide(
                    color: selected ? AppColors.secondary : AppColors.border,
                  ),
                  labelStyle: theme.textTheme.labelMedium?.copyWith(
                    color: selected
                        ? AppColors.secondary
                        : AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }).toList(growable: false),
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Cantidad (ml)',
                hintText: '250',
                suffixText: 'ml',
              ),
              validator: (v) {
                final val = int.tryParse(v?.trim() ?? '');
                if (val == null || val < 1 || val > 5000) {
                  return 'Ingresa un valor entre 1 y 5000 ml.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.water_drop_rounded),
              label: const Text('Registrar agua'),
            ),
          ],
        ),
      ),
    );
  }
}
