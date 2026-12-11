import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/biometrics_entities.dart';
import '../../domain/entities/metabolic_preview_calculator.dart';
import '../../domain/repositories/anthropometry_repository.dart';
import '../../domain/usecases/anthropometry_usecases.dart';

/// Submission lifecycle status for [OnboardingBloc].
enum OnboardingSubmissionStatus {
  idle,
  submitting,
  success,
  failure,
}

/// Events processed by [OnboardingBloc].
sealed class OnboardingEvent extends Equatable {
  const OnboardingEvent();

  @override
  List<Object?> get props => const [];
}

final class OnboardingSexChanged extends OnboardingEvent {
  const OnboardingSexChanged(this.sex);
  final BiologicalSex sex;
  @override
  List<Object?> get props => [sex];
}

final class OnboardingBirthDateChanged extends OnboardingEvent {
  const OnboardingBirthDateChanged(this.birthDate);
  final DateTime birthDate;
  @override
  List<Object?> get props => [birthDate];
}

final class OnboardingHeightChanged extends OnboardingEvent {
  const OnboardingHeightChanged(this.heightCm);
  final double heightCm;
  @override
  List<Object?> get props => [heightCm];
}

final class OnboardingWeightChanged extends OnboardingEvent {
  const OnboardingWeightChanged(this.weightKg);
  final double weightKg;
  @override
  List<Object?> get props => [weightKg];
}

final class OnboardingActivityChanged extends OnboardingEvent {
  const OnboardingActivityChanged(this.activityLevel);
  final ActivityLevel activityLevel;
  @override
  List<Object?> get props => [activityLevel];
}

final class OnboardingGoalChanged extends OnboardingEvent {
  const OnboardingGoalChanged(this.goalType);
  final GoalType goalType;
  @override
  List<Object?> get props => [goalType];
}

final class OnboardingStepNextRequested extends OnboardingEvent {
  const OnboardingStepNextRequested();
}

final class OnboardingStepBackRequested extends OnboardingEvent {
  const OnboardingStepBackRequested();
}

final class OnboardingSubmitted extends OnboardingEvent {
  const OnboardingSubmitted();
}

/// Immutable state of the 3-step Biometric Onboarding wizard, including live metabolic preview.
class OnboardingState extends Equatable {
  const OnboardingState({
    required this.currentStep,
    required this.biologicalSex,
    required this.birthDate,
    required this.heightCm,
    required this.weightKg,
    required this.activityLevel,
    required this.goalType,
    required this.livePreview,
    this.status = OnboardingSubmissionStatus.idle,
    this.completedSummary,
    this.errorMessage,
  });

  factory OnboardingState.initial({DateTime? referenceDate}) {
    final defaultDob = DateTime(1996, 6, 15);
    const defaultSex = BiologicalSex.male;
    const defaultHeight = 175.0;
    const defaultWeight = 76.0;
    const defaultActivity = ActivityLevel.moderate;
    const defaultGoal = GoalType.loseFat;

    return OnboardingState(
      currentStep: 0,
      biologicalSex: defaultSex,
      birthDate: defaultDob,
      heightCm: defaultHeight,
      weightKg: defaultWeight,
      activityLevel: defaultActivity,
      goalType: defaultGoal,
      livePreview: MetabolicPreviewCalculator.compute(
        birthDate: defaultDob,
        sex: defaultSex,
        heightCm: defaultHeight,
        weightKg: defaultWeight,
        activityLevel: defaultActivity,
        goalType: defaultGoal,
        referenceDate: referenceDate,
      ),
    );
  }

  static const int totalSteps = 3;

  final int currentStep;
  final BiologicalSex biologicalSex;
  final DateTime birthDate;
  final double heightCm;
  final double weightKg;
  final ActivityLevel activityLevel;
  final GoalType goalType;
  final MetabolicMetrics livePreview;
  final OnboardingSubmissionStatus status;
  final BiometricSummary? completedSummary;
  final String? errorMessage;

  bool get isFirstStep => currentStep == 0;
  bool get isLastStep => currentStep == totalSteps - 1;
  bool get isSubmitting => status == OnboardingSubmissionStatus.submitting;

