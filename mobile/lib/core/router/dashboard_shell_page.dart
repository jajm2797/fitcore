import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/injection_container.dart';
import '../network/cold_start_monitor.dart';
import '../theme/app_tokens.dart';
import '../theme/theme_mode_cubit.dart';
import '../utils/timezone_provider.dart';
import '../widgets/fitcore_widgets.dart';
import '../widgets/guided_tour_overlay.dart';
import '../widgets/speed_dial_fab.dart';

import '../../features/activities/presentation/bloc/daily_activities_bloc.dart';
import '../../features/activities/presentation/widgets/activity_log_bottom_sheet.dart';
import '../../features/activities/presentation/widgets/daily_activities_section.dart';
import '../../features/analytics/domain/services/progress_photo_local_store.dart';
import '../../features/analytics/presentation/bloc/progress_analytics_bloc.dart';
import '../../features/analytics/presentation/pages/progress_analytics_page.dart';
import '../../features/analytics/presentation/widgets/weekly_adherence_rings_strip.dart';
import '../../features/anthropometry/domain/entities/biometrics_entities.dart';
import '../../features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import '../../features/anthropometry/presentation/pages/metabolic_summary_page.dart';
import '../../features/anthropometry/presentation/widgets/edit_profile_goals_sheet.dart';
import '../../features/auth/domain/entities/auth_user.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/health/presentation/bloc/health_sync_bloc.dart';
import '../../features/health/presentation/widgets/health_connect_sync_card.dart';
import '../../features/hydration/presentation/bloc/water_reminder_bloc.dart';
import '../../features/hydration/presentation/widgets/water_reminder_bottom_sheet.dart';
import '../../features/nutrition/domain/repositories/food_catalog_repository.dart';
import '../../features/nutrition/domain/repositories/nutrition_repository.dart';
import '../../features/nutrition/domain/services/meal_photo_picker.dart';
import '../../features/nutrition/domain/services/voice_input_service.dart';
import '../../features/nutrition/presentation/bloc/barcode_lookup_cubit.dart';
import '../../features/nutrition/presentation/bloc/daily_intake_bloc.dart';
import '../../features/nutrition/presentation/bloc/food_catalog_bloc.dart';
import '../../features/nutrition/presentation/bloc/meal_entry_bloc.dart';
import '../../features/nutrition/presentation/bloc/meal_schedule_cubit.dart';
import '../../features/nutrition/presentation/bloc/recipes_cubit.dart';
import '../../features/nutrition/presentation/widgets/daily_meals_section.dart';
import '../../features/nutrition/presentation/widgets/hydration_card.dart';
import '../../features/nutrition/presentation/widgets/hydration_log_bottom_sheet.dart';
import '../../features/nutrition/presentation/widgets/meal_log_bottom_sheet.dart';
import '../../features/nutrition/presentation/widgets/meal_schedules_bottom_sheet.dart';
import '../../features/training/domain/services/rest_timer_notification_service.dart';
import '../../features/training/presentation/bloc/training_bloc.dart';
import '../../features/training/presentation/pages/training_page.dart';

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
    this.barcodeLookupCubitFactory,
    this.waterReminderBlocFactory,
    this.dailyActivitiesBlocFactory,
    this.progressAnalyticsBlocFactory,
    this.trainingBlocFactory,
    this.healthSyncBlocFactory,
    this.photoLocalStore,
    this.restTimerNotificationService,
    this.voiceInputService,
    this.foodCatalogRepository,
    this.nutritionRepository,
    this.timezoneProvider,
    this.mealScheduleCubitFactory,
    this.recipesCubitFactory,
    this.onUpdateProfileGoals,
    this.isRefreshing = false,
    this.nowOverride,
    this.enableAutoTour = true,
    this.coldStartListenable,
  });

  final AuthUser user;
  final BiometricSummary summary;
  final WeightLogBloc Function() weightLogBlocFactory;
  final DailyIntakeBloc Function()? dailyIntakeBlocFactory;
  final MealEntryBloc Function()? mealEntryBlocFactory;
  final MealPhotoPicker? mealPhotoPicker;
  final FoodCatalogBloc Function()? foodCatalogBlocFactory;
  final BarcodeLookupCubit Function()? barcodeLookupCubitFactory;
  final WaterReminderBloc Function()? waterReminderBlocFactory;
  final DailyActivitiesBloc Function()? dailyActivitiesBlocFactory;
  final ProgressAnalyticsBloc Function()? progressAnalyticsBlocFactory;
  final TrainingBloc Function()? trainingBlocFactory;
  final HealthSyncBloc Function()? healthSyncBlocFactory;
  final ProgressPhotoLocalStore? photoLocalStore;
  final RestTimerNotificationService? restTimerNotificationService;
  final VoiceInputService? voiceInputService;
  final FoodCatalogRepository? foodCatalogRepository;
  final NutritionRepository? nutritionRepository;
  final TimezoneProvider? timezoneProvider;
  final MealScheduleCubit Function()? mealScheduleCubitFactory;
  final RecipesCubit Function()? recipesCubitFactory;
  final UpdateProfileGoalsCallback? onUpdateProfileGoals;
  final bool isRefreshing;
  final DateTime? nowOverride;
  final bool enableAutoTour;
  final ValueListenable<bool>? coldStartListenable;

  @override
  State<DashboardShellPage> createState() => _DashboardShellPageState();
}

