// Package http wires the HTTP router and versioned API endpoints.
package http

import (
	"net/http"

	"github.com/go-chi/chi/v5"
	chimw "github.com/go-chi/chi/v5/middleware"

	"github.com/jajm2797/fitcore/backend/internal/domain/requestctx"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

// Handlers groups the HTTP handlers and middleware dependencies mounted by the router.
type Handlers struct {
	Health         *handler.HealthHandler
	HealthMetrics  *handler.HealthMetricsHandler
	Auth           *handler.AuthHandler
	Users      *handler.UserHandler
	Biometrics *handler.BiometricsHandler
	Nutrition      *handler.NutritionHandler
	Foods          *handler.FoodsHandler
	WaterReminders *handler.WaterRemindersHandler
	MealSchedules  *handler.MealSchedulesHandler
	Recipes        *handler.RecipesHandler
	Activities     *handler.ActivitiesHandler
	Analytics      *handler.AnalyticsHandler
	ProgressPhotos *handler.ProgressPhotosHandler
	Training       *handler.TrainingHandler
	Tokens         middleware.AccessTokenParser
}

// NewRouter registers global middlewares and versioned /api/v1 routes.
func NewRouter(h Handlers) http.Handler {
	r := chi.NewRouter()
	r.Use(chimw.RequestID, injectRequestID, chimw.RealIP, chimw.Recoverer)

	r.Route("/api/v1", func(r chi.Router) {
		r.Get("/health", h.Health.Get)

		r.Post("/auth/google", h.Auth.Google)
		r.Post("/auth/refresh", h.Auth.Refresh)

		r.Group(func(r chi.Router) {
			r.Use(middleware.Auth(h.Tokens))
			r.Get("/users/me", h.Users.Me)

			if h.Biometrics != nil {
				r.Route("/biometrics", func(r chi.Router) {
					r.Put("/profile", h.Biometrics.UpsertProfile)
					r.Get("/summary", h.Biometrics.GetSummary)
					r.Post("/weights", h.Biometrics.LogWeight)
					r.Get("/weights", h.Biometrics.ListWeights)
				})
			}

			if h.Nutrition != nil {
				r.Route("/nutrition", func(r chi.Router) {
					r.Post("/meals", h.Nutrition.LogMeal)
					r.Post("/meals/copy", h.Nutrition.CopyMeals)
					r.Get("/daily", h.Nutrition.GetDaily)
					r.Delete("/meals/{id}", h.Nutrition.DeleteMeal)
					r.Post("/estimate-photo", h.Nutrition.EstimatePhoto)
					if h.Foods != nil {
						r.Get("/favorites", h.Foods.ListFavorites)
						r.Post("/favorites", h.Foods.CreateFavorite)
						r.Delete("/favorites/{id}", h.Foods.DeleteFavorite)
					}
					if h.MealSchedules != nil {
						r.Get("/meal-schedules", h.MealSchedules.List)
						r.Put("/meal-schedules", h.MealSchedules.Upsert)
					}
					if h.Recipes != nil {
						r.Get("/recipes", h.Recipes.List)
						r.Post("/recipes", h.Recipes.Create)
						r.Get("/recipes/{id}", h.Recipes.Get)
						r.Put("/recipes/{id}", h.Recipes.Update)
						r.Delete("/recipes/{id}", h.Recipes.Delete)
						r.Post("/recipes/{id}/log", h.Recipes.Log)
					}
				})
				r.Post("/hydration/logs", h.Nutrition.LogHydration)
			}

			if h.Foods != nil {
				r.Get("/foods", h.Foods.SearchFoods)
				r.Post("/foods", h.Foods.CreateFood)
				r.Get("/foods/frequent", h.Foods.ListFrequent)
				r.Get("/foods/barcode/{code}", h.Foods.LookupByBarcode)
				r.Post("/foods/nutrition-label/ocr", h.Foods.ExtractNutritionLabel)
				r.Post("/foods/parse-text", h.Foods.ParseText)
			}

			if h.WaterReminders != nil {
				r.Get("/hydration/reminders", h.WaterReminders.Get)
				r.Put("/hydration/reminders", h.WaterReminders.Upsert)
			}

			if h.Activities != nil {
				r.Route("/activities", func(r chi.Router) {
					r.Post("/", h.Activities.LogActivity)
					r.Get("/daily", h.Activities.GetDaily)
					r.Delete("/{id}", h.Activities.DeleteActivity)
				})
			}

			if h.Analytics != nil {
				r.Get("/analytics/progress", h.Analytics.GetProgress)
				r.Get("/analytics/weekly-adherence", h.Analytics.GetWeeklyAdherence)
				r.Get("/analytics/calendar", h.Analytics.GetCalendar)
				r.Get("/analytics/milestones", h.Analytics.GetMilestones)
			}

			if h.ProgressPhotos != nil {
				r.Route("/progress/photos", func(r chi.Router) {
					r.Get("/", h.ProgressPhotos.List)
					r.Post("/", h.ProgressPhotos.Create)
					r.Delete("/{id}", h.ProgressPhotos.Delete)
				})
			}

			if h.HealthMetrics != nil {
				r.Route("/health/daily", func(r chi.Router) {
					r.Put("/", h.HealthMetrics.UpsertDaily)
					r.Get("/", h.HealthMetrics.GetDaily)
				})
			}

			if h.Training != nil {
				r.Route("/exercises", func(r chi.Router) {
					r.Get("/", h.Training.SearchExercises)
					r.Post("/", h.Training.CreateExercise)
					r.Get("/{id}/history", h.Training.GetExerciseHistory)
				})
				r.Route("/routines", func(r chi.Router) {
					r.Get("/", h.Training.ListRoutines)
					r.Put("/{weekday}", h.Training.UpsertRoutineDay)
				})
				r.Route("/workouts/sessions", func(r chi.Router) {
					r.Post("/", h.Training.StartWorkoutSession)
					r.Post("/{id}/sets", h.Training.LogWorkoutSet)
					r.Post("/{id}/finish", h.Training.FinishWorkoutSession)
				})
				r.Route("/cardio/spinning", func(r chi.Router) {
					r.Post("/", h.Training.LogSpinning)
					r.Get("/daily", h.Training.GetDailySpinning)
				})
			}
		})
	})
	return r
}

func injectRequestID(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		ctx := requestctx.WithRequestID(r.Context(), chimw.GetReqID(r.Context()))
		next.ServeHTTP(w, r.WithContext(ctx))
	})
}
