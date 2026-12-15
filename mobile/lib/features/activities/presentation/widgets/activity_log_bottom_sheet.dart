import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../domain/entities/activity_entities.dart';
import '../../domain/repositories/activities_repository.dart';
import '../bloc/daily_activities_bloc.dart';

/// Modal bottom sheet for logging a workout or physical activity session.
class ActivityLogBottomSheet extends StatefulWidget {
  const ActivityLogBottomSheet({super.key});

  @override
  State<ActivityLogBottomSheet> createState() => _ActivityLogBottomSheetState();
}

class _ActivityLogBottomSheetState extends State<ActivityLogBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _durationController = TextEditingController(text: '45');
  final _caloriesController = TextEditingController(text: '300');
  final _notesController = TextEditingController();

  ActivityType _selectedType = ActivityType.strength;
  bool _submitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _durationController.dispose();
    _caloriesController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    HapticFeedback.mediumImpact();

    setState(() => _submitting = true);
    final completer = Completer<bool>();
    final duration = int.parse(_durationController.text.trim());
    final calories = double.parse(
      _caloriesController.text.trim().replaceAll(',', '.'),
    );
    final notesText = _notesController.text.trim();

    context.read<DailyActivitiesBloc>().add(
          DailyActivitySubmitted(
            LogActivityParams(
              activityType: _selectedType,
              title: _titleController.text.trim(),
              durationMinutes: duration,
              caloriesBurned: calories,
              notes: notesText.isEmpty ? null : notesText,
            ),
            resultCompleter: completer,
          ),
        );

    final ok = await completer.future;
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      Navigator.of(context).pop(true);
    }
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
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
              Text(
                'Registrar actividad',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Añade tu entrenamiento o sesión cardiovascular de hoy.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: ActivityType.values.map((type) {
                  final selected = type == _selectedType;
                  return ChoiceChip(
                    label: Text(type.labelEs),
                    selected: selected,
                    onSelected: _submitting
                        ? null
                        : (value) {
                            if (value) {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedType = type);
                            }
                          },
                  );
                }).toList(growable: false),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _titleController,
                enabled: !_submitting,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Título de la sesión',
                  hintText: 'Ej. Pierna y core, Spinning 45m',
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return 'Ingresa un título para la actividad';
                  }
                  if (trimmed.length > 160) {
                    return 'Máximo 160 caracteres';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _durationController,
                      enabled: !_submitting,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Duración (min)',
                      ),
                      validator: (value) {
                        final parsed = int.tryParse(value?.trim() ?? '');
                        if (parsed == null || parsed < 1 || parsed > 720) {
                          return 'Entre 1 y 720';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: TextFormField(
                      controller: _caloriesController,
                      enabled: !_submitting,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Calorías (kcal)',
                      ),
                      validator: (value) {
                        final parsed = double.tryParse(
                          (value?.trim() ?? '').replaceAll(',', '.'),
                        );
                        if (parsed == null || parsed < 0 || parsed > 5000) {
                          return 'Entre 0 y 5000';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _notesController,
                enabled: !_submitting,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notas (opcional)',
                  hintText: 'Sensaciones, cargas o ritmo promedio',
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.length > 500) {
                    return 'Máximo 500 caracteres';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                height: AppSpacing.buttonHeight,
                child: FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          width: AppIconSize.sm,
                          height: AppIconSize.sm,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Guardar actividad'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
