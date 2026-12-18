import 'biometrics_entities.dart';

/// Pure Dart metabolic preview calculator mirroring the Go domain service
/// so onboarding controls provide instant 60-120 fps live feedback.
abstract final class MetabolicPreviewCalculator {
  static const double _minSafeDailyCalories = 1200;

  /// Computes completed years of age at [referenceDate].
  static int computeAge(DateTime birthDate, {DateTime? referenceDate}) {
    final now = (referenceDate ?? DateTime.now()).toUtc();
    final dob = DateTime.utc(birthDate.year, birthDate.month, birthDate.day);
    var years = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      years--;
    }
    return years.clamp(
      BiometricBounds.minAgeYears,
      BiometricBounds.maxAgeYears,
    );
  }

  /// Computes live [MetabolicMetrics] for the given anthropometric draft values.
  static MetabolicMetrics compute({
    required DateTime birthDate,
    required BiologicalSex sex,
    required double heightCm,
    required double weightKg,
    required ActivityLevel activityLevel,
    required GoalType goalType,
    DateTime? referenceDate,
  }) {
    final age = computeAge(birthDate, referenceDate: referenceDate);
    final heightM = heightCm / 100.0;
    final rawBmi = weightKg / (heightM * heightM);
    final bmi = _roundTo2(rawBmi);

    final BmiCategory category;
    if (bmi < 18.5) {
      category = BmiCategory.underweight;
    } else if (bmi < 25.0) {
      category = BmiCategory.normal;
    } else if (bmi < 30.0) {
      category = BmiCategory.overweight;
    } else {
      category = BmiCategory.obese;
    }

    final sexOffset = sex == BiologicalSex.male ? 5.0 : -161.0;
    final bmr = _roundTo2(10 * weightKg + 6.25 * heightCm - 5 * age + sexOffset);
    final tdee = _roundTo2(bmr * activityLevel.factor);

    var adjusted = tdee + goalType.calorieDelta;
    if (adjusted < _minSafeDailyCalories) {
      adjusted = _minSafeDailyCalories;
    }
    final targetCalories = adjusted.round();

    final (double pShare, double cShare, double fShare) = switch (goalType) {
      GoalType.loseFat => (0.35, 0.35, 0.30),
      GoalType.gainMuscle => (0.30, 0.45, 0.25),
      GoalType.maintain => (0.30, 0.40, 0.30),
    };

    final macros = MacroTargets(
      proteinGrams: ((targetCalories * pShare) / 4.0).round(),
      carbsGrams: ((targetCalories * cShare) / 4.0).round(),
      fatGrams: ((targetCalories * fShare) / 9.0).round(),
    );

    return MetabolicMetrics(
      ageYears: age,
      bmi: bmi,
      bmiCategory: category,
      bmr: bmr,
      tdee: tdee,
      targetCalories: targetCalories,
      macros: macros,
    );
  }

  static double _roundTo2(double value) => (value * 100).roundToDouble() / 100;
}