  OnboardingState copyWith({
    int? currentStep,
    BiologicalSex? biologicalSex,
    DateTime? birthDate,
    double? heightCm,
    double? weightKg,
    ActivityLevel? activityLevel,
    GoalType? goalType,
    OnboardingSubmissionStatus? status,
    BiometricSummary? completedSummary,
    String? errorMessage,
    bool clearError = false,
  }) {
    final nextSex = biologicalSex ?? this.biologicalSex;
    final nextDob = birthDate ?? this.birthDate;
    final nextHeight = (heightCm ?? this.heightCm).clamp(
      BiometricBounds.minHeightCm,
      BiometricBounds.maxHeightCm,
    );
    final nextWeight = (weightKg ?? this.weightKg).clamp(
      BiometricBounds.minWeightKg,
      BiometricBounds.maxWeightKg,
    );
    final nextActivity = activityLevel ?? this.activityLevel;
    final nextGoal = goalType ?? this.goalType;

    return OnboardingState(
      currentStep: currentStep ?? this.currentStep,
      biologicalSex: nextSex,
      birthDate: nextDob,
      heightCm: nextHeight,
      weightKg: nextWeight,
      activityLevel: nextActivity,
      goalType: nextGoal,
      livePreview: MetabolicPreviewCalculator.compute(
        birthDate: nextDob,
        sex: nextSex,
        heightCm: nextHeight,
        weightKg: nextWeight,
        activityLevel: nextActivity,
        goalType: nextGoal,
      ),
      status: status ?? this.status,
      completedSummary: completedSummary ?? this.completedSummary,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        currentStep,
        biologicalSex,
        birthDate,
        heightCm,
        weightKg,
        activityLevel,
        goalType,
        livePreview,
        status,
        completedSummary,
        errorMessage,
      ];
}

/// BLoC managing anthropometric onboarding steps, live preview math, and profile persistence.
class OnboardingBloc extends Bloc<OnboardingEvent, OnboardingState> {
  OnboardingBloc({
    required UpsertBiometricProfileUseCase upsertBiometricProfile,
  })  : _upsertBiometricProfile = upsertBiometricProfile,
        super(OnboardingState.initial()) {
    on<OnboardingSexChanged>((event, emit) {
      emit(
        state.copyWith(
          biologicalSex: event.sex,
          status: OnboardingSubmissionStatus.idle,
          clearError: true,
        ),
      );
    });
    on<OnboardingBirthDateChanged>((event, emit) {
      emit(
        state.copyWith(
          birthDate: event.birthDate,
          status: OnboardingSubmissionStatus.idle,
          clearError: true,
        ),
      );
    });
    on<OnboardingHeightChanged>((event, emit) {
      final rounded = (event.heightCm * 2).round() / 2.0;
      emit(
        state.copyWith(
          heightCm: rounded,
          status: OnboardingSubmissionStatus.idle,
          clearError: true,
        ),
      );
    });
    on<OnboardingWeightChanged>((event, emit) {
      final rounded = (event.weightKg * 2).round() / 2.0;
      emit(
        state.copyWith(
          weightKg: rounded,
          status: OnboardingSubmissionStatus.idle,
          clearError: true,
        ),
      );
    });
    on<OnboardingActivityChanged>((event, emit) {
      emit(
        state.copyWith(
          activityLevel: event.activityLevel,
          status: OnboardingSubmissionStatus.idle,
          clearError: true,
        ),
      );
    });
    on<OnboardingGoalChanged>((event, emit) {
      emit(
        state.copyWith(
          goalType: event.goalType,
          status: OnboardingSubmissionStatus.idle,
          clearError: true,
        ),
      );
    });
    on<OnboardingStepNextRequested>((event, emit) {
      if (!state.isLastStep) {
        emit(
          state.copyWith(
            currentStep: state.currentStep + 1,
            clearError: true,
          ),
        );
      }
    });
    on<OnboardingStepBackRequested>((event, emit) {
      if (!state.isFirstStep) {
        emit(
          state.copyWith(
            currentStep: state.currentStep - 1,
            clearError: true,
          ),
        );
      }
    });
    on<OnboardingSubmitted>(_onSubmitted);
  }

  final UpsertBiometricProfileUseCase _upsertBiometricProfile;

  Future<void> _onSubmitted(
    OnboardingSubmitted event,
    Emitter<OnboardingState> emit,
  ) async {
    if (state.isSubmitting) return;

    emit(
      state.copyWith(
        status: OnboardingSubmissionStatus.submitting,
        clearError: true,
      ),
    );

    final result = await _upsertBiometricProfile(
      UpsertBiometricProfileParams(
        birthDate: state.birthDate,
        biologicalSex: state.biologicalSex,
        heightCm: state.heightCm,
        activityLevel: state.activityLevel,
        goalType: state.goalType,
        initialWeightKg: state.weightKg,
      ),
    );

    result.fold(
      (failure) {
        emit(
          state.copyWith(
            status: OnboardingSubmissionStatus.failure,
            errorMessage: failure.message,
          ),
        );
      },
      (summary) {
        emit(
          state.copyWith(
            status: OnboardingSubmissionStatus.success,
            completedSummary: summary,
            clearError: true,
          ),
        );
      },
    );
  }
}
