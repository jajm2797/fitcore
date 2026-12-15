import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/activities/presentation/bloc/daily_activities_bloc.dart';
import '../../features/activities/presentation/widgets/activity_log_bottom_sheet.dart';
import '../../features/activities/presentation/widgets/daily_activities_section.dart';
import '../../features/analytics/presentation/bloc/progress_analytics_bloc.dart';
import '../../features/analytics/presentation/pages/progress_analytics_page.dart';
import '../../features/anthropometry/domain/entities/biometrics_entities.dart';
import '../../features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import '../../features/anthropometry/presentation/pages/metabolic_summary_page.dart';
import '../../features/auth/domain/entities/auth_user.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/health/presentation/bloc/health_sync_bloc.dart';
import '../../features/health/presentation/widgets/health_connect_sync_card.dart';
import '../../features/hydration/presentation/bloc/water_reminder_bloc.dart';
import '../../features/hydration/presentation/widgets/water_reminder_bottom_sheet.dart';
import '../../features/nutrition/domain/services/meal_photo_picker.dart';
import '../../features/nutrition/presentation/bloc/daily_intake_bloc.dart';
import '../../features/nutrition/presentation/bloc/food_catalog_bloc.dart';
import '../../features/nutrition/presentation/bloc/meal_entry_bloc.dart';
import '../../features/nutrition/presentation/widgets/daily_meals_section.dart';
import '../../features/nutrition/presentation/widgets/hydration_card.dart';
import '../../features/nutrition/presentation/widgets/hydration_log_bottom_sheet.dart';
import '../../features/nutrition/presentation/widgets/meal_log_bottom_sheet.dart';
import '../../features/training/presentation/bloc/training_bloc.dart';
import '../../features/training/presentation/pages/training_page.dart';
import '../theme/app_tokens.dart';
import '../widgets/fitcore_widgets.dart';

/// Top-level authenticated dashboard coordinator managing navigation between
/// "Hoy" (metabolic summary, meals, hydration, activities) and "Progreso" (charts).
class DashboardShellPage extends StatefulWidget {
  const DashboardShellPage({
    super.key,
    required this.user,
    required this.summary,
    required this.weightLogBlocFactory,
    this.dailyIntakeBlocFactory,
    this.mealEntryBlocFactory,
    this.mealPhotoPicker,
    this.foodCatalogBlocFactory,
    this.waterReminderBlocFactory,
    this.dailyActivitiesBlocFactory,
    this.progressAnalyticsBlocFactory,
    this.trainingBlocFactory,
    this.healthSyncBlocFactory,
    this.isRefreshing = false,
  });

  final AuthUser user;
  final BiometricSummary summary;
  final WeightLogBloc Function() weightLogBlocFactory;
  final DailyIntakeBloc Function()? dailyIntakeBlocFactory;
  final MealEntryBloc Function()? mealEntryBlocFactory;
  final MealPhotoPicker? mealPhotoPicker;
  final FoodCatalogBloc Function()? foodCatalogBlocFactory;
  final WaterReminderBloc Function()? waterReminderBlocFactory;
  final DailyActivitiesBloc Function()? dailyActivitiesBlocFactory;
  final ProgressAnalyticsBloc Function()? progressAnalyticsBlocFactory;
  final TrainingBloc Function()? trainingBlocFactory;
  final HealthSyncBloc Function()? healthSyncBlocFactory;
  final bool isRefreshing;

  @override
  State<DashboardShellPage> createState() => _DashboardShellPageState();
}

