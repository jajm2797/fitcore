package nutrition

import (
	"context"
	"strings"
	"unicode/utf8"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
)

// ParseMealTextUseCase parses a natural-language meal description into structured food items.
type ParseMealTextUseCase struct {
	parser service.FoodTextParser
}

// NewParseMealTextUseCase constructs a ParseMealTextUseCase.
func NewParseMealTextUseCase(parser service.FoodTextParser) *ParseMealTextUseCase {
	return &ParseMealTextUseCase{parser: parser}
}

// Execute validates the input text and delegates parsing to the configured AI FoodTextParser.
func (uc *ParseMealTextUseCase) Execute(ctx context.Context, text string) ([]entity.ParsedFoodItem, error) {
	if uc.parser == nil {
		return nil, domain.ErrAIServiceUnavailable
	}
	trimmed := strings.TrimSpace(text)
	if trimmed == "" {
		return nil, domain.NewValidationError("text is required")
	}
	if utf8.RuneCountInString(trimmed) > entity.MaxParseMealTextRunes {
		return nil, domain.NewValidationError("text must be 500 characters or fewer")
	}
	return uc.parser.ParseMealText(ctx, trimmed)
}
