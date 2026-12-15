import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fitcore_widgets.dart';
import '../../domain/entities/training_entities.dart';
import '../bloc/training_bloc.dart';

/// Modal bottom sheet for browsing exercises by muscle group and creating custom ones.
class ExerciseCatalogSheet extends StatefulWidget {
  const ExerciseCatalogSheet({super.key});

  @override
  State<ExerciseCatalogSheet> createState() => _ExerciseCatalogSheetState();
}

class _ExerciseCatalogSheetState extends State<ExerciseCatalogSheet> {
  MuscleGroup? _selectedGroup;
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  bool _showCreateForm = false;
  final TextEditingController _customNameController = TextEditingController();
  MuscleGroup _customGroup = MuscleGroup.chest;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _customNameController.dispose();
    super.dispose();
  }

  void _triggerSearch() {
    context.read<TrainingBloc>().add(
          TrainingExercisesSearched(
            muscleGroup: _selectedGroup,
            query: _searchController.text,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return FitCoreBottomSheetContainer(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Catálogo de ejercicios',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    setState(() => _showCreateForm = !_showCreateForm);
                  },
                  icon: Icon(
                    _showCreateForm ? Icons.close_rounded : Icons.add_rounded,
                  ),
                  label: Text(_showCreateForm ? 'Cancelar' : 'Nuevo'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            if (_showCreateForm) ...[
              TextField(
                controller: _customNameController,
                decoration: const InputDecoration(
                  labelText: 'Nombre del ejercicio',
                  hintText: 'Ej. Press con banda elástica',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              DropdownButtonFormField<MuscleGroup>(
                initialValue: _customGroup,
                decoration: const InputDecoration(labelText: 'Zona muscular'),
                items: MuscleGroup.values
                    .map(
                      (g) => DropdownMenuItem<MuscleGroup>(
                        value: g,
                        child: Text(g.labelEs),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _customGroup = val);
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              ElevatedButton(
                onPressed: () async {
                  final name = _customNameController.text.trim();
                  if (name.isEmpty) return;
                  final completer = Completer<ExerciseItem?>();
                  context.read<TrainingBloc>().add(
                        TrainingCustomExerciseCreated(
                          name: name,
                          muscleGroup: _customGroup,
                          resultCompleter: completer,
                        ),
                      );
                  final created = await completer.future;
                  if (created != null && context.mounted) {
                    Navigator.of(context).pop(created);
                  }
                },
                child: const Text('Crear y seleccionar'),
              ),
              const Divider(height: AppSpacing.lg),
            ],
            TextField(
              controller: _searchController,
              onChanged: (_) {
                _debounce?.cancel();
                _debounce = Timer(
                  const Duration(milliseconds: 280),
                  _triggerSearch,
                );
              },
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                labelText: 'Buscar ejercicio',
                hintText: 'Press, sentadilla, remo...',
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: ChoiceChip(
                      label: const Text('Todos'),
                      selected: _selectedGroup == null,
                      onSelected: (_) {
                        setState(() => _selectedGroup = null);
                        _triggerSearch();
                      },
                    ),
                  ),
                  for (final group in MuscleGroup.values)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: ChoiceChip(
                        label: Text(group.labelEs),
                        selected: _selectedGroup == group,
                        onSelected: (_) {
                          setState(() => _selectedGroup = group);
                          _triggerSearch();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: BlocBuilder<TrainingBloc, TrainingState>(
                builder: (context, state) {
                  if (state.exercises.isEmpty) {
                    return Center(
                      child: Text(
                        'Sin ejercicios para este filtro.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: palette.textMuted,
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    itemCount: state.exercises.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (context, index) {
                      final ex = state.exercises[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Navigator.of(context).pop(ex);
                        },
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: AppSpacing.minTouchTarget,
                          ),
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: palette.surfaceElevated,
                            borderRadius:
                                BorderRadius.circular(AppRadii.control),
                            border: Border.all(color: palette.border),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      ex.name,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    if (ex.visualCue != null)
                                      Text(
                                        ex.visualCue!,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                          color: palette.textSecondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xs,
                                  vertical: AppSpacing.xxs,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.accentSoft,
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.pill),
                                ),
                                child: Text(
                                  ex.muscleGroup.labelEs,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: palette.accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
