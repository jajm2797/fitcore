import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/biometrics_entities.dart';
import '../../domain/repositories/anthropometry_repository.dart';
import '../../domain/usecases/anthropometry_usecases.dart';

/// Events processed by [WeightLogBloc].
sealed class WeightLogEvent extends Equatable {
  const WeightLogEvent();

  @override
  List<Object?> get props => const [];
}

/// Submits a new weight entry to `POST /api/v1/biometrics/weights`.
final class WeightLogSubmitted extends WeightLogEvent {
  const WeightLogSubmitted({
    required this.weightKg,
    this.bodyFatPct,
    this.notes,
  });

  final double weightKg;
  final double? bodyFatPct;
  final String? notes;

  @override
  List<Object?> get props => [weightKg, bodyFatPct, notes];
}

/// States emitted by [WeightLogBloc].
sealed class WeightLogState extends Equatable {
  const WeightLogState();

  @override
  List<Object?> get props => const [];
}

/// Initial idle state before submission.
final class WeightLogInitial extends WeightLogState {
  const WeightLogInitial();
}

/// Network request in progress.
final class WeightLogSubmitting extends WeightLogState {
  const WeightLogSubmitting();
}

/// Weight entry persisted successfully.
final class WeightLogSuccess extends WeightLogState {
  const WeightLogSuccess(this.entry);

  final WeightLogEntry entry;

  @override
  List<Object?> get props => [entry];
}

/// Submission failed with a user-facing error message.
final class WeightLogFailure extends WeightLogState {
  const WeightLogFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// Manages weight-logging submission state via [LogWeightUseCase].
class WeightLogBloc extends Bloc<WeightLogEvent, WeightLogState> {
  WeightLogBloc({required LogWeightUseCase logWeight})
      : _logWeight = logWeight,
        super(const WeightLogInitial()) {
    on<WeightLogSubmitted>(_onSubmitted);
  }

  final LogWeightUseCase _logWeight;

  Future<void> _onSubmitted(
    WeightLogSubmitted event,
    Emitter<WeightLogState> emit,
  ) async {
    emit(const WeightLogSubmitting());

    final trimmedNotes = event.notes?.trim();
    final result = await _logWeight(
      LogWeightParams(
        weightKg: event.weightKg,
        bodyFatPct: event.bodyFatPct,
        notes: (trimmedNotes == null || trimmedNotes.isEmpty)
            ? null
            : trimmedNotes,
      ),
    );

    result.fold(
      (failure) => emit(WeightLogFailure(failure.message)),
      (entry) => emit(WeightLogSuccess(entry)),
    );
  }
}
