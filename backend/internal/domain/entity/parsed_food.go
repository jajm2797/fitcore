package entity

// MaxParseMealTextRunes caps natural-language meal text input length.
const MaxParseMealTextRunes = 500

// ParsedFoodItem represents a single structured food item parsed from natural-language text.
type ParsedFoodItem struct {
	Name       string
	Grams      float64
	Kcal       float64
	ProteinG   float64
	CarbsG     float64
	FatG       float64
	Confidence string // "low" | "medium" | "high"
}
