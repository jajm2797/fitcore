import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:fitcore_mobile/core/router/dashboard_shell_page.dart';
import 'package:fitcore_mobile/core/theme/app_theme.dart';
import 'package:fitcore_mobile/core/theme/theme_mode_cubit.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import 'package:fitcore_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:fitcore_mobile/features/auth/domain/usecases/auth_usecases.dart';
import 'package:fitcore_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/widgets/hydration_card.dart';

import 'auth_bloc_and_interceptor_test.dart';

class _InMemoryThemeStorage implements ThemeStorage {
  String? value;

  @override
  Future<String?> readThemeMode() async => value;

  @override
  Future<void> writeThemeMode(String v) async {
    value = v;
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('ThemeModeCubit & HydrationCard', () {
    test('persists and restores light, dark, and system theme modes', () async {
      final storage = _InMemoryThemeStorage();
      final cubit = ThemeModeCubit(storage: storage);
      expect(cubit.state, ThemeMode.dark);

      await cubit.setThemeMode(ThemeMode.light);
      expect(cubit.state, ThemeMode.light);
      expect(storage.value, 'light');

      final reloaded = ThemeModeCubit(storage: storage);
      await reloaded.load();
      expect(reloaded.state, ThemeMode.light);

      await reloaded.setThemeMode(ThemeMode.system);
      expect(reloaded.state, ThemeMode.system);
      expect(storage.value, 'system');

      await cubit.close();
      await reloaded.close();
    });

    testWidgets('HydrationCard shows Meta cumplida badge only when target met', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: HydrationCard(
              consumedMl: 1500,
              targetMl: 2500,
              isMutating: false,
              onQuickAdd: (_) {},
            ),
          ),
        ),
      );
      expect(find.text('Meta cumplida'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: HydrationCard(
              consumedMl: 2500,
              targetMl: 2500,
              isMutating: false,
              onQuickAdd: (_) {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Meta cumplida'), findsOneWidget);
    });
  });

  group('DashboardShellPage header, theme switcher & logout sheet', () {
    testWidgets(
      'renders dynamic Spanish greeting, initials avatar, theme toggle, and relocates logout to sheet',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final storage = _InMemoryThemeStorage();
        final themeCubit = ThemeModeCubit(storage: storage);
        final authRepo = FakeAuthRepository();
        final anthroRepo = FakeAnthropometryRepository()
          ..summaryResult = Right(sampleBiometricSummary());
        final authBloc = AuthBloc(
          restoreSession: RestoreSessionUseCase(authRepo),
          signInWithGoogle: SignInWithGoogleUseCase(authRepo),
          getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
          signOut: SignOutUseCase(authRepo),
        );
        addTearDown(() async {
          await themeCubit.close();
          await authBloc.close();
        });

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ThemeModeCubit>.value(value: themeCubit),
              BlocProvider<AuthBloc>.value(value: authBloc),
            ],
            child: BlocBuilder<ThemeModeCubit, ThemeMode>(
              builder: (context, mode) {
                return MaterialApp(
                  themeMode: mode,
                  theme: AppTheme.light(),
                  darkTheme: AppTheme.dark(),
                  home: DashboardShellPage(
                    user: AuthUser(
                      id: 'u-1',
                      email: 'joseph@fitcore.dev',
                      fullName: 'Joseph Jimenez',
                      authProvider: 'google',
                      createdAt: DateTime.utc(2026, 12, 15),
                    ),
                    summary: sampleBiometricSummary(),
                    nowOverride: DateTime(2026, 12, 15, 9, 30),
                    weightLogBlocFactory: () =>
                        WeightLogBloc(logWeight: LogWeightUseCase(anthroRepo)),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        // Dynamic morning greeting + formatted Spanish date + initials avatar.
        expect(find.text('Buenos días, Joseph'), findsOneWidget);
        expect(find.text('Martes, 15 dic'), findsOneWidget);
        expect(find.text('JJ'), findsOneWidget);

        // Logout button is NOT directly in the AppBar.
        expect(find.byTooltip('Cerrar sesión'), findsNothing);

        // Quick theme toggle switches from dark to light.
        await tester.tap(find.byTooltip('Cambiar apariencia'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(themeCubit.state, ThemeMode.light);

        // Tapping initials opens Perfil y apariencia sheet with theme selector and logout.
        await tester.tap(find.text('JJ'));
        await tester.pumpAndSettle();
        expect(find.text('Perfil y apariencia'), findsOneWidget);
        expect(find.text('Sistema'), findsOneWidget);
        expect(find.text('Oscuro'), findsOneWidget);
        expect(find.text('Claro'), findsOneWidget);

        // Tapping Cerrar sesión triggers signOut.
        final logoutBtn =
            find.byKey(const ValueKey<String>('profile_sheet_logout_button'));
        await tester.ensureVisible(logoutBtn);
        await tester.tap(logoutBtn);
        await tester.pumpAndSettle();
        expect(authRepo.signOutCalls, 1);
      },
    );
  });
}
