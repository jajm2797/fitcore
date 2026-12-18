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
  ocrLoading,
  ocrReady,
  error,
}

/// Immutable state for barcode lookup, label OCR, and portion confirmation.
class BarcodeLookupState extends Equatable {
  const BarcodeLookupState({
    this.status = BarcodeLookupStatus.idle,
    this.scannedCode,
    this.food,
    this.ocrResult,
    this.errorMessage,
  });

  final BarcodeLookupStatus status;
  final String? scannedCode;
  final BarcodeFood? food;
  final NutritionLabelOCR? ocrResult;
  final String? errorMessage;

  @override
  List<Object?> get props => [
        status,
        scannedCode,
        food,
        ocrResult,
        errorMessage,
      ];
}

/// Coordinates barcode validation, remote Open Food Facts lookup, and label OCR fallback.
class BarcodeLookupCubit extends Cubit<BarcodeLookupState> {
  BarcodeLookupCubit({
    required LookupFoodByBarcodeUseCase lookupFoodByBarcode,
    ExtractNutritionLabelUseCase? extractNutritionLabel,
  })  : _lookupFoodByBarcode = lookupFoodByBarcode,
        _extractNutritionLabel = extractNutritionLabel,
        super(const BarcodeLookupState());

  final LookupFoodByBarcodeUseCase _lookupFoodByBarcode;
  final ExtractNutritionLabelUseCase? _extractNutritionLabel;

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

  Future<void> extractLabelFromFile(String filePath) async {
    final extractor = _extractNutritionLabel;
    if (extractor == null) {
      emit(
        BarcodeLookupState(
          status: BarcodeLookupStatus.error,
          scannedCode: state.scannedCode,
          food: state.food,
          errorMessage: 'El lector de tabla nutricional no está disponible.',
        ),
      );
      return;
    }

    emit(
      BarcodeLookupState(
        status: BarcodeLookupStatus.ocrLoading,
        scannedCode: state.scannedCode,
        food: state.food,
      ),
    );

    final result = await extractor(filePath);
    if (isClosed) return;

    result.fold(
      (failure) {
        emit(
          BarcodeLookupState(
            status: BarcodeLookupStatus.error,
            scannedCode: state.scannedCode,
            food: state.food,
            errorMessage: failure.message,
          ),
        );
      },
      (ocr) {
        emit(
          BarcodeLookupState(
            status: BarcodeLookupStatus.ocrReady,
            scannedCode: state.scannedCode,
            food: state.food,
            ocrResult: ocr,
          ),
        );
      },
    );
  }

  void reset() {
    emit(const BarcodeLookupState());
  }
}
