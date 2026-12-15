import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/health_daily_metric.dart';
import '../../domain/services/health_connect_gateway.dart';
import '../../domain/usecases/sync_health_connect_usecase.dart';

/// Events for [HealthSyncBloc].
sealed class HealthSyncEvent extends Equatable {
  const HealthSyncEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Loads today's previously synced wearable metric from the backend.
final class HealthSyncLoadRequested extends HealthSyncEvent {
  const HealthSyncLoadRequested({this.date});

  final DateTime? date;

  @override
  List<Object?> get props => <Object?>[date];
}

/// Triggers an on-device Health Connect read and idempotent backend upsert.
final class HealthSyncTriggered extends HealthSyncEvent {
  const HealthSyncTriggered({this.date});

  final DateTime? date;

  @override
  List<Object?> get props => <Object?>[date];
}

/// Availability/sync status for the Health Connect card.
enum HealthSyncUiStatus {
  idle,
  loading,
  syncing,
  synced,
  unavailable,
  permissionDenied,
  error,
}

/// State emitted by [HealthSyncBloc].
final class HealthSyncState extends Equatable {
  const HealthSyncState({
    this.status = HealthSyncUiStatus.idle,
    this.metric,
    this.message,
  });

  final HealthSyncUiStatus status;
  final HealthDailyMetric? metric;
  final String? message;

  bool get isBusy =>
      status == HealthSyncUiStatus.loading ||
      status == HealthSyncUiStatus.syncing;

  HealthSyncState copyWith({
    HealthSyncUiStatus? status,
    HealthDailyMetric? metric,
    String? message,
    bool clearMessage = false,
  }) {
    return HealthSyncState(
      status: status ?? this.status,
      metric: metric ?? this.metric,
      message: clearMessage ? null : (message ?? this.message),
    );
  }

  @override
  List<Object?> get props => <Object?>[status, metric, message];
}

/// BLoC coordinating Android Health Connect reads and backend synchronization.
class HealthSyncBloc extends Bloc<HealthSyncEvent, HealthSyncState> {
  HealthSyncBloc({
    required SyncHealthConnectUseCase syncHealthConnect,
    required GetDailyHealthMetricUseCase getDailyMetric,
  })  : _syncHealthConnect = syncHealthConnect,
        _getDailyMetric = getDailyMetric,
        super(const HealthSyncState()) {
    on<HealthSyncLoadRequested>(_onLoadRequested);
    on<HealthSyncTriggered>(_onSyncTriggered);
  }

  final SyncHealthConnectUseCase _syncHealthConnect;
  final GetDailyHealthMetricUseCase _getDailyMetric;

  Future<void> _onLoadRequested(
    HealthSyncLoadRequested event,
    Emitter<HealthSyncState> emit,
  ) async {
    emit(state.copyWith(status: HealthSyncUiStatus.loading, clearMessage: true));
    final targetDate = event.date ?? DateTime.now();
    final result = await _getDailyMetric(targetDate);
    result.fold(
      (_) => emit(state.copyWith(status: HealthSyncUiStatus.idle)),
      (metric) => emit(
        state.copyWith(
          status:
              metric != null ? HealthSyncUiStatus.synced : HealthSyncUiStatus.idle,
          metric: metric,
        ),
      ),
    );
  }

  Future<void> _onSyncTriggered(
    HealthSyncTriggered event,
    Emitter<HealthSyncState> emit,
  ) async {
    if (state.isBusy) return;
    emit(state.copyWith(status: HealthSyncUiStatus.syncing, clearMessage: true));
    final targetDate = event.date ?? DateTime.now();
    final outcome = await _syncHealthConnect(targetDate);

    switch (outcome.readStatus) {
      case HealthConnectReadStatus.success:
        emit(
          state.copyWith(
            status: HealthSyncUiStatus.synced,
            metric: outcome.metric,
            clearMessage: true,
          ),
        );
        break;
      case HealthConnectReadStatus.unavailable:
        emit(
          state.copyWith(
            status: HealthSyncUiStatus.unavailable,
            message: outcome.failure?.message ??
                'Health Connect no está disponible en este dispositivo.',
          ),
        );
        break;
      case HealthConnectReadStatus.permissionDenied:
        emit(
          state.copyWith(
            status: HealthSyncUiStatus.permissionDenied,
            message: outcome.failure?.message ??
                'Permisos de Health Connect denegados. Actívalos en Ajustes.',
          ),
        );
        break;
      case HealthConnectReadStatus.error:
        emit(
          state.copyWith(
            status: HealthSyncUiStatus.error,
            message: outcome.failure?.message ??
                'No se pudo sincronizar con Health Connect.',
          ),
        );
        break;
    }
  }
}
