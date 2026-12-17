import '../../domain/entities/biometrics_entities.dart';
import '../../domain/repositories/anthropometry_repository.dart';

/// Data model for deserializing biometric profiles from `/biometrics/*`.
class BiometricProfileModel extends BiometricProfile {
  const BiometricProfileModel({
    required super.id,
    required super.userId,
    required super.birthDate,
    required super.biologicalSex,
    required super.heightCm,
    required super.activityLevel,
    required super.goalType,
    required super.updatedAt,
  });

  factory BiometricProfileModel.fromJson(Map<String, dynamic> json) {
    return BiometricProfileModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      birthDate: DateTime.parse(json['birth_date'] as String),
      biologicalSex: BiologicalSex.fromApi(json['biological_sex'] as String),
      heightCm: (json['height_cm'] as num).toDouble(),
      activityLevel: ActivityLevel.fromApi(json['activity_level'] as String),
      goalType: GoalType.fromApi(json['goal_type'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

/// Data model for deserializing weight log items.
class WeightLogEntryModel extends WeightLogEntry {
  const WeightLogEntryModel({
    required super.id,
    required super.userId,
    required super.weightKg,
    required super.recordedAt,
    super.bodyFatPct,
    super.waistCm,
    super.notes,
  });

  factory WeightLogEntryModel.fromJson(Map<String, dynamic> json) {
    return WeightLogEntryModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      weightKg: (json['weight_kg'] as num).toDouble(),
      bodyFatPct: (json['body_fat_pct'] as num?)?.toDouble(),
      waistCm: (json['waist_cm'] as num?)?.toDouble(),
      notes: json['notes'] as String?,
      recordedAt: DateTime.parse(json['recorded_at'] as String),
    );
  }
}

/// Data model for deserializing daily macronutrient targets.
class MacroTargetsModel extends MacroTargets {
  const MacroTargetsModel({
    required super.proteinGrams,
    required super.carbsGrams,
    required super.fatGrams,
  });

  factory MacroTargetsModel.fromJson(Map<String, dynamic> json) {
    return MacroTargetsModel(
      proteinGrams: (json['protein_g'] as num).toInt(),
      carbsGrams: (json['carbs_g'] as num).toInt(),
      fatGrams: (json['fat_g'] as num).toInt(),
    );
  }
}

/// Data model for deserializing derived metabolic metrics.
class MetabolicMetricsModel extends MetabolicMetrics {
  const MetabolicMetricsModel({
    required super.ageYears,
    required super.bmi,
    required super.bmiCategory,
    required super.bmr,
    required super.tdee,
    required super.targetCalories,
    required super.macros,
  });

  factory MetabolicMetricsModel.fromJson(Map<String, dynamic> json) {
    return MetabolicMetricsModel(
      ageYears: (json['age_years'] as num).toInt(),
      bmi: (json['bmi'] as num).toDouble(),
      bmiCategory: BmiCategory.fromApi(json['bmi_category'] as String),
      bmr: (json['bmr'] as num).toDouble(),
      tdee: (json['tdee'] as num).toDouble(),
      targetCalories: (json['target_calories'] as num).toInt(),
      macros: MacroTargetsModel.fromJson(
        json['macros'] as Map<String, dynamic>,
      ),
    );
  }
}

/// Data model for deserializing `/biometrics/summary` and `/biometrics/profile` responses.
class BiometricSummaryModel extends BiometricSummary {
  const BiometricSummaryModel({
    required super.profile,
    required super.latestWeight,
    required super.metrics,
  });

  factory BiometricSummaryModel.fromJson(Map<String, dynamic> json) {
    return BiometricSummaryModel(
      profile: BiometricProfileModel.fromJson(
        json['profile'] as Map<String, dynamic>,
      ),
      latestWeight: WeightLogEntryModel.fromJson(
        json['latest_weight'] as Map<String, dynamic>,
      ),
      metrics: MetabolicMetricsModel.fromJson(
        json['metrics'] as Map<String, dynamic>,
      ),
    );
  }
}

/// Helper serializing [UpsertBiometricProfileParams] into the backend request JSON contract.
Map<String, dynamic> upsertProfileParamsToJson(
  UpsertBiometricProfileParams params,
) {
  final yyyy = params.birthDate.year.toString().padLeft(4, '0');
  final mm = params.birthDate.month.toString().padLeft(2, '0');
  final dd = params.birthDate.day.toString().padLeft(2, '0');

  return <String, dynamic>{
    'birth_date': '$yyyy-$mm-$dd',
    'biological_sex': params.biologicalSex.apiValue,
    'height_cm': params.heightCm,
    'activity_level': params.activityLevel.apiValue,
    'goal_type': params.goalType.apiValue,
    if (params.initialWeightKg != null)
      'initial_weight_kg': params.initialWeightKg,
    if (params.bodyFatPct != null) 'body_fat_pct': params.bodyFatPct,
    if (params.waistCm != null) 'waist_cm': params.waistCm,
  };
}
