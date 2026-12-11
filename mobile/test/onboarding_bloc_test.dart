import 'package:dartz/dartz.dart';
import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/entities/biometrics_entities.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/bloc/onboarding_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_bloc_and_interceptor_test.dart';

void main() {
  group('OnboardingBloc', () {
    late FakeAnthropometryRepository repository;
    late OnboardingBloc bloc;

    setUp(() {
      repository = FakeAnthropometryRepository();
      bloc = OnboardingBloc(
        upsertBiometricProfile: UpsertBiometricProfileUseCase(repository),
      );
    });

    tearDown(() async {
      await bloc.close();
    });

    test('recalculates live BMI, BMR, TDEE, and target calories on field changes', () async {
      final initialTdee = bloc.state.livePreview.tdee;

      bloc.add(const OnboardingWeightChanged(86.0));
      bloc.add(const OnboardingActivityChanged(ActivityLevel.active));
      bloc.add(const OnboardingGoalChanged(GoalType.gainMuscle));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.weightKg, 86.0);
      expect(bloc.state.activityLevel, ActivityLevel.active);
      expect(bloc.state.goalType, GoalType.gainMuscle);
      expect(bloc.state.livePreview.tdee, greaterThan(initialTdee));
      expect(
        bloc.state.livePreview.targetCalories,
        (bloc.state.livePreview.tdee + 300).round(),
      );
    });

    test('advances and retreats across the 3 onboarding steps cleanly', () async {
      expect(bloc.state.currentStep, 0);

      bloc.add(const OnboardingStepNextRequested());
      bloc.add(const OnboardingStepNextRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.currentStep, 2);
      expect(bloc.state.isLastStep, isTrue);

      bloc.add(const OnboardingStepBackRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.currentStep, 1);
    });

    test('submits biometric profile and emits completed summary on success', () async {
      final summary = sampleBiometricSummary();
      repository.upsertResult = Right(summary);

      bloc.add(const OnboardingSubmitted());
      await expectLater(
        bloc.stream,
        emitsInOrder([
          predicate<OnboardingState>(
            (s) => s.status == OnboardingSubmissionStatus.submitting,
          ),
          predicate<OnboardingState>(
            (s) =>
                s.status == OnboardingSubmissionStatus.success &&
                s.completedSummary == summary,
          ),
        ]),
      );
    });

    test('emits failure status with readable error message when upsert fails', () async {
      repository.upsertResult =
          const Left(ValidationFailure('Estatura fuera de rango válido.'));

      bloc.add(const OnboardingSubmitted());
      await expectLater(
        bloc.stream,
        emitsInOrder([
          predicate<OnboardingState>(
            (s) => s.status == OnboardingSubmissionStatus.submitting,
          ),
          predicate<OnboardingState>(
            (s) =>
                s.status == OnboardingSubmissionStatus.failure &&
                s.errorMessage == 'Estatura fuera de rango válido.',
          ),
        ]),
      );
    });
  });
}