class _DashboardShellPageState extends State<DashboardShellPage> {
  static const String _tourCompletedPrefKey = 'fitcore_hoy_tour_completed_v1';

  int _selectedTab = 0;
  bool _showTour = false;
  bool _dismissedAdvisory = false;
  late DateTime _selectedDate = _normalizeDate(widget.nowOverride ?? DateTime.now());

  static DateTime _normalizeDate(DateTime d) => DateTime(d.year, d.month, d.day);

  final GlobalKey _weeklyRingsKey = GlobalKey();
  final GlobalKey _calorieCardKey = GlobalKey();
  final GlobalKey _quickActionsKey = GlobalKey();
  final GlobalKey _speedDialKey = GlobalKey();
  final GlobalKey _hydrationCardKey = GlobalKey();
  final GlobalKey _wearableCardKey = GlobalKey();
  final GlobalKey _trainTabKey = GlobalKey();
  final GlobalKey _progressTabKey = GlobalKey();
  final GlobalKey _profileButtonKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.enableAutoTour) {
      _maybeStartFirstVisitTour();
    }
  }

  Future<void> _maybeStartFirstVisitTour() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final completed = prefs.getBool(_tourCompletedPrefKey) ?? false;
      if (!completed && mounted && _selectedTab == 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() => _showTour = true);
          }
        });
      }
    } catch (_) {
      // Ignore SharedPreferences unavailability in isolated environments.
    }
  }

  Future<void> _finishTour() async {
    if (mounted) {
      setState(() => _showTour = false);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_tourCompletedPrefKey, true);
    } catch (_) {
      // Ignore persistence errors.
    }
  }

  void _replayTour() {
    setState(() {
      _selectedTab = 0;
      _showTour = true;
    });
  }

  List<GuidedTourStep> _buildTourSteps() => <GuidedTourStep>[
        GuidedTourStep(
          targetKey: _weeklyRingsKey,
          title: 'Racha y anillos semanales',
          description:
              'Toca cualquier día para consultar tu resumen y revisa tus anillos de adherencia.',
          icon: Icons.calendar_today_rounded,
        ),
        GuidedTourStep(
          targetKey: _calorieCardKey,
          title: 'Tu balance calórico',
          description:
              'Aquí ves tus calorías del día, tu déficit respecto al gasto y alertas para mantener el rumbo.',
          icon: Icons.local_fire_department_rounded,
        ),
        GuidedTourStep(
          targetKey: _speedDialKey,
          title: 'Acciones rápidas y menú flotante',
          description:
              'Registra comida (escáner, foto, voz, recetas o copiando otro día), agua, peso o actividad desde cualquier pestaña.',
          icon: Icons.bolt_rounded,
        ),
        GuidedTourStep(
          targetKey: _hydrationCardKey,
          title: 'Hidratación y horarios',
          description:
              'Suma agua con un toque y configura recordatorios de hidratación y horarios de comida.',
          icon: Icons.water_drop_rounded,
        ),
        GuidedTourStep(
          targetKey: _wearableCardKey,
          title: 'Reloj y anillo (Wearables)',
          description:
              'Conecta Android Health Connect para traer pasos, calorías activas, pulso y sueño.',
          icon: Icons.watch_rounded,
        ),
        GuidedTourStep(
          targetKey: _trainTabKey,
          title: 'Entrenar',
          description:
              'Registra tus rutinas y series con temporizador de descanso automático en segundo plano.',
          icon: Icons.fitness_center_rounded,
        ),
        GuidedTourStep(
          targetKey: _progressTabKey,
          title: 'Progreso, hitos y fotos privadas',
          description:
              'Revisa tu tendencia de 7 días, colecciona insignias y guarda fotos Antes/Después solo en tu teléfono.',
          icon: Icons.insights_rounded,
        ),
        GuidedTourStep(
          targetKey: _profileButtonKey,
          title: 'Tu perfil y metas',
          description:
              'Ajusta tus objetivos, horarios de comida o vuelve a ver este tutorial cuando quieras.',
          icon: Icons.person_rounded,
        ),
      ];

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

    final effectiveColdStart = widget.coldStartListenable ??
        (sl.isRegistered<ColdStartMonitor>()
            ? sl<ColdStartMonitor>().isWakingServer
            : null);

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
      barcodeLookupCubitFactory: widget.barcodeLookupCubitFactory,
      hasIntakeBloc: widget.dailyIntakeBlocFactory != null,
      hasWaterReminderBloc: widget.waterReminderBlocFactory != null,
      hasActivitiesBloc: widget.dailyActivitiesBlocFactory != null,
      hasAnalyticsBloc: widget.progressAnalyticsBlocFactory != null,
      hasTrainingBloc: widget.trainingBlocFactory != null,
      hasHealthSyncBloc: widget.healthSyncBlocFactory != null,
      onUpdateProfileGoals: widget.onUpdateProfileGoals,
      nowOverride: widget.nowOverride,
      weeklyRingsKey: _weeklyRingsKey,
      calorieCardKey: _calorieCardKey,
      quickActionsKey: _quickActionsKey,
      speedDialKey: _speedDialKey,
      hydrationCardKey: _hydrationCardKey,
      wearableCardKey: _wearableCardKey,
      trainTabKey: _trainTabKey,
      progressTabKey: _progressTabKey,
      profileButtonKey: _profileButtonKey,
      onReplayTour: _replayTour,
      dismissedAdvisory: _dismissedAdvisory,
      onDismissAdvisory: () => setState(() => _dismissedAdvisory = true),
      coldStartListenable: effectiveColdStart,
      photoLocalStore: widget.photoLocalStore,
      restTimerNotificationService: widget.restTimerNotificationService,
      voiceInputService: widget.voiceInputService,
      foodCatalogRepository: widget.foodCatalogRepository,
      nutritionRepository: widget.nutritionRepository,
      timezoneProvider: widget.timezoneProvider,
      mealScheduleCubitFactory: widget.mealScheduleCubitFactory,
      recipesCubitFactory: widget.recipesCubitFactory,
      selectedDate: _selectedDate,
      onDateSelected: (date) => setState(() => _selectedDate = _normalizeDate(date)),
    );

    final content = _showTour
        ? Stack(
            children: [
              shell,
              GuidedTourOverlay(
                steps: _buildTourSteps(),
                onFinish: _finishTour,
              ),
            ],
          )
        : shell;

    if (providers.isEmpty) {
      return content;
    }

    return MultiBlocProvider(
      providers: providers,
      child: content,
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
    this.barcodeLookupCubitFactory,
    required this.hasIntakeBloc,
    required this.hasWaterReminderBloc,
    required this.hasActivitiesBloc,
    required this.hasAnalyticsBloc,
    required this.hasTrainingBloc,
    required this.hasHealthSyncBloc,
    this.onUpdateProfileGoals,
    this.nowOverride,
    this.weeklyRingsKey,
    this.calorieCardKey,
    this.quickActionsKey,
    this.speedDialKey,
    this.hydrationCardKey,
    this.wearableCardKey,
    this.trainTabKey,
    this.progressTabKey,
    this.profileButtonKey,
    this.onReplayTour,
    this.dismissedAdvisory = false,
    this.onDismissAdvisory,
    this.coldStartListenable,
    this.photoLocalStore,
    this.restTimerNotificationService,
    this.voiceInputService,
    this.foodCatalogRepository,
    this.nutritionRepository,
    this.timezoneProvider,
    this.mealScheduleCubitFactory,
    this.recipesCubitFactory,
    required this.selectedDate,
    required this.onDateSelected,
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
  final BarcodeLookupCubit Function()? barcodeLookupCubitFactory;
  final bool hasIntakeBloc;
  final bool hasWaterReminderBloc;
  final bool hasActivitiesBloc;
  final bool hasAnalyticsBloc;
  final bool hasTrainingBloc;
  final bool hasHealthSyncBloc;
  final UpdateProfileGoalsCallback? onUpdateProfileGoals;
  final DateTime? nowOverride;
  final GlobalKey? weeklyRingsKey;
  final GlobalKey? calorieCardKey;
  final GlobalKey? quickActionsKey;
  final GlobalKey? speedDialKey;
  final GlobalKey? hydrationCardKey;
  final GlobalKey? wearableCardKey;
  final GlobalKey? trainTabKey;
  final GlobalKey? progressTabKey;
  final GlobalKey? profileButtonKey;
  final VoidCallback? onReplayTour;
  final bool dismissedAdvisory;
  final VoidCallback? onDismissAdvisory;
  final ValueListenable<bool>? coldStartListenable;
  final ProgressPhotoLocalStore? photoLocalStore;
  final RestTimerNotificationService? restTimerNotificationService;
  final VoiceInputService? voiceInputService;
  final FoodCatalogRepository? foodCatalogRepository;
  final NutritionRepository? nutritionRepository;
  final TimezoneProvider? timezoneProvider;
  final MealScheduleCubit Function()? mealScheduleCubitFactory;
  final RecipesCubit Function()? recipesCubitFactory;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateSelected;

  static String _formatDateParam(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  static String buildSpanishGreeting(String firstName, DateTime now) {
    final hour = now.hour;
    final String salutation;
    if (hour >= 5 && hour < 12) {
      salutation = 'Buenos días';
    } else if (hour >= 12 && hour < 19) {
      salutation = 'Buenas tardes';
    } else {
      salutation = 'Buenas noches';
    }
    return '$salutation, $firstName';
  }

  static String formatSpanishLocalDate(DateTime now) {
    const weekdays = <String>[
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    const months = <String>[
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    final dayName = weekdays[(now.weekday - 1).clamp(0, 6)];
    final monthName = months[(now.month - 1).clamp(0, 11)];
    return '$dayName, ${now.day} $monthName';
  }

  Future<void> _openProfileAndAppearanceSheet(BuildContext context) async {
    HapticFeedback.lightImpact();
    ThemeModeCubit? themeCubit;
    try {
      themeCubit = context.read<ThemeModeCubit>();
    } catch (_) {
      themeCubit = null;
    }
    final authBloc = context.read<AuthBloc>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        Widget buildSheetBody(BuildContext reactiveCtx, ThemeMode? activeMode) {
          final palette = reactiveCtx.palette;
          final theme = Theme.of(reactiveCtx);
          return Material(
            key: const ValueKey<String>('profile_appearance_sheet_surface'),
            color: palette.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadii.card),
            ),
            clipBehavior: Clip.antiAlias,
            child: FitCoreBottomSheetContainer(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        FitCoreUserAvatar(
                          fullName: user.fullName,
                          avatarUrl: user.avatarUrl,
                          size: AppSpacing.minTouchTarget,
                          textStyle: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Perfil y apariencia',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: palette.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                user.fullName.isNotEmpty
                                    ? user.fullName
                                    : user.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: palette.border, height: 1),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Apariencia',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (themeCubit != null && activeMode != null)
                      SegmentedButton<ThemeMode>(
                        style: SegmentedButton.styleFrom(
                          backgroundColor: palette.surfaceElevated,
                          foregroundColor: palette.textPrimary,
                          selectedBackgroundColor: palette.accentSoft,
                          selectedForegroundColor: palette.accent,
                          side: BorderSide(color: palette.border),
                        ),
                        segments: const <ButtonSegment<ThemeMode>>[
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.system,
                            label: Text('Sistema'),
                            icon: Icon(Icons.brightness_auto_rounded),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.dark,
                            label: Text('Oscuro'),
                            icon: Icon(Icons.dark_mode_rounded),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.light,
                            label: Text('Claro'),
                            icon: Icon(Icons.light_mode_rounded),
                          ),
                        ],
                        selected: <ThemeMode>{activeMode},
                        onSelectionChanged: (selection) {
                          HapticFeedback.selectionClick();
                          themeCubit?.setThemeMode(selection.first);
                        },
                      ),
                    const SizedBox(height: AppSpacing.lg),
                    if (mealScheduleCubitFactory != null) ...[
                      FilledButton.tonalIcon(
                        key: const ValueKey<String>(
                          'profile_sheet_meal_schedules_button',
                        ),
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          Navigator.of(sheetCtx).pop();
                          _openMealSchedulesSheet(context);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.surfaceElevated,
                          foregroundColor: palette.textPrimary,
                          side: BorderSide(color: palette.border),
                        ),
                        icon: const Icon(Icons.schedule_rounded),
                        label: const Text('Horarios de comida'),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    if (onUpdateProfileGoals != null) ...[
                      FilledButton.tonalIcon(
                        key: const ValueKey<String>(
                          'profile_sheet_edit_goals_button',
                        ),
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          Navigator.of(sheetCtx).pop();
                          _openEditProfileGoalsSheet(context);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.surfaceElevated,
                          foregroundColor: palette.textPrimary,
                          side: BorderSide(color: palette.border),
                        ),
                        icon: const Icon(Icons.tune_rounded),
                        label: const Text('Editar metas y perfil'),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    if (onReplayTour != null) ...[
                      FilledButton.tonalIcon(
                        key: const ValueKey<String>('profile_sheet_tour_button'),
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          Navigator.of(sheetCtx).pop();
                          onReplayTour!();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.surfaceElevated,
                          foregroundColor: palette.textPrimary,
                          side: BorderSide(color: palette.border),
                        ),
                        icon: const Icon(Icons.help_outline_rounded),
                        label: const Text('Ver tutorial'),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    OutlinedButton.icon(
                      key: const ValueKey<String>('profile_sheet_logout_button'),
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        Navigator.of(sheetCtx).pop();
                        authBloc.add(const AuthSignOutRequested());
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.danger,
                        side: BorderSide(
                          color: palette.danger.withValues(alpha: 0.5),
                        ),
                      ),
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Cerrar sesión'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (themeCubit == null) {
          return buildSheetBody(sheetCtx, null);
        }
        return BlocProvider<ThemeModeCubit>.value(
          value: themeCubit,
          child: BlocBuilder<ThemeModeCubit, ThemeMode>(
            builder: (reactiveCtx, activeMode) =>
                buildSheetBody(reactiveCtx, activeMode),
          ),
        );
      },
    );
  }

  Future<void> _openMealSchedulesSheet(BuildContext context) async {
    final factory = mealScheduleCubitFactory;
    if (factory == null) return;
    HapticFeedback.lightImpact();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider<MealScheduleCubit>(
        create: (_) => factory()..loadSchedules(),
        child: const MealSchedulesBottomSheet(),
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Horarios de comida actualizados'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _openEditProfileGoalsSheet(BuildContext context) async {
    final onSave = onUpdateProfileGoals;
    if (onSave == null) return;
    final authBloc = context.read<AuthBloc>();
    final updated = await showModalBottomSheet<BiometricSummary>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EditProfileGoalsSheet(
        currentSummary: summary,
        onSave: onSave,
      ),
    );

    if (updated != null && context.mounted) {
      authBloc.add(AuthOnboardingCompleted(updated));
      if (hasIntakeBloc) {
        context.read<DailyIntakeBloc>()
          ..add(DailyIntakeCacheInvalidated(date: _formatDateParam(selectedDate)))
          ..add(const DailyIntakeLoadRequested(silent: true, forceRefresh: true));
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
      if (hasHealthSyncBloc) {
        context.read<HealthSyncBloc>().add(const HealthSyncLoadRequested());
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Metas y perfil actualizados'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _openMealLogSheet(BuildContext context) async {
    final factory = mealEntryBlocFactory;
    final picker = mealPhotoPicker;
    if (factory == null || picker == null) return;
    HapticFeedback.lightImpact();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.card),
        ),
      ),
      builder: (_) {
        final mealProvider = BlocProvider<MealEntryBloc>(
          create: (_) => factory(),
          child: MealLogBottomSheet(
            photoPicker: picker,
            barcodeLookupCubitFactory: barcodeLookupCubitFactory,
            voiceInputService: voiceInputService,
            foodCatalogRepository: foodCatalogRepository,
            recipesCubitFactory: recipesCubitFactory,
            nutritionRepository: nutritionRepository,
            timezoneProvider: timezoneProvider,
            targetDate: selectedDate,
          ),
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
        context.read<DailyIntakeBloc>()
          ..add(DailyIntakeCacheInvalidated(date: _formatDateParam(selectedDate)))
          ..add(const DailyIntakeLoadRequested(silent: true, forceRefresh: true));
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
      backgroundColor: context.palette.surface,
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
      backgroundColor: context.palette.surface,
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
      backgroundColor: context.palette.surface,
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
      NavigationDestination(
        icon: const Icon(Icons.today_outlined),
        selectedIcon: Icon(Icons.today_rounded, color: context.palette.accent),
        label: 'Hoy',
      ),
    ];

    if (hasTrainingBloc) {
      pages.add(
        TrainingPage(
          userWeightKg: summary.latestWeight.weightKg,
          restTimerNotificationService: restTimerNotificationService,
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
        NavigationDestination(
          key: trainTabKey,
          icon: const Icon(Icons.fitness_center_outlined),
          selectedIcon: Icon(
            Icons.fitness_center_rounded,
            color: context.palette.accent,
          ),
          label: 'Entrenar',
        ),
      );
    }

    if (hasAnalyticsBloc) {
      pages.add(ProgressAnalyticsPage(photoLocalStore: photoLocalStore));
      destinations.add(
        NavigationDestination(
          key: progressTabKey,
          icon: const Icon(Icons.insights_outlined),
          selectedIcon: Icon(
            Icons.insights_rounded,
            color: context.palette.accent,
          ),
          label: 'Progreso',
        ),
      );
    }

    final safeTabIndex = selectedTab.clamp(0, pages.length - 1);
    Widget body = pages.length > 1
        ? IndexedStack(index: safeTabIndex, children: pages)
        : todayBody;

    if (hasIntakeBloc) {
      body = BlocListener<AuthBloc, AuthState>(
        listener: (context, authState) {
          if (authState is AuthUnauthenticated) {
            context
                .read<DailyIntakeBloc>()
                .add(const DailyIntakeCacheCleared());
          }
        },
        child: body,
      );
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

    final palette = context.palette;
    final nowLocal = nowOverride ?? DateTime.now();
    final isHoyTab = destinations[safeTabIndex].label == 'Hoy';
    final intakeSummary =
        hasIntakeBloc ? context.watch<DailyIntakeBloc>().state.summary : null;
    final analyticsReport = hasAnalyticsBloc
        ? context.watch<ProgressAnalyticsBloc>().state.weeklyAdherence
        : null;
    final hasActivityToday = intakeSummary != null &&
        (intakeSummary.meals.isNotEmpty || intakeSummary.hydrationTotalMl > 0);
    final streakDays = (analyticsReport?.streakDays ?? 0) > 0
        ? analyticsReport!.streakDays
        : (hasActivityToday ? 1 : 0);
    final hydrationMet = intakeSummary != null &&
        intakeSummary.hydrationTargetMl > 0 &&
        intakeSummary.hydrationTotalMl >= intakeSummary.hydrationTargetMl;
    final greetingText = buildSpanishGreeting(firstName, nowLocal);
    final dateText = formatSpanishLocalDate(nowLocal);

    ThemeModeCubit? themeCubit;
    try {
      themeCubit = context.read<ThemeModeCubit>();
    } catch (_) {
      themeCubit = null;
    }

    return TelemetryScaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        titleSpacing: AppSpacing.md,
        title: Row(
          children: [
            Container(
              key: profileButtonKey,
              child: Semantics(
                button: true,
                label: 'Abrir perfil y apariencia',
                child: InkWell(
                  key: const ValueKey<String>('profile_avatar_button'),
                  onTap: () => _openProfileAndAppearanceSheet(context),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    child: Center(
                      child: FitCoreUserAvatar(
                        fullName: user.fullName,
                        avatarUrl: user.avatarUrl,
                        size: AppSpacing.iconBoxMd,
                        textStyle: theme.textTheme.labelLarge,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    greetingText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          switch (destinations[safeTabIndex].label) {
                            'Entrenar' => 'Tu entrenamiento',
                            'Progreso' => 'Tu progreso',
                            _ => dateText,
                          },
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                      if (isHoyTab && streakDays > 0) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Container(
                          key: const ValueKey<String>('daily_streak_chip'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: AppSpacing.hairline,
                          ),
                          decoration: BoxDecoration(
                            color: palette.accentSoft,
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.local_fire_department_rounded,
                                size: AppIconSize.xs,
                                color: palette.accent,
                              ),
                              const SizedBox(width: AppSpacing.hairline),
                              Text(
                                'Racha: $streakDays ${streakDays == 1 ? 'día' : 'días'}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: palette.accent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (isHoyTab && hydrationMet) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: palette.secondarySoft,
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                          ),
                          child: Text(
                            'Meta de agua',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: palette.secondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (themeCubit != null)
            IconButton(
              tooltip: 'Cambiar apariencia',
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                themeCubit!.toggleLightDark(
                  MediaQuery.platformBrightnessOf(context),
                );
              },
              icon: Icon(
                theme.brightness == Brightness.dark
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded,
              ),
            ),
          IconButton(
            tooltip: 'Actualizar métricas',
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            onPressed: isRefreshing
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    context
                        .read<AuthBloc>()
                        .add(const AuthSummaryRefreshRequested());
                    if (hasIntakeBloc) {
                      context.read<DailyIntakeBloc>().add(
                            const DailyIntakeLoadRequested(
                              silent: true,
                              forceRefresh: true,
                            ),
                          );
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
        ],
      ),
      body: body,
      bottomBar: destinations.length > 1
          ? NavigationBar(
              selectedIndex: safeTabIndex,
              backgroundColor: palette.surface,
              indicatorColor: palette.accentSoft,
              onDestinationSelected: onTabChanged,
              destinations: destinations,
            )
          : null,
      floatingActionButton: SpeedDialFab(
        key: speedDialKey,
        actions: [
          SpeedDialAction(
            key: const ValueKey<String>('speed_dial_action_meal'),
            label: 'Registrar comida',
            icon: Icons.restaurant_rounded,
            accentColor: palette.accent,
            onTap: () => _openMealLogSheet(context),
          ),
          SpeedDialAction(
            key: const ValueKey<String>('speed_dial_action_water'),
            label: 'Registrar agua',
            icon: Icons.water_drop_rounded,
            accentColor: palette.hydration,
            onTap: () => _openWaterLogSheet(context),
          ),
          SpeedDialAction(
            key: const ValueKey<String>('speed_dial_action_weight'),
            label: 'Registrar peso',
            icon: Icons.monitor_weight_rounded,
            accentColor: palette.secondary,
            onTap: () => MetabolicSummaryPage.showWeightLogSheet(
              context,
              weightLogBlocFactory: weightLogBlocFactory,
              initialWeightKg: summary.latestWeight.weightKg,
            ),
          ),
          SpeedDialAction(
            key: const ValueKey<String>('speed_dial_action_activity'),
            label: 'Registrar actividad',
            icon: Icons.directions_run_rounded,
            accentColor: palette.warning,
            onTap: () => _openActivityLogSheet(context),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayBody(
    BuildContext context,
    DailyIntakeState intakeState,
    DailyActivitiesState activitiesState, {
    double spinningBurnedCalories = 0,
  }) {
    final intake = intakeState.summary;
    final analyticsState = hasAnalyticsBloc
        ? context.watch<ProgressAnalyticsBloc>().state
        : null;
    final advisory =
        (!dismissedAdvisory) ? analyticsState?.weeklyAdherence?.calorieAdvisory : null;
    final calendarDays = analyticsState?.calendar?.days ?? const [];

    String formatDateParam(DateTime d) {
      final m = d.month.toString().padLeft(2, '0');
      final day = d.day.toString().padLeft(2, '0');
      return '${d.year}-$m-$day';
    }

    return MetabolicSummaryPage(
      user: user,
      summary: summary,
      isRefreshing: isRefreshing,
      isSwitchingDay: intakeState.isSwitchingDay,
      weightLogBlocFactory: weightLogBlocFactory,
      consumedCalories: intake.totalCalories.round(),
      burnedCalories:
          activitiesState.summary.totalCaloriesBurned + spinningBurnedCalories,
      consumedProteinG: intake.totalProteinG.round(),
      consumedCarbsG: intake.totalCarbsG.round(),
      consumedFatsG: intake.totalFatsG.round(),
      calorieCardKey: calorieCardKey,
      quickActionsKey: quickActionsKey,
      hydrationCardKey: hydrationCardKey,
      wearableCardKey: wearableCardKey,
      calorieAdvisory: advisory,
      weeklyRingsStrip: KeyedSubtree(
        key: weeklyRingsKey,
        child: WeeklyAdherenceRingsStrip(
          selectedDate: selectedDate,
          days: calendarDays,
          todayOverride: nowOverride,
          onDaySelected: (date) {
            onDateSelected(date);
            if (hasIntakeBloc) {
              context.read<DailyIntakeBloc>().add(
                    DailyIntakeLoadRequested(date: formatDateParam(date)),
                  );
            }
          },
        ),
      ),
      onReviewAdvisory: onUpdateProfileGoals != null
          ? () => _openEditProfileGoalsSheet(context)
          : null,
      onDismissAdvisory: onDismissAdvisory,
      coldStartBanner: coldStartListenable == null
          ? null
          : ValueListenableBuilder<bool>(
              valueListenable: coldStartListenable!,
              builder: (_, waking, _) => ColdStartStatusBanner(visible: waking),
            ),
      onLogMeal: () => _openMealLogSheet(context),
      onLogWater: () => _openWaterLogSheet(context),
      onLogActivity: () => _openActivityLogSheet(context),
      onRefreshExtra: () async {
        if (hasIntakeBloc) {
          context.read<DailyIntakeBloc>().add(
                const DailyIntakeLoadRequested(
                  silent: true,
                  forceRefresh: true,
                ),
              );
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
