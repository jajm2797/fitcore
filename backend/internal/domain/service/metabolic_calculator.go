// Package service contains pure domain services free of infrastructure dependencies.
package service

import (
	"math"
	"time"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

const minSafeDailyCalories = 1200.0

// MetabolicCalculator computes BMI, BMR (Mifflin-St Jeor), TDEE, calorie targets, and macronutrients.
type MetabolicCalculator struct{}

// NewMetabolicCalculator returns a new pure MetabolicCalculator instance.
func NewMetabolicCalculator() *MetabolicCalculator {
	return &MetabolicCalculator{}
}

// CalculateBMI returns the Body Mass Index rounded to 2 decimals and its WHO classification.
func (c *MetabolicCalculator) CalculateBMI(weightKg, heightCm float64) (float64, entity.BMICategory, error) {
	if weightKg <= 0 || heightCm <= 0 {
		return 0, "", domain.NewValidationError("weight_kg and height_cm must be positive")
	}
	heightM := heightCm / 100.0
	raw := weightKg / (heightM * heightM)
	rounded := roundTo2(raw)

	var category entity.BMICategory
	switch {
	case rounded < 18.5:
		category = entity.BMICategoryUnderweight
	case rounded < 25.0:
		category = entity.BMICategoryNormal
	case rounded < 30.0:
		category = entity.BMICategoryOverweight
	default:
		category = entity.BMICategoryObese
	}
	return rounded, category, nil
}

// CalculateBMR computes Basal Metabolic Rate using the Mifflin-St Jeor equation.
func (c *MetabolicCalculator) CalculateBMR(weightKg, heightCm float64, ageYears int, sex entity.BiologicalSex) (float64, error) {
	if weightKg <= 0 || heightCm <= 0 || ageYears <= 0 {
		return 0, domain.NewValidationError("weight_kg, height_cm, and age must be positive")
	}
	if !sex.Valid() {
		return 0, domain.NewValidationError("invalid biological_sex")
	}

	sexOffset := -161.0
	if sex == entity.BiologicalSexMale {
		sexOffset = 5.0
	}
	bmr := 10.0*weightKg + 6.25*heightCm - 5.0*float64(ageYears) + sexOffset
	return roundTo2(bmr), nil
}

// CalculateTDEE multiplies BMR by the activity level multiplier.
func (c *MetabolicCalculator) CalculateTDEE(bmr float64, activity entity.ActivityLevel) (float64, error) {
	if bmr <= 0 {
		return 0, domain.NewValidationError("bmr must be positive")
	}
	if !activity.Valid() {
		return 0, domain.NewValidationError("invalid activity_level")
	}
	return roundTo2(bmr * activity.Factor()), nil
}

// CalculateTargets computes daily target calories and macro breakdown in grams for a given goal.
// Target calories apply -450 kcal for lose_fat, 0 for maintain, and +300 kcal for gain_muscle,
// enforcing a minimum clinical safety floor of 1200 kcal/day.
func (c *MetabolicCalculator) CalculateTargets(tdee float64, goal entity.GoalType) (int, entity.MacroTargets, error) {
	if tdee <= 0 {
		return 0, entity.MacroTargets{}, domain.NewValidationError("tdee must be positive")
	}
	if !goal.Valid() {
		return 0, entity.MacroTargets{}, domain.NewValidationError("invalid goal_type")
	}

	adjusted := tdee + goal.CalorieDelta()
	if adjusted < minSafeDailyCalories {
		adjusted = minSafeDailyCalories
	}
	targetCalories := int(math.Round(adjusted))

	var proteinShare, carbsShare, fatShare float64
	switch goal {
	case entity.GoalTypeLoseFat:
		proteinShare, carbsShare, fatShare = 0.35, 0.35, 0.30
	case entity.GoalTypeGainMuscle:
		proteinShare, carbsShare, fatShare = 0.30, 0.45, 0.25
	default:
		proteinShare, carbsShare, fatShare = 0.30, 0.40, 0.30
	}

	cals := float64(targetCalories)
	macros := entity.MacroTargets{
		ProteinGrams: int(math.Round((cals * proteinShare) / 4.0)),
		CarbsGrams:   int(math.Round((cals * carbsShare) / 4.0)),
		FatGrams:     int(math.Round((cals * fatShare) / 9.0)),
	}
	return targetCalories, macros, nil
}

// CalculateAll computes the complete MetabolicMetrics snapshot for a profile and weight at refTime.
func (c *MetabolicCalculator) CalculateAll(profile entity.UserBiometrics, weightKg float64, refTime time.Time) (*entity.MetabolicMetrics, error) {
	age := profile.AgeAt(refTime)
	bmi, category, err := c.CalculateBMI(weightKg, profile.HeightCm)
	if err != nil {
		return nil, err
	}
	bmr, err := c.CalculateBMR(weightKg, profile.HeightCm, age, profile.BiologicalSex)
	if err != nil {
		return nil, err
	}
	tdee, err := c.CalculateTDEE(bmr, profile.ActivityLevel)
	if err != nil {
		return nil, err
	}
	targetCalories, macros, err := c.CalculateTargets(tdee, profile.GoalType)
	if err != nil {
		return nil, err
	}

	return &entity.MetabolicMetrics{
		AgeYears:       age,
		BMI:            bmi,
		BMICategory:    category,
		BMR:            bmr,
		TDEE:           tdee,
		TargetCalories: targetCalories,
		Macros:         macros,
	}, nil
}

func roundTo2(v float64) float64 {
	return math.Round(v*100) / 100
}
