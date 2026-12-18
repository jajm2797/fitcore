import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/core/theme/app_theme.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import 'package:fitcore_mobile/features/auth/domain/usecases/auth_usecases.dart';
import 'package:fitcore_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:fitcore_mobile/features/auth/presentation/pages/login_page.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/food_entities.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/parsed_food_item.dart';
import 'package:fitcore_mobile/features/nutrition/domain/repositories/food_catalog_repository.dart';
import 'package:fitcore_mobile/features/nutrition/domain/repositories/nutrition_repository.dart';
import 'package:fitcore_mobile/features/nutrition/domain/usecases/food_catalog_usecases.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/barcode_lookup_cubit.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/widgets/barcode_scanner_sheet.dart';

import 'auth_bloc_and_interceptor_test.dart';

class _FakeFoodCatalogRepo implements FoodCatalogRepository {
  Either<Failure, BarcodeFood> barcodeResult = const Left(
    NotFoundFailure('No encontrado'),
  );

  @override
  Future<Either<Failure, BarcodeFood>> lookupFoodByBarcode(String code) async {
    return barcodeResult;
  }

  @override
  Future<Either<Failure, List<ParsedFoodItem>>> parseMealText(
    String text,
  ) async =>
      const Right([]);

  @override
  Future<Either<Failure, List<FoodItem>>> searchFoods({
    String query = '',
    int limit = 25,
  }) async =>
      const Right([]);

  @override
  Future<Either<Failure, FoodItem>> createFood(CreateFoodParams params) async =>
      const Left(ServerFailure());

  @override
  Future<Either<Failure, List<FavoriteMeal>>> listFavoriteMeals() async =>
      const Right([]);

  @override
  Future<Either<Failure, FavoriteMeal>> createFavoriteMeal(
    CreateFavoriteMealParams params,
  ) async =>
      const Left(ServerFailure());

  @override
  Future<Either<Failure, void>> deleteFavoriteMeal(String favoriteId) async =>
      const Right(null);

  @override
  Future<Either<Failure, List<FrequentFood>>> listFrequentFoods({
    int limit = 10,
  }) async =>
      const Right([]);

  @override
  Future<Either<Failure, NutritionLabelOCR>> extractNutritionLabel(
    String filePath,
  ) async =>
      const Left(ServerFailure());
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('CU-17 Barcode domain & validation', () {
    test('validateBarcode accepts 8-14 digits and rejects invalid formats', () {
      expect(BarcodeFood.validateBarcode('7501055300075'), '7501055300075');
      expect(BarcodeFood.validateBarcode(' 12345678 '), '12345678');
      expect(BarcodeFood.validateBarcode('1234567'), isNull);
      expect(BarcodeFood.validateBarcode('123456789012345'), isNull);
      expect(BarcodeFood.validateBarcode('75010ABC00075'), isNull);
    });

    test('calculateForGrams computes proportional calories and macros', () {
      const food = BarcodeFood(
        barcode: '7501055300075',
        name: 'Yogurt Griego',
        brand: 'Oikos',
        kcalPer100g: 60,
        proteinGPer100g: 10,
        carbsGPer100g: 4,
        fatGPer100g: 0.5,
      );

      final portion = food.calculateForGrams(150);
      expect(portion.grams, 150);
      expect(portion.calories, 90);
      expect(portion.proteinG, 15);
      expect(portion.carbsG, 6);
      expect(portion.fatsG, 0.75);
    });
  });

  testWidgets('LoginPage renders official FitCore brand asset without bolt icon',
      (tester) async {
    final authRepo = FakeAuthRepository();
    final anthroRepo = FakeAnthropometryRepository();
    final authBloc = AuthBloc(
      restoreSession: RestoreSessionUseCase(authRepo),
      signInWithGoogle: SignInWithGoogleUseCase(authRepo),
      signOut: SignOutUseCase(authRepo),
      getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
    );
    addTearDown(authBloc.close);

    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const LoginPage(isSigningIn: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('login_brand_logo')),
      findsOneWidget,
    );
    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.bolt_rounded), findsNothing);
  });

  testWidgets(
    'BarcodeScannerSheet handles not-found state and retries cleanly',
    (tester) async {
      final repo = _FakeFoodCatalogRepo()
        ..barcodeResult = const Left(
          NotFoundFailure('No encontrado'),
        );
      final cubit = BarcodeLookupCubit(
        lookupFoodByBarcode: LookupFoodByBarcodeUseCase(repo),
      );
      addTearDown(cubit.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: BlocProvider<BarcodeLookupCubit>.value(
              value: cubit,
              child: const BarcodeScannerSheet(
                scannerPreviewOverride: SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('barcode_manual_input')),
        '0000000000000',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('barcode_manual_submit')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Producto no encontrado'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('barcode_error_banner')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('barcode_retry_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Escanear código de barras'), findsOneWidget);
    },
  );

  testWidgets(
    'BarcodeScannerSheet updates live macros on portion change and returns LogMealParams',
    (tester) async {
      final repo = _FakeFoodCatalogRepo()
        ..barcodeResult = const Right(
          BarcodeFood(
            barcode: '7501055300075',
            name: 'Yogurt Griego',
            brand: 'Oikos',
            kcalPer100g: 60,
            proteinGPer100g: 10,
            carbsGPer100g: 4,
            fatGPer100g: 0.5,
            servingSize: '150 g',
          ),
        );
      final cubit = BarcodeLookupCubit(
        lookupFoodByBarcode: LookupFoodByBarcodeUseCase(repo),
      );
      addTearDown(cubit.close);

      LogMealParams? returnedParams;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    returnedParams = await showModalBottomSheet<LogMealParams>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => BlocProvider<BarcodeLookupCubit>.value(
                        value: cubit,
                        child: const BarcodeScannerSheet(
                          scannerPreviewOverride: SizedBox.shrink(),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('barcode_manual_input')),
        '7501055300075',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('barcode_manual_submit')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Yogurt Griego'), findsOneWidget);
      expect(find.text('60 kcal'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey<String>('barcode_grams_input')),
        '150',
      );
      await tester.pumpAndSettle();

      expect(find.text('90 kcal'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('barcode_confirm_save_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('barcode_confirm_save_button')),
      );
      await tester.pumpAndSettle();

      expect(returnedParams, isNotNull);
      expect(returnedParams!.name, 'Yogurt Griego (Oikos)');
      expect(returnedParams!.calories, 90);
      expect(returnedParams!.proteinG, 15);
    },
  );
}
