import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/timezone_provider.dart';
import '../entities/nutrition_entities.dart';
import '../repositories/nutrition_repository.dart';

/// Fetches the daily nutrition and hydration summary in the user's local timezone.
class GetDailyIntakeUseCase {
  GetDailyIntakeUseCase(
    this._repository, [
    TimezoneProvider? timezoneProvider,
  ]) : _timezoneProvider = timezoneProvider ?? MethodChannelTimezoneProvider();

  final NutritionRepository _repository;
  final TimezoneProvider _timezoneProvider;

  Future<Either<Failure, DailyIntakeSummary>> call({
    String? date,
    String? tz,
  }) async {
    final resolvedTz = tz ?? await _timezoneProvider.getLocalTimezone();
    return _repository.getDailyIntake(date: date, tz: resolvedTz);
  }
}

/// Validates and records a manual or AI-confirmed meal log.
class LogMealUseCase {
  const LogMealUseCase(this._repository);

  final NutritionRepository _repository;

  Future<Either<Failure, MealLog>> call(LogMealParams params) {
    final trimmedName = params.name.trim();
    if (trimmedName.isEmpty || trimmedName.length > 160) {
      return Future.value(
        const Left(
          ValidationFailure(
            'El nombre de la comida debe tener entre 1 y 160 caracteres.',
          ),
        ),
      );
    }
    if (params.calories < 0 || params.calories > 10000) {
      return Future.value(
        const Left(
          ValidationFailure('Las calorías deben estar entre 0 y 10000 kcal.'),
        ),
      );
    }
    if (params.proteinG < 0 || params.proteinG > 500) {
      return Future.value(
        const Left(
          ValidationFailure('La proteína debe estar entre 0 y 500 g.'),
        ),
      );
    }
    if (params.carbsG < 0 || params.carbsG > 1000) {
      return Future.value(
        const Left(
          ValidationFailure(
            'Los carbohidratos deben estar entre 0 y 1000 g.',
          ),
        ),
      );
    }
    if (params.fatsG < 0 || params.fatsG > 500) {
      return Future.value(
        const Left(
          ValidationFailure('Las grasas deben estar entre 0 y 500 g.'),
        ),
      );
    }
    final trimmedNotes = params.notes?.trim();
    if (trimmedNotes != null && trimmedNotes.length > 500) {
      return Future.value(
        const Left(
          ValidationFailure('Las notas no pueden superar 500 caracteres.'),
        ),
      );
    }

    return _repository.logMeal(
      LogMealParams(
        mealType: params.mealType,
        name: trimmedName,
        source: params.source,
        calories: params.calories,
        proteinG: params.proteinG,
        carbsG: params.carbsG,
        fatsG: params.fatsG,
        notes: (trimmedNotes == null || trimmedNotes.isEmpty)
            ? null
            : trimmedNotes,
      ),
    );
  }
}

/// Deletes a meal log owned by the current user.
class DeleteMealUseCase {
  const DeleteMealUseCase(this._repository);

  final NutritionRepository _repository;

  Future<Either<Failure, void>> call(String mealId) {
    return _repository.deleteMeal(mealId);
  }
}

/// Estimates meal macros and calories from a photo via backend Gemini Vision.
class EstimateMealPhotoUseCase {
  const EstimateMealPhotoUseCase(this._repository);

  final NutritionRepository _repository;

  Future<Either<Failure, MealEstimate>> call({
    required String filePath,
    String? hint,
  }) {
    final trimmedHint = hint?.trim();
    if (trimmedHint != null && trimmedHint.length > 200) {
      return Future.value(
        const Left(
          ValidationFailure(
            'La descripción adicional no puede superar 200 caracteres.',
          ),
        ),
      );
    }
    return _repository.estimateMealPhoto(
      filePath: filePath,
      hint: (trimmedHint == null || trimmedHint.isEmpty) ? null : trimmedHint,
    );
  }
}
