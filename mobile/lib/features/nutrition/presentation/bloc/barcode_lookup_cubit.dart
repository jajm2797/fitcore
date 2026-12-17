import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../domain/entities/food_entities.dart';
import '../../domain/usecases/food_catalog_usecases.dart';

/// Lifecycle status for [BarcodeLookupCubit].
enum BarcodeLookupStatus {
  idle,
  loading,
  found,
  notFound,
  error,
}

/// Immutable state for barcode lookup and portion confirmation.
class BarcodeLookupState extends Equatable {
  const BarcodeLookupState({
    this.status = BarcodeLookupStatus.idle,
    this.scannedCode,
    this.food,
    this.errorMessage,
  });

  final BarcodeLookupStatus status;
  final String? scannedCode;
  final BarcodeFood? food;
  final String? errorMessage;

  @override
  List<Object?> get props => [status, scannedCode, food, errorMessage];
}

/// Coordinates barcode validation and remote Open Food Facts lookup.
class BarcodeLookupCubit extends Cubit<BarcodeLookupState> {
  BarcodeLookupCubit({
    required LookupFoodByBarcodeUseCase lookupFoodByBarcode,
  })  : _lookupFoodByBarcode = lookupFoodByBarcode,
        super(const BarcodeLookupState());

  final LookupFoodByBarcodeUseCase _lookupFoodByBarcode;

  Future<void> lookupBarcode(String rawCode) async {
    final normalized = BarcodeFood.validateBarcode(rawCode);
    if (normalized == null) {
      emit(
        BarcodeLookupState(
          status: BarcodeLookupStatus.error,
          scannedCode: rawCode.trim(),
          errorMessage: 'Código inválido. Ingresa entre 8 y 14 dígitos.',
        ),
      );
      return;
    }

    if (state.status == BarcodeLookupStatus.loading) return;

    emit(
      BarcodeLookupState(
        status: BarcodeLookupStatus.loading,
        scannedCode: normalized,
      ),
    );

    final result = await _lookupFoodByBarcode(normalized);
    if (isClosed) return;

    result.fold(
      (failure) {
        if (failure is NotFoundFailure) {
          emit(
            BarcodeLookupState(
              status: BarcodeLookupStatus.notFound,
              scannedCode: normalized,
              errorMessage:
                  'No encontramos este producto en Open Food Facts. Puedes intentarlo de nuevo o registrarlo manualmente.',
            ),
          );
        } else {
          emit(
            BarcodeLookupState(
              status: BarcodeLookupStatus.error,
              scannedCode: normalized,
              errorMessage: failure.message,
            ),
          );
        }
      },
      (food) {
        emit(
          BarcodeLookupState(
            status: BarcodeLookupStatus.found,
            scannedCode: normalized,
            food: food,
          ),
        );
      },
    );
  }

  void reset() {
    emit(const BarcodeLookupState());
  }
}
