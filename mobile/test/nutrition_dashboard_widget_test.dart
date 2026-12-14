import 'package:dartz/dartz.dart';
import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/entities/biometrics_entities.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/bloc/onboarding_bloc.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import 'package:fitcore_mobile/features/auth/domain/usecases/auth_usecases.dart';
import 'package:fitcore_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:fitcore_mobile/features/hydration/domain/usecases/log_water_usecase.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/nutrition_entities.dart';
import 'package:fitcore_mobile/features/nutrition/domain/services/meal_photo_picker.dart';
import 'package:fitcore_mobile/features/nutrition/domain/usecases/nutrition_usecases.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/daily_intake_bloc.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/meal_entry_bloc.dart';
import 'package:fitcore_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'auth_bloc_and_interceptor_test.dart';
import 'nutrition_bloc_test.dart';

class _FakeMealPhotoPicker implements MealPhotoPicker {
  _FakeMealPhotoPicker(this.path, {this.throwPermissionError = false});

  final String? path;
  final bool throwPermissionError;

  @override
  Future<String?> pickCompressedPhoto(MealPhotoSource source) async {
    if (throwPermissionError) {
      throw PlatformException(code: 'camera_access_denied');
    }
    return path;
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 5),
    );
  }

  testWidgets(
    'Dashboard wires daily nutrition, quick-add hydration, AI photo review, manual meal, and delete',
    (WidgetTester tester) async {
      final authRepo = FakeAuthRepository()
        ..restoreResult = Right(sampleAuthUser());
      final anthroRepo = FakeAnthropometryRepository()
        ..summaryResult = Right(sampleBiometricSummary());
      final nutritionRepo = FakeNutritionRepository();
      final hydrationRepo = FakeHydrationRepository(nutritionRepo);

      final authBloc = AuthBloc(
        restoreSession: RestoreSessionUseCase(authRepo),
        signInWithGoogle: SignInWithGoogleUseCase(authRepo),
        signOut: SignOutUseCase(authRepo),
        getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
      )..add(const AuthSessionChecked());
      addTearDown(authBloc.close);

      await tester.pumpWidget(
        FitCoreApp(
          authBloc: authBloc,
          onboardingBlocFactory: () => OnboardingBloc(
            upsertBiometricProfile: UpsertBiometricProfileUseCase(anthroRepo),
          ),
          weightLogBlocFactory: () => WeightLogBloc(
            logWeight: LogWeightUseCase(anthroRepo),
          ),
          dailyIntakeBlocFactory: () => DailyIntakeBloc(
            getDailyIntake: GetDailyIntakeUseCase(nutritionRepo),
            logWater: LogWaterUseCase(hydrationRepo),
            deleteMeal: DeleteMealUseCase(nutritionRepo),
          ),
          mealEntryBlocFactory: () => MealEntryBloc(
            estimateMealPhoto: EstimateMealPhotoUseCase(nutritionRepo),
            logMeal: LogMealUseCase(nutritionRepo),
          ),
          mealPhotoPicker: _FakeMealPhotoPicker('/tmp/meal_photo.jpg'),
        ),
      );
      await settle(tester);

      // 1. Live daily totals & hydration card rendered at top of dashboard.
      expect(find.textContaining('550', findRichText: true), findsWidgets);
      expect(find.text('500 / 2450 ml'), findsOneWidget);

      // 2. Quick-add +250 ml hydration chip updates total to 750 / 2450 ml.
      await tester.tap(find.text('+250 ml'));
      await settle(tester);
      expect(find.text('750 / 2450 ml'), findsOneWidget);

      // 3. Registrar comida -> Foto IA tab -> Galería -> pre-fill -> edit & confirm.
      await tester.tap(find.text('Registrar comida'));
      await settle(tester);
      await tester.tap(find.text('Foto IA'));
      await settle(tester);
      await tester.tap(find.text('Galería'));
      await settle(tester);

      expect(find.text('Bowl de salmón'), findsOneWidget);
      expect(find.text('Confirmar y guardar'), findsOneWidget);

      // Edit calories from 620 to 650 before confirming.
      final calField = find.widgetWithText(TextFormField, 'Calorías (kcal)');
      await tester.enterText(calField, '650');
      await settle(tester);

      await tester.ensureVisible(find.text('Confirmar y guardar'));
      await tester.tap(find.text('Confirmar y guardar'));
      await settle(tester);

      expect(nutritionRepo.lastLoggedParams?.source, MealSource.aiPhoto);
      expect(nutritionRepo.lastLoggedParams?.calories, 650);
      await tester.scrollUntilVisible(
        find.text('Bowl de salmón'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Bowl de salmón'), findsOneWidget);

      // 4. Delete the first meal via icon button.
      final deleteButtons = find.byTooltip('Eliminar comida');
      await tester.scrollUntilVisible(
        deleteButtons.first,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester);
      await tester.tap(deleteButtons.first);
      await settle(tester);
      expect(find.text('Bowl de salmón'), findsNothing);

      // 5. Registrar actividad shows Sprint 4 snackbar.
      await tester.scrollUntilVisible(
        find.text('Registrar actividad'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Registrar actividad'));
      await settle(tester);
      expect(find.text('Disponible en Sprint 4'), findsOneWidget);
    },
  );

  testWidgets(
    'Audit resilience: confirmDismiss keeps item on delete failure, PlatformException shows permission error, and weight log refreshes hydration target',
    (WidgetTester tester) async {
      final authRepo = FakeAuthRepository()
        ..restoreResult = Right(sampleAuthUser());
      final anthroRepo = FakeAnthropometryRepository()
        ..summaryResult = Right(sampleBiometricSummary());
      final nutritionRepo = FakeNutritionRepository()
        ..deleteFailure = const ServerFailure('Error al eliminar comida');
      final hydrationRepo = FakeHydrationRepository(nutritionRepo);

      final authBloc = AuthBloc(
        restoreSession: RestoreSessionUseCase(authRepo),
        signInWithGoogle: SignInWithGoogleUseCase(authRepo),
        signOut: SignOutUseCase(authRepo),
        getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
      )..add(const AuthSessionChecked());
      addTearDown(authBloc.close);

      await tester.pumpWidget(
        FitCoreApp(
          authBloc: authBloc,
          onboardingBlocFactory: () => OnboardingBloc(
            upsertBiometricProfile: UpsertBiometricProfileUseCase(anthroRepo),
          ),
          weightLogBlocFactory: () => WeightLogBloc(
            logWeight: LogWeightUseCase(anthroRepo),
          ),
          dailyIntakeBlocFactory: () => DailyIntakeBloc(
            getDailyIntake: GetDailyIntakeUseCase(nutritionRepo),
            logWater: LogWaterUseCase(hydrationRepo),
            deleteMeal: DeleteMealUseCase(nutritionRepo),
          ),
          mealEntryBlocFactory: () => MealEntryBloc(
            estimateMealPhoto: EstimateMealPhotoUseCase(nutritionRepo),
            logMeal: LogMealUseCase(nutritionRepo),
          ),
          mealPhotoPicker: _FakeMealPhotoPicker(
            null,
            throwPermissionError: true,
          ),
        ),
      );
      await settle(tester);

      // 1. PlatformException during photo picking shows Spanish permission error inside sheet.
      await tester.tap(find.text('Registrar comida'));
      await settle(tester);
      await tester.tap(find.text('Foto IA'));
      await settle(tester);
      await tester.tap(find.text('Galería'));
      await settle(tester);
      expect(
        find.textContaining('No pudimos acceder a la cámara o galería'),
        findsOneWidget,
      );
      Navigator.of(tester.element(find.text('Registrar comida').last)).pop();
      await settle(tester);

      // 2. Weight logging refreshes hydration target immediately (2450 -> 2800 ml).
      anthroRepo.onLogWeight = (params) async => Right(
            WeightLogEntry(
              id: 'weight-new',
              userId: 'user-1',
              weightKg: params.weightKg,
              recordedAt: DateTime.utc(2026, 12, 14),
            ),
          );
      final updatedSummary = nutritionRepo.summary;
      nutritionRepo.summary = DailyIntakeSummary(
        date: updatedSummary.date,
        totalCalories: updatedSummary.totalCalories,
        totalProteinG: updatedSummary.totalProteinG,
        totalCarbsG: updatedSummary.totalCarbsG,
        totalFatsG: updatedSummary.totalFatsG,
        meals: updatedSummary.meals,
        hydrationTotalMl: updatedSummary.hydrationTotalMl,
        hydrationTargetMl: 2800,
        hydrationLogs: updatedSummary.hydrationLogs,
      );
      await tester.tap(find.text('Registrar peso'));
      await settle(tester);
      await tester.enterText(
        find.byKey(const ValueKey<String>('weight_input')),
        '80',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('save_weight_button')),
      );
      await settle(tester);
      expect(find.text('500 / 2800 ml'), findsOneWidget);

      // 3. Swipe-to-dismiss failure rolls back cleanly without throwing Dismissible error.
      await tester.scrollUntilVisible(
        find.text('Pollo con arroz'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester);
      await tester.drag(find.text('Pollo con arroz'), const Offset(-500, 0));
      await settle(tester);
      expect(find.text('Pollo con arroz'), findsOneWidget);
      expect(find.text('Error al eliminar comida'), findsOneWidget);
    },
  );
}
