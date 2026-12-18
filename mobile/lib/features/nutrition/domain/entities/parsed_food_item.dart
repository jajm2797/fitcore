import 'package:equatable/equatable.dart';

/// Structured food item parsed from natural-language or voice input.
class ParsedFoodItem extends Equatable {
  const ParsedFoodItem({
    required this.name,
    required this.grams,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.confidence,
  });

  final String name;
  final double grams;
  final double kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final String confidence;

  /// Returns a copy scaled proportionally to [newGrams] if current [grams] > 0.
  ParsedFoodItem scaledToGrams(double newGrams) {
    if (grams <= 0 || newGrams < 0) {
      return copyWith(grams: newGrams);
    }
    final factor = newGrams / grams;
    return ParsedFoodItem(
      name: name,
      grams: newGrams,
      kcal: _round2(kcal * factor),
      proteinG: _round2(proteinG * factor),
      carbsG: _round2(carbsG * factor),
      fatG: _round2(fatG * factor),
      confidence: confidence,
    );
  }

  ParsedFoodItem copyWith({
    String? name,
    double? grams,
    double? kcal,
    double? proteinG,
    double? carbsG,
    double? fatG,
    String? confidence,
  }) {
    return ParsedFoodItem(
      name: name ?? this.name,
      grams: grams ?? this.grams,
      kcal: kcal ?? this.kcal,
      proteinG: proteinG ?? this.proteinG,
      carbsG: carbsG ?? this.carbsG,
      fatG: fatG ?? this.fatG,
      confidence: confidence ?? this.confidence,
    );
  }

  static double _round2(double v) => (v * 100).roundToDouble() / 100;

  @override
  List<Object?> get props => [
        name,
        grams,
        kcal,
        proteinG,
        carbsG,
        fatG,
        confidence,
      ];
}
