import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/nutrition_entities.dart';
import '../../domain/repositories/nutrition_repository.dart';
import '../../domain/usecases/nutrition_usecases.dart';

// --- Events ---

sealed class MealEntryEvent extends Equatable {
  const MealEntryEvent();

  @override
  List<Object?> get props => [];
}

final class MealPhotoEstimateRequested extends MealEntryEvent {
  const MealPhotoEstimateRequested({
    required this.filePath,
    this.hint,
  });

  final String filePath;
  final String? hint;

  @override
  List<Object?> get props => [filePath, hint];
}

final class MealLogSubmitted extends MealEntryEvent {
  const MealLogSubmitted(this.params);

  final LogMealParams params;

  @override
  List<Object?> get props => [params];
}

// --- States ---

sealed class MealEntryState extends Equatable {
  const MealEntryState();

  @override
  List<Object?> get props => [];
}

final class MealEntryIdle extends MealEntryState {
  const MealEntryIdle();
}

final class MealEntryEstimating extends MealEntryState {
  const MealEntryEstimating();
}

final class MealEntryEstimated extends MealEntryState {
  const MealEntryEstimated(this.estimate);

  final MealEstimate estimate;

  @override
  List<Object?> get props => [estimate];
}

final class MealEntrySubmitting extends MealEntryState {
  const MealEntrySubmitting();
}

final class MealEntrySuccess extends MealEntryState {
  const MealEntrySuccess(this.meal);

  final MealLog meal;

  @override
  List<Object?> get props => [meal];
}

final class MealEntryError extends MealEntryState {
  const MealEntryError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// Manages AI photo estimation and manual/confirmed meal submission.
class MealEntryBloc extends Bloc<MealEntryEvent, MealEntryState> {
  MealEntryBloc({
    required EstimateMealPhotoUseCase estimateMealPhoto,
    required LogMealUseCase logMeal,
  })  : _estimateMealPhoto = estimateMealPhoto,
        _logMeal = logMeal,
        super(const MealEntryIdle()) {
    on<MealPhotoEstimateRequested>(_onEstimateRequested);
    on<MealLogSubmitted>(_onSubmitted);
  }

  final EstimateMealPhotoUseCase _estimateMealPhoto;
  final LogMealUseCase _logMeal;

  Future<void> _onEstimateRequested(
    MealPhotoEstimateRequested event,
    Emitter<MealEntryState> emit,
  ) async {
    emit(const MealEntryEstimating());
    final result = await _estimateMealPhoto(
      filePath: event.filePath,
      hint: event.hint,
    );
    result.fold(
      (failure) => emit(MealEntryError(failure.message)),
      (estimate) => emit(MealEntryEstimated(estimate)),
    );
  }

  Future<void> _onSubmitted(
    MealLogSubmitted event,
    Emitter<MealEntryState> emit,
  ) async {
    emit(const MealEntrySubmitting());
    final result = await _logMeal(event.params);
    result.fold(
      (failure) => emit(MealEntryError(failure.message)),
      (meal) => emit(MealEntrySuccess(meal)),
    );
  }
}
