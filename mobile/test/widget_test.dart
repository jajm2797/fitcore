import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/entities/biometrics_entities.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/bloc/onboarding_bloc.dart';
import 'package:fitcore_mobile/features/auth/domain/usecases/auth_usecases.dart';
import 'package:fitcore_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:fitcore_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'auth_bloc_and_interceptor_test.dart';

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
    'Full flow: Login -> Biometric Onboarding (404) -> Metabolic Summary -> Sign Out',
    (WidgetTester tester) async {
      final authRepo = FakeAuthRepository()..restoreResult = const Right(null);
      final anthroRepo = FakeAnthropometryRepository()
        ..summaryResult = const Left(NotFoundFailure())
        ..upsertResult = Right(sampleBiometricSummary());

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
        ),
      );
      await settle(tester);

      // 1. Login Screen renders Spanish headline and pinned Google Sign-In CTA without overflow.
      expect(find.textContaining('Tu metabolismo'), findsOneWidget);
      expect(find.text('Continuar con Google'), findsOneWidget);

      // 2. User signs in with Google -> /biometrics/summary returns 404 -> routes to Onboarding.
      authRepo.signInResult = Right(sampleAuthUser());
      await tester.tap(find.text('Continuar con Google'));
      await settle(tester);

      expect(find.text('Paso 1 de 3'), findsOneWidget);
      expect(find.textContaining('Calibremos tus datos base'), findsOneWidget);

      // Verify sliders match domain bounds (100-250 cm height, 30-300 kg weight).
      final sliders = tester.widgetList<Slider>(find.byType(Slider)).toList();
      expect(sliders, hasLength(2));
      expect(sliders[0].min, BiometricBounds.minHeightCm);
      expect(sliders[0].max, BiometricBounds.maxHeightCm);
      expect(sliders[1].min, BiometricBounds.minWeightKg);
      expect(sliders[1].max, BiometricBounds.maxWeightKg);

      // 3. Advance through Step 1 -> Step 2 -> Step 3 -> Submit.
      await tester.tap(find.text('Continuar'));
      await settle(tester);
      expect(find.text('Paso 2 de 3'), findsOneWidget);

      await tester.tap(find.text('Continuar'));
      await settle(tester);
      expect(find.text('Paso 3 de 3'), findsOneWidget);
      expect(find.text('Guardar perfil metabólico'), findsOneWidget);

      await tester.tap(find.text('Guardar perfil metabólico'));
      await settle(tester);

      // 4. Metabolic Summary Page renders live BMI, BMR, TDEE, and daily macros.
      expect(find.text('Hola, Carlos'), findsOneWidget);
      expect(find.text('IMC actual'), findsOneWidget);
      expect(find.text('TMB (Mifflin-St Jeor)'), findsOneWidget);
      expect(find.text('Gasto total (TDEE)'), findsOneWidget);
      expect(find.text('Objetivos diarios de macronutrientes'), findsOneWidget);

      // 5. Tapping top-bar logout icon returns cleanly to Login Screen.
      await tester.tap(find.byTooltip('Cerrar sesión'));
      await settle(tester);

      expect(find.text('Continuar con Google'), findsOneWidget);
    },
  );

  testWidgets(
    'Small phone portrait (375x667) with reduced motion renders without layout overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(375, 667);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final authRepo = FakeAuthRepository()
        ..restoreResult = Right(sampleAuthUser());
      final anthroRepo = FakeAnthropometryRepository()
        ..summaryResult = const Left(NotFoundFailure());

      final authBloc = AuthBloc(
        restoreSession: RestoreSessionUseCase(authRepo),
        signInWithGoogle: SignInWithGoogleUseCase(authRepo),
        signOut: SignOutUseCase(authRepo),
        getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
      )..add(const AuthSessionChecked());
      addTearDown(authBloc.close);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: FitCoreApp(
            authBloc: authBloc,
            onboardingBlocFactory: () => OnboardingBloc(
              upsertBiometricProfile: UpsertBiometricProfileUseCase(anthroRepo),
            ),
          ),
        ),
      );
      await settle(tester);

      expect(find.text('Paso 1 de 3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MetabolicSummaryPage pull-to-refresh awaits AuthBloc refresh completion',
    (WidgetTester tester) async {
      final initialSummary = sampleBiometricSummary();
      final authRepo = FakeAuthRepository()
        ..restoreResult = Right(sampleAuthUser());
      final anthroRepo = FakeAnthropometryRepository()
        ..summaryResult = Right(initialSummary);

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
        ),
      );
      await settle(tester);
      expect(find.text('80.0 kg', findRichText: true), findsOneWidget);

      // Intercept the next summary fetch with an unresolved Completer.
      final refreshCompleter = Completer<Either<Failure, BiometricSummary>>();
      anthroRepo.onGetSummary = () => refreshCompleter.future;

      // Trigger pull-to-refresh gesture on ListView.
      await tester.fling(find.byType(ListView), const Offset(0, 320), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // AuthBloc must currently be in isRefreshing=true while awaiting the API.
      expect(
        authBloc.state,
        isA<AuthAuthenticated>().having((s) => s.isRefreshing, 'isRefreshing', isTrue),
      );

      // Complete the refresh with an updated weight (78.5 kg).
      final updatedSummary = BiometricSummary(
        profile: initialSummary.profile,
        latestWeight: WeightLogEntry(
          id: initialSummary.latestWeight.id,
          userId: initialSummary.latestWeight.userId,
          weightKg: 78.5,
          recordedAt: initialSummary.latestWeight.recordedAt,
        ),
        metrics: initialSummary.metrics,
      );
      refreshCompleter.complete(Right(updatedSummary));
      await settle(tester);

      expect(
        authBloc.state,
        isA<AuthAuthenticated>().having((s) => s.isRefreshing, 'isRefreshing', isFalse),
      );
      expect(find.text('78.5 kg', findRichText: true), findsOneWidget);
    },
  );
}
