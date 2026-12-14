import 'package:dartz/dartz.dart';
import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/entities/biometrics_entities.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/repositories/anthropometry_repository.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_bloc_and_interceptor_test.dart';

void main() {
  group('WeightLogBloc', () {
    late FakeAnthropometryRepository anthroRepo;
    late WeightLogBloc bloc;

    setUp(() {
      anthroRepo = FakeAnthropometryRepository();
      bloc = WeightLogBloc(logWeight: LogWeightUseCase(anthroRepo));
    });

    tearDown(() => bloc.close());

    test('emits submitting then success and trims empty notes to null', () async {
      LogWeightParams? captured;
      final expectedEntry = WeightLogEntry(
        id: '01950000-0000-7000-8000-000000000099',
        userId: '01950000-0000-7000-8000-000000000001',
        weightKg: 78.4,
        bodyFatPct: 16.2,
        recordedAt: DateTime.utc(2026, 12, 14),
      );
      anthroRepo.onLogWeight = (params) async {
        captured = params;
        return Right(expectedEntry);
      };

      expect(bloc.state, const WeightLogInitial());

      bloc.add(
        const WeightLogSubmitted(
          weightKg: 78.4,
          bodyFatPct: 16.2,
          notes: '   ',
        ),
      );

      await expectLater(
        bloc.stream,
        emitsInOrder([
          const WeightLogSubmitting(),
          WeightLogSuccess(expectedEntry),
        ]),
      );

      expect(captured, isNotNull);
      expect(captured!.weightKg, 78.4);
      expect(captured!.bodyFatPct, 16.2);
      expect(captured!.notes, isNull);
    });

    test('emits submitting then failure when repository returns error', () async {
      anthroRepo.logWeightResult =
          const Left(ServerFailure('No pudimos guardar tu peso.'));

      bloc.add(
        const WeightLogSubmitted(
          weightKg: 79.0,
          notes: 'En ayunas',
        ),
      );

      await expectLater(
        bloc.stream,
        emitsInOrder([
          const WeightLogSubmitting(),
          const WeightLogFailure('No pudimos guardar tu peso.'),
        ]),
      );
    });
  });
}