class _DashboardShellPageState extends State<DashboardShellPage> {
  int _selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    final providers = <BlocProvider<dynamic>>[];
    if (widget.dailyIntakeBlocFactory != null) {
      providers.add(
        BlocProvider<DailyIntakeBloc>(
          create: (_) =>
              widget.dailyIntakeBlocFactory!()..add(const DailyIntakeLoadRequested()),
        ),
      );
    }
    if (widget.dailyActivitiesBlocFactory != null) {
      providers.add(
        BlocProvider<DailyActivitiesBloc>(
          create: (_) => widget.dailyActivitiesBlocFactory!()
            ..add(const DailyActivitiesLoadRequested()),
        ),
      );
    }
    if (widget.progressAnalyticsBlocFactory != null) {
      providers.add(
        BlocProvider<ProgressAnalyticsBloc>(
          create: (_) => widget.progressAnalyticsBlocFactory!()
            ..add(const ProgressAnalyticsLoadRequested()),
        ),
      );
    }
    if (widget.waterReminderBlocFactory != null) {
      providers.add(
        BlocProvider<WaterReminderBloc>(
          create: (_) => widget.waterReminderBlocFactory!()
            ..add(
              const WaterReminderLoadRequested(
                consumedMl: 0,
                targetMl: 2000,
              ),
            ),
        ),
      );
    }
    if (widget.trainingBlocFactory != null) {
      providers.add(
        BlocProvider<TrainingBloc>(
          create: (_) =>
              widget.trainingBlocFactory!()..add(const TrainingLoadRequested()),
        ),
      );
    }
    if (widget.healthSyncBlocFactory != null) {
      providers.add(
        BlocProvider<HealthSyncBloc>(
          create: (_) => widget.healthSyncBlocFactory!()
            ..add(const HealthSyncLoadRequested()),
        ),
      );
    }

    final shell = _DashboardShellView(
      user: widget.user,
      summary: widget.summary,
      isRefreshing: widget.isRefreshing,
      selectedTab: _selectedTab,
      onTabChanged: (idx) {
        HapticFeedback.selectionClick();
        setState(() => _selectedTab = idx);
      },
      weightLogBlocFactory: widget.weightLogBlocFactory,
      mealEntryBlocFactory: widget.mealEntryBlocFactory,
      mealPhotoPicker: widget.mealPhotoPicker,
      foodCatalogBlocFactory: widget.foodCatalogBlocFactory,
      hasIntakeBloc: widget.dailyIntakeBlocFactory != null,
      hasWaterReminderBloc: widget.waterReminderBlocFactory != null,
      hasActivitiesBloc: widget.dailyActivitiesBlocFactory != null,
      hasAnalyticsBloc: widget.progressAnalyticsBlocFactory != null,
      hasTrainingBloc: widget.trainingBlocFactory != null,
      hasHealthSyncBloc: widget.healthSyncBlocFactory != null,
    );

    if (providers.isEmpty) {
      return shell;
    }

    return MultiBlocProvider(
      providers: providers,
      child: shell,
    );
  }
}

class _DashboardShellView extends StatelessWidget {
  const _DashboardShellView({
    required this.user,
    required this.summary,
    required this.isRefreshing,
    required this.selectedTab,
    required this.onTabChanged,
    required this.weightLogBlocFactory,
    this.mealEntryBlocFactory,
    this.mealPhotoPicker,
    this.foodCatalogBlocFactory,
    required this.hasIntakeBloc,
    required this.hasWaterReminderBloc,
    required this.hasActivitiesBloc,
    required this.hasAnalyticsBloc,
    required this.hasTrainingBloc,
    required this.hasHealthSyncBloc,
  });

  final AuthUser user;
  final BiometricSummary summary;
  final bool isRefreshing;
  final int selectedTab;
  final ValueChanged<int> onTabChanged;
  final WeightLogBloc Function() weightLogBlocFactory;
  final MealEntryBloc Function()? mealEntryBlocFactory;
  final MealPhotoPicker? mealPhotoPicker;
  final FoodCatalogBloc Function()? foodCatalogBlocFactory;
  final bool hasIntakeBloc;
  final bool hasWaterReminderBloc;
  final bool hasActivitiesBloc;
  final bool hasAnalyticsBloc;
  final bool hasTrainingBloc;
  final bool hasHealthSyncBloc;

