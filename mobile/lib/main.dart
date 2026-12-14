import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/config/injection_container.dart';
import 'core/router/session_gate_page.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_tokens.dart';
import 'features/anthropometry/presentation/bloc/onboarding_bloc.dart';
import 'features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/nutrition/data/datasources/meal_photo_picker.dart';
import 'features/nutrition/presentation/bloc/daily_intake_bloc.dart';
import 'features/nutrition/presentation/bloc/meal_entry_bloc.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.canvas,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  await initDependencies();
  runApp(
    FitCoreApp(
      authBloc: sl<AuthBloc>()..add(const AuthSessionChecked()),
      onboardingBlocFactory: () => sl<OnboardingBloc>(),
      weightLogBlocFactory: () => sl<WeightLogBloc>(),
      dailyIntakeBlocFactory: () => sl<DailyIntakeBloc>(),
      mealEntryBlocFactory: () => sl<MealEntryBloc>(),
      mealPhotoPicker: sl<MealPhotoPicker>(),
    ),
  );
}

/// Root FitCore Flutter application widget.
class FitCoreApp extends StatelessWidget {
  const FitCoreApp({
    super.key,
    required this.authBloc,
    required this.onboardingBlocFactory,
    required this.weightLogBlocFactory,
    this.dailyIntakeBlocFactory,
    this.mealEntryBlocFactory,
    this.mealPhotoPicker,
  });

  final AuthBloc authBloc;
  final OnboardingBloc Function() onboardingBlocFactory;
  final WeightLogBloc Function() weightLogBlocFactory;
  final DailyIntakeBloc Function()? dailyIntakeBlocFactory;
  final MealEntryBloc Function()? mealEntryBlocFactory;
  final MealPhotoPicker? mealPhotoPicker;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AuthBloc>.value(
      value: authBloc,
      child: MaterialApp(
        title: 'FitCore',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.dark,
        theme: AppTheme.dark(),
        darkTheme: AppTheme.dark(),
        home: SessionGatePage(
          onboardingBlocFactory: onboardingBlocFactory,
          weightLogBlocFactory: weightLogBlocFactory,
          dailyIntakeBlocFactory: dailyIntakeBlocFactory,
          mealEntryBlocFactory: mealEntryBlocFactory,
          mealPhotoPicker: mealPhotoPicker,
        ),
      ),
    );
  }
}
