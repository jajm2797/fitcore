import 'package:equatable/equatable.dart';

/// Biological sex categories used by the Mifflin-St Jeor equation.
enum BiologicalSex {
  male('male', 'Masculino'),
  female('female', 'Femenino');

  const BiologicalSex(this.apiValue, this.labelEs);

  final String apiValue;
  final String labelEs;

  static BiologicalSex fromApi(String value) {
    return BiologicalSex.values.firstWhere(
      (e) => e.apiValue == value,
      orElse: () => BiologicalSex.male,
    );
  }
}

/// Physical activity multiplier tiers.
enum ActivityLevel {
  sedentary(
    'sedentary',
    1.2,
    'Sedentario',
    'Trabajo de escritorio, poco ejercicio estructurado',
  ),
  light(
    'light',
    1.375,
    'Ligero',
    'Entrenamiento ligero o caminatas 1 a 3 días por semana',
  ),
  moderate(
    'moderate',
    1.55,
    'Moderado',
    'Fuerza o cardio moderado 3 a 5 días por semana',
  ),
  active(
    'active',
    1.725,
    'Activo',
    'Entrenamiento intenso 6 a 7 días por semana',
  ),
  veryActive(
    'very_active',
    1.9,
    'Muy activo',
    'Doble sesión diaria o trabajo físico demandante',
  );

  const ActivityLevel(
    this.apiValue,
    this.factor,
    this.labelEs,
    this.descriptionEs,
  );

  final String apiValue;
  final double factor;
  final String labelEs;
  final String descriptionEs;

  static ActivityLevel fromApi(String value) {
    return ActivityLevel.values.firstWhere(
      (e) => e.apiValue == value,
      orElse: () => ActivityLevel.moderate,
    );
  }
}

/// Body-composition target objective.
enum GoalType {
  loseFat(
    'lose_fat',
    -450,
    'Perder grasa',
    'Déficit controlado (-450 kcal) preservando masa muscular',
  ),
  maintain(
    'maintain',
    0,
    'Mantener peso',
    'Balance energético estable para rendimiento y salud',
  ),
  gainMuscle(
    'gain_muscle',
    300,
    'Ganar músculo',
    'Superávit limpio (+300 kcal) enfocado en hipertrofia',
  );

  const GoalType(
    this.apiValue,
    this.calorieDelta,
    this.labelEs,
    this.descriptionEs,
  );

  final String apiValue;
  final int calorieDelta;
  final String labelEs;
  final String descriptionEs;

  static GoalType fromApi(String value) {
    return GoalType.values.firstWhere(
      (e) => e.apiValue == value,
      orElse: () => GoalType.maintain,
    );
  }
}

/// WHO Body Mass Index classification.
enum BmiCategory {
  underweight('underweight', 'Bajo peso'),
  normal('normal', 'Peso normal'),
  overweight('overweight', 'Sobrepeso'),
  obese('obese', 'Obesidad');

  const BmiCategory(this.apiValue, this.labelEs);

  final String apiValue;
  final String labelEs;

  static BmiCategory fromApi(String value) {
    return BmiCategory.values.firstWhere(
      (e) => e.apiValue == value,
      orElse: () => BmiCategory.normal,
    );
  }
}

/// Domain-enforced anthropometric range bounds (aligned with CU-03 and backend invariants).
abstract final class BiometricBounds {
  static const double minHeightCm = 100.0;
  static const double maxHeightCm = 250.0;
  static const double minWeightKg = 30.0;
  static const double maxWeightKg = 300.0;
  static const double minBodyFatPct = 1.0;
  static const double maxBodyFatPct = 75.0;
  static const int maxWeightNotesLength = 500;
  static const int minAgeYears = 13;
  static const int maxAgeYears = 100;

  /// Returns `true` when [dob] results in an age within [minAgeYears]..[maxAgeYears]
  /// relative to [referenceDate] (defaulting to `DateTime.now()`).
  static bool isValidBirthDate(DateTime dob, {DateTime? referenceDate}) {
    final now = (referenceDate ?? DateTime.now()).toUtc();
    final dobUtc = DateTime.utc(dob.year, dob.month, dob.day);
    var years = now.year - dobUtc.year;
    if (now.month < dobUtc.month ||
        (now.month == dobUtc.month && now.day < dobUtc.day)) {
      years--;
    }
    return years >= minAgeYears && years <= maxAgeYears;
  }
}

/// Pure domain entity representing a user's anthropometric profile.
class BiometricProfile extends Equatable {
  const BiometricProfile({
    required this.id,
    required this.userId,
    required this.birthDate,
    required this.biologicalSex,
    required this.heightCm,
    required this.activityLevel,
    required this.goalType,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final DateTime birthDate;
  final BiologicalSex biologicalSex;
  final double heightCm;
  final ActivityLevel activityLevel;
  final GoalType goalType;
  final DateTime updatedAt;

  @override
  List<Object?> get props => [
        id,
        userId,
        birthDate,
        biologicalSex,
        heightCm,
        activityLevel,
        goalType,
        updatedAt,
      ];
}

/// Pure domain entity representing a recorded weight and body-composition entry.
class WeightLogEntry extends Equatable {
  const WeightLogEntry({
    required this.id,
    required this.userId,
    required this.weightKg,
    required this.recordedAt,
    this.bodyFatPct,
    this.waistCm,
    this.notes,
  });

  final String id;
  final String userId;
  final double weightKg;
  final double? bodyFatPct;
  final double? waistCm;
  final String? notes;
  final DateTime recordedAt;

  @override
  List<Object?> get props => [
        id,
        userId,
        weightKg,
        bodyFatPct,
        waistCm,
        notes,
        recordedAt,
      ];
}

/// Daily macronutrient targets in grams.
class MacroTargets extends Equatable {
  const MacroTargets({
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
  });

  final int proteinGrams;
  final int carbsGrams;
  final int fatGrams;

  @override
  List<Object?> get props => [proteinGrams, carbsGrams, fatGrams];
}

/// Derived metabolic indicators returned by the FitCore engine.
class MetabolicMetrics extends Equatable {
  const MetabolicMetrics({
    required this.ageYears,
    required this.bmi,
    required this.bmiCategory,
    required this.bmr,
    required this.tdee,
    required this.targetCalories,
    required this.macros,
  });

  final int ageYears;
  final double bmi;
  final BmiCategory bmiCategory;
  final double bmr;
  final double tdee;
  final int targetCalories;
  final MacroTargets macros;

  @override
  List<Object?> get props => [
        ageYears,
        bmi,
        bmiCategory,
        bmr,
        tdee,
        targetCalories,
        macros,
      ];
}

/// Complete anthropometric summary combining profile, latest weight, and metabolic targets.
class BiometricSummary extends Equatable {
  const BiometricSummary({
    required this.profile,
    required this.latestWeight,
    required this.metrics,
  });

  final BiometricProfile profile;
  final WeightLogEntry latestWeight;
  final MetabolicMetrics metrics;

  @override
  List<Object?> get props => [profile, latestWeight, metrics];
}