  Future<void> _openMealLogSheet(BuildContext context) async {
    final factory = mealEntryBlocFactory;
    final picker = mealPhotoPicker;
    if (factory == null || picker == null) return;
    HapticFeedback.lightImpact();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.card),
        ),
      ),
      builder: (_) {
        final mealProvider = BlocProvider<MealEntryBloc>(
          create: (_) => factory(),
          child: MealLogBottomSheet(photoPicker: picker),
        );
        if (foodCatalogBlocFactory == null) {
          return mealProvider;
        }
        return BlocProvider<FoodCatalogBloc>(
          create: (_) =>
              foodCatalogBlocFactory!()..add(const FoodCatalogOpened()),
          child: mealProvider,
        );
      },
    );

    if (saved == true && context.mounted) {
      if (hasIntakeBloc) {
        context
            .read<DailyIntakeBloc>()
            .add(const DailyIntakeLoadRequested(silent: true));
      }
      if (hasAnalyticsBloc) {
        context
            .read<ProgressAnalyticsBloc>()
            .add(const ProgressAnalyticsLoadRequested(silent: true));
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Comida registrada correctamente'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _openWaterReminderSheet(
    BuildContext context,
    int consumedMl,
    int targetMl,
  ) async {
    if (!hasWaterReminderBloc) return;
    HapticFeedback.lightImpact();
    final reminderBloc = context.read<WaterReminderBloc>();
    reminderBloc.add(
      WaterReminderLoadRequested(consumedMl: consumedMl, targetMl: targetMl),
    );
    final outcome = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.card),
        ),
      ),
      builder: (_) => BlocProvider<WaterReminderBloc>.value(
        value: reminderBloc,
        child: WaterReminderBottomSheet(
          consumedMl: consumedMl,
          targetMl: targetMl,
        ),
      ),
    );
    if (outcome == 'saved' && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Recordatorios de hidratación actualizados'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } else if (outcome == 'denied' && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Preferencias guardadas. Activa el permiso de notificaciones en tu dispositivo para recibir avisos.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _openWaterLogSheet(BuildContext context) async {
    if (!hasIntakeBloc) return;
    final intakeBloc = context.read<DailyIntakeBloc>();
    HapticFeedback.lightImpact();
    final amountMl = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.card),
        ),
      ),
      builder: (_) => const HydrationLogBottomSheet(),
    );

    if (amountMl != null && context.mounted) {
      intakeBloc.add(DailyIntakeHydrationAdded(amountMl));
    }
  }

  Future<void> _openActivityLogSheet(BuildContext context) async {
    if (!hasActivitiesBloc) return;
    final activitiesBloc = context.read<DailyActivitiesBloc>();
    HapticFeedback.lightImpact();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.card),
        ),
      ),
      builder: (_) => BlocProvider<DailyActivitiesBloc>.value(
        value: activitiesBloc,
        child: const ActivityLogBottomSheet(),
      ),
    );

    if (saved == true && context.mounted) {
      if (hasAnalyticsBloc) {
        context
            .read<ProgressAnalyticsBloc>()
            .add(const ProgressAnalyticsLoadRequested(silent: true));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final firstName = user.fullName.trim().split(' ').first;

    final intakeState = hasIntakeBloc
        ? context.watch<DailyIntakeBloc>().state
        : const DailyIntakeState();
    final activitiesState = hasActivitiesBloc
        ? context.watch<DailyActivitiesBloc>().state
        : const DailyActivitiesState();
    final trainingState = hasTrainingBloc
        ? context.watch<TrainingBloc>().state
        : const TrainingState();

    final todayBody = _buildTodayBody(
      context,
      intakeState,
      activitiesState,
      spinningBurnedCalories: trainingState.spinningSummary.totalCaloriesBurned,
    );

    final pages = <Widget>[todayBody];
    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.today_outlined),
        selectedIcon: Icon(Icons.today_rounded, color: AppColors.accent),
        label: 'Hoy',
      ),
    ];

    if (hasTrainingBloc) {
      pages.add(
        TrainingPage(
          userWeightKg: summary.latestWeight.weightKg,
          onSpinningLogged: () {
            if (hasIntakeBloc) {
              context
                  .read<DailyIntakeBloc>()
                  .add(const DailyIntakeLoadRequested(silent: true));
            }
          },
        ),
      );
      destinations.add(
        const NavigationDestination(
          icon: Icon(Icons.fitness_center_outlined),
          selectedIcon:
              Icon(Icons.fitness_center_rounded, color: AppColors.accent),
          label: 'Entrenar',
        ),
      );
    }

    if (hasAnalyticsBloc) {
      pages.add(const ProgressAnalyticsPage());
      destinations.add(
        const NavigationDestination(
          icon: Icon(Icons.insights_outlined),
          selectedIcon: Icon(Icons.insights_rounded, color: AppColors.accent),
          label: 'Progreso',
        ),
      );
    }

    final safeTabIndex = selectedTab.clamp(0, pages.length - 1);
    Widget body = pages.length > 1
        ? IndexedStack(index: safeTabIndex, children: pages)
        : todayBody;

    if (hasIntakeBloc) {
      body = BlocListener<DailyIntakeBloc, DailyIntakeState>(
        listener: (context, state) {
          if (hasWaterReminderBloc &&
              !state.isLoading &&
              !state.isMutating &&
              state.errorMessage == null) {
            context.read<WaterReminderBloc>().add(
                  WaterReminderHydrationProgressChanged(
                    consumedMl: state.summary.hydrationTotalMl,
                    targetMl: state.summary.hydrationTargetMl,
                  ),
                );
          }
          final msg = state.feedbackMessage ?? state.errorMessage;
          if (msg != null && msg.isNotEmpty) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(msg),
                  behavior: SnackBarBehavior.floating,
                ),
              );
          }
        },
        child: body,
      );
    }

    if (hasActivitiesBloc) {
      body = BlocListener<DailyActivitiesBloc, DailyActivitiesState>(
        listener: (context, state) {
          final msg = state.feedbackMessage ?? state.errorMessage;
          if (msg != null && msg.isNotEmpty) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(msg),
                  behavior: SnackBarBehavior.floating,
                ),
              );
          }
        },
        child: body,
      );
    }

    if (hasHealthSyncBloc && hasAnalyticsBloc) {
      body = BlocListener<HealthSyncBloc, HealthSyncState>(
        listenWhen: (previous, current) =>
            previous.status == HealthSyncUiStatus.syncing &&
            current.status == HealthSyncUiStatus.synced,
        listener: (context, _) {
          context
              .read<ProgressAnalyticsBloc>()
              .add(const ProgressAnalyticsLoadRequested(silent: true));
        },
        child: body,
      );
    }

    return TelemetryScaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Hola, $firstName', style: theme.textTheme.titleLarge),
            Text(
              switch (destinations[safeTabIndex].label) {
                'Entrenar' => 'Tu entrenamiento',
                'Progreso' => 'Tu progreso',
                _ => 'Tu resumen de hoy',
              },
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar métricas',
            onPressed: isRefreshing
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    context
                        .read<AuthBloc>()
                        .add(const AuthSummaryRefreshRequested());
                    if (hasIntakeBloc) {
                      context
                          .read<DailyIntakeBloc>()
                          .add(const DailyIntakeLoadRequested(silent: true));
                    }
                    if (hasActivitiesBloc) {
                      context
                          .read<DailyActivitiesBloc>()
                          .add(const DailyActivitiesLoadRequested(silent: true));
                    }
                    if (hasAnalyticsBloc) {
                      context
                          .read<ProgressAnalyticsBloc>()
                          .add(const ProgressAnalyticsLoadRequested(silent: true));
                    }
                    if (hasTrainingBloc) {
                      context
                          .read<TrainingBloc>()
                          .add(const TrainingLoadRequested(silent: true));
                    }
                    if (hasHealthSyncBloc) {
                      context
                          .read<HealthSyncBloc>()
                          .add(const HealthSyncLoadRequested());
                    }
                  },
            icon: isRefreshing
                ? const SizedBox(
                    width: AppIconSize.sm,
                    height: AppIconSize.sm,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: () {
              HapticFeedback.mediumImpact();
              context.read<AuthBloc>().add(const AuthSignOutRequested());
            },
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: body,
      bottomBar: destinations.length > 1
          ? NavigationBar(
              selectedIndex: safeTabIndex,
              backgroundColor: AppColors.surface,
              indicatorColor: AppColors.accentSoft,
              onDestinationSelected: onTabChanged,
              destinations: destinations,
            )
          : null,
    );
  }

  Widget _buildTodayBody(
    BuildContext context,
    DailyIntakeState intakeState,
    DailyActivitiesState activitiesState, {
    double spinningBurnedCalories = 0,
  }) {
    final intake = intakeState.summary;

    return MetabolicSummaryPage(
      user: user,
      summary: summary,
      isRefreshing: isRefreshing,
      weightLogBlocFactory: weightLogBlocFactory,
      consumedCalories: intake.totalCalories.round(),
      burnedCalories:
          activitiesState.summary.totalCaloriesBurned + spinningBurnedCalories,
      consumedProteinG: intake.totalProteinG.round(),
      consumedCarbsG: intake.totalCarbsG.round(),
      consumedFatsG: intake.totalFatsG.round(),
      onLogMeal: () => _openMealLogSheet(context),
      onLogWater: () => _openWaterLogSheet(context),
      onLogActivity: () => _openActivityLogSheet(context),
      onRefreshExtra: () async {
        if (hasIntakeBloc) {
          context
              .read<DailyIntakeBloc>()
              .add(const DailyIntakeLoadRequested(silent: true));
        }
        if (hasActivitiesBloc) {
          context
              .read<DailyActivitiesBloc>()
              .add(const DailyActivitiesLoadRequested(silent: true));
        }
        if (hasAnalyticsBloc) {
          context
              .read<ProgressAnalyticsBloc>()
              .add(const ProgressAnalyticsLoadRequested(silent: true));
        }
        if (hasTrainingBloc) {
          context
              .read<TrainingBloc>()
              .add(const TrainingLoadRequested(silent: true));
        }
        if (hasHealthSyncBloc) {
          context
              .read<HealthSyncBloc>()
              .add(const HealthSyncLoadRequested());
        }
      },
      hydrationSection: hasIntakeBloc
          ? HydrationCard(
              consumedMl: intake.hydrationTotalMl,
              targetMl: intake.hydrationTargetMl,
              isMutating: intakeState.isMutating,
              onQuickAdd: (ml) {
                context
                    .read<DailyIntakeBloc>()
                    .add(DailyIntakeHydrationAdded(ml));
              },
              onReminderSettingsTap: hasWaterReminderBloc
                  ? () => _openWaterReminderSheet(
                        context,
                        intake.hydrationTotalMl,
                        intake.hydrationTargetMl,
                      )
                  : null,
            )
          : null,
      wearableSection:
          hasHealthSyncBloc ? const HealthConnectSyncCard() : null,
      mealsSection: hasIntakeBloc
          ? DailyMealsSection(
              meals: intake.meals,
              isLoading: intakeState.isLoading,
              onDeleteMeal: (mealId) async {
                final completer = Completer<bool>();
                context.read<DailyIntakeBloc>().add(
                      DailyIntakeMealDeleted(
                        mealId,
                        resultCompleter: completer,
                      ),
                    );
                final deleted = await completer.future;
                if (deleted && hasAnalyticsBloc && context.mounted) {
                  context
                      .read<ProgressAnalyticsBloc>()
                      .add(const ProgressAnalyticsLoadRequested(silent: true));
                }
                return deleted;
              },
              onAddMealTap: () => _openMealLogSheet(context),
            )
          : null,
      activitiesSection: hasActivitiesBloc
          ? DailyActivitiesSection(
              activities: activitiesState.summary.activities,
              totalCaloriesBurned: activitiesState.summary.totalCaloriesBurned,
              isMutating: activitiesState.isMutating,
              onDeleteActivity: (activityId) async {
                final completer = Completer<bool>();
                context.read<DailyActivitiesBloc>().add(
                      DailyActivityDeleted(
                        activityId,
                        resultCompleter: completer,
                      ),
                    );
                final deleted = await completer.future;
                if (deleted && hasAnalyticsBloc && context.mounted) {
                  context
                      .read<ProgressAnalyticsBloc>()
                      .add(const ProgressAnalyticsLoadRequested(silent: true));
                }
                return deleted;
              },
            )
          : null,
    );
  }
}
