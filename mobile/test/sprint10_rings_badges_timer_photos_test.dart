import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:fitcore_mobile/core/theme/app_theme.dart';
import 'package:fitcore_mobile/features/analytics/domain/entities/analytics_entities.dart';
import 'package:fitcore_mobile/features/analytics/domain/services/progress_photo_local_store.dart';
import 'package:fitcore_mobile/features/analytics/presentation/pages/milestones_page.dart';
import 'package:fitcore_mobile/features/analytics/presentation/widgets/progress_photos_section.dart';
import 'package:fitcore_mobile/features/analytics/presentation/widgets/weekly_adherence_rings_strip.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/entities/biometrics_entities.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/entities/metabolic_preview_calculator.dart';
import 'package:fitcore_mobile/features/training/domain/services/rest_timer_notification_service.dart';
import 'package:fitcore_mobile/features/training/presentation/widgets/rest_countdown_banner.dart';

class _FakeRestNotificationService implements RestTimerNotificationService {
  int scheduledCount = 0;
  int cancelledCount = 0;
  Duration? lastScheduledDuration;

  @override
  Future<void> scheduleRestComplete(Duration remaining) async {
    scheduledCount++;
    lastScheduledDuration = remaining;
  }

  @override
  Future<void> cancelRestComplete() async {
    cancelledCount++;
  }
}

class _FakeLocalPhotoStore implements ProgressPhotoLocalStore {
  @override
  Future<String?> captureAndSave({required bool fromCamera}) async =>
      'progress_test.jpg';

  @override
  Future<void> deleteLocalFile(String fileName) async {}

  @override
  Future<File?> resolveLocalFile(String fileName) async => null;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'WeeklyAdherenceRingsStrip renders days, handles day tap, and opens legend modal',
      (tester) async {
    DateTime? tappedDate;
    final today = DateTime(2026, 12, 17);
    final days = [
      const CalendarDaySummary(
        date: '2026-12-14',
        caloriesConsumed: 1950,
        caloriesTarget: 2000,
        waterMl: 2000,
        mealCount: 3,
        status: CalendarDayStatus.onTarget,
      ),
      const CalendarDaySummary(
        date: '2026-12-15',
        caloriesConsumed: 2150,
        caloriesTarget: 2000,
        waterMl: 2000,
        mealCount: 3,
        status: CalendarDayStatus.slightlyOver,
      ),
      const CalendarDaySummary(
        date: '2026-12-16',
        caloriesConsumed: 2300,
        caloriesTarget: 2000,
        waterMl: 1500,
        mealCount: 4,
        status: CalendarDayStatus.overTarget,
      ),
      const CalendarDaySummary(
        date: '2026-12-17',
        caloriesConsumed: 0,
        caloriesTarget: 2000,
        waterMl: 0,
        mealCount: 0,
        status: CalendarDayStatus.empty,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: WeeklyAdherenceRingsStrip(
            selectedDate: today,
            todayOverride: today,
            days: days,
            onDaySelected: (d) => tappedDate = d,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('weekly_rings_strip')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('ring_day_2026-12-15')));
    expect(tappedDate, DateTime(2026, 12, 15));

    await tester.tap(find.byKey(const ValueKey<String>('rings_legend_button')));
    await tester.pumpAndSettle();

    expect(find.text('Colores de los Anillos Explicados'), findsOneWidget);
    expect(find.text('Verde — En meta'), findsOneWidget);
    expect(find.text('Amarillo — Ligeramente arriba'), findsOneWidget);
    expect(find.text('Rojo — Excedido'), findsOneWidget);
    expect(find.text('Punteado — Sin registros'), findsOneWidget);
  });

  testWidgets('MilestonesSummaryRow navigates to MilestonesPage Hitos screen',
      (tester) async {
    const report = MilestonesReport(
      currentStreak: 6,
      longestStreak: 12,
      unlockedCount: 2,
      totalCount: 4,
      weekDays: [true, true, true, true, true, true, false],
      badges: [
        MilestoneBadge(
          id: 'streak_3',
          title: 'Racha de 3 días',
          description: 'Registra 3 días seguidos.',
          category: 'streak',
          target: 3,
          progress: 3,
          unlocked: true,
        ),
        MilestoneBadge(
          id: 'streak_7',
          title: 'Racha de 7 días',
          description: 'Registra 7 días seguidos.',
          category: 'streak',
          target: 7,
          progress: 6,
          unlocked: false,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Builder(
            builder: (context) => MilestonesSummaryRow(
              report: report,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const MilestonesPage(report: report),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Días de racha'), findsOneWidget);
    expect(find.text('Insignias ganadas'), findsOneWidget);
    expect(find.text('2 / 4'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('streak_summary_card')));
    await tester.pumpAndSettle();

    expect(find.text('Hitos'), findsOneWidget);
    expect(find.text('2/4 Insignias'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('badge_card_streak_3')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('badge_card_streak_7')), findsOneWidget);
  });

  testWidgets(
      'RestCountdownBanner supports +30s, skip, and schedules/cancels background notification',
      (tester) async {
    final notifier = _FakeRestNotificationService();
    var dismissed = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: RestCountdownBanner(
            initialSeconds: 60,
            notificationService: notifier,
            onDismiss: () => dismissed = true,
          ),
        ),
      ),
    );

    expect(find.text('01:00'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('rest_add_30_button')));
    await tester.pump();
    expect(find.text('01:30'), findsOneWidget);

    // Simulate app going to background -> notification scheduled.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(notifier.scheduledCount, 1);

    // Simulate app resuming -> notification cancelled.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(notifier.cancelledCount, greaterThanOrEqualTo(2));

    await tester.tap(find.byKey(const ValueKey<String>('rest_skip_button')));
    expect(dismissed, isTrue);
  });

  testWidgets(
      'ProgressPhotosSection hides Antes / Después across mismatched categories and compares same category chronologically',
      (tester) async {
    final sameDayAcrossCategories = [
      ProgressPhoto(
        id: 'p-front',
        userId: 'u-1',
        fileName: 'front.jpg',
        category: ProgressPhotoCategory.front,
        weightKgSnapshot: 75.0,
        takenAt: DateTime.utc(2026, 12, 17, 10),
        createdAt: DateTime.utc(2026, 12, 17, 10),
      ),
      ProgressPhoto(
        id: 'p-side',
        userId: 'u-1',
        fileName: 'side.jpg',
        category: ProgressPhotoCategory.side,
        weightKgSnapshot: 75.0,
        takenAt: DateTime.utc(2026, 12, 17, 10),
        createdAt: DateTime.utc(2026, 12, 17, 10),
      ),
      ProgressPhoto(
        id: 'p-back',
        userId: 'u-1',
        fileName: 'back.jpg',
        category: ProgressPhotoCategory.back,
        weightKgSnapshot: 75.0,
        takenAt: DateTime.utc(2026, 12, 17, 10),
        createdAt: DateTime.utc(2026, 12, 17, 10),
      ),
    ];

    String? capturedFile;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProgressPhotosSection(
              photos: sameDayAcrossCategories,
              localStore: _FakeLocalPhotoStore(),
              onPhotoCaptured: (name, _) => capturedFile = name,
              onPhotoDeleted: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Tus fotos se guardan únicamente en este dispositivo'),
      findsOneWidget,
    );
    // Only 1 front photo -> must NOT render a mismatched Antes / Después pair.
    expect(find.text('Antes / Después'), findsNothing);
    expect(
      find.text(
        'Sube al menos 2 fotos de esta vista en diferentes fechas para ver tu comparativa Antes / Después.',
      ),
      findsOneWidget,
    );

    // 2 front photos on different dates -> must render Antes (older) vs Después (newer).
    final twoFrontPhotos = [
      ProgressPhoto(
        id: 'p-2',
        userId: 'u-1',
        fileName: 'after.jpg',
        category: ProgressPhotoCategory.front,
        weightKgSnapshot: 73.5,
        takenAt: DateTime.utc(2026, 12, 17, 12),
        createdAt: DateTime.utc(2026, 12, 17, 12),
      ),
      ProgressPhoto(
        id: 'p-1',
        userId: 'u-1',
        fileName: 'before.jpg',
        category: ProgressPhotoCategory.front,
        weightKgSnapshot: 76.0,
        takenAt: DateTime.utc(2026, 11, 17, 12),
        createdAt: DateTime.utc(2026, 11, 17, 12),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProgressPhotosSection(
              photos: twoFrontPhotos,
              localStore: _FakeLocalPhotoStore(),
              onPhotoCaptured: (name, _) => capturedFile = name,
              onPhotoDeleted: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Antes / Después'), findsOneWidget);
    expect(find.text('Antes · 17/11/2026'), findsOneWidget);
    expect(find.text('Después · 17/12/2026'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('progress_photo_camera_btn')));
    expect(capturedFile, 'progress_test.jpg');
  });

  testWidgets(
      'WeeklyAdherenceRingsStrip defaults scroll to latest days ending on today and supports age 13 (2013)',
      (tester) async {
    expect(
      MetabolicPreviewCalculator.computeAge(
        DateTime(2013, 6, 1),
        referenceDate: DateTime(2026, 12, 18),
      ),
      13,
    );

    final today = DateTime(2026, 12, 18);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: WeeklyAdherenceRingsStrip(
              selectedDate: today,
              todayOverride: today,
              onDaySelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final todayFinder = find.byKey(const ValueKey<String>('ring_day_2026-12-18'));
    final oldestFinder = find.byKey(const ValueKey<String>('ring_day_2026-12-05'));
    expect(todayFinder, findsOneWidget);

    final todayRect = tester.getRect(todayFinder);
    final stripRect = tester.getRect(
      find.byKey(const ValueKey<String>('weekly_rings_strip')),
    );
    // Today's ring should be visible inside the strip on the right edge, while 13 days ago is scrolled off to the left.
    expect(todayRect.right, lessThanOrEqualTo(stripRect.right));
    expect(tester.getRect(oldestFinder).left, lessThan(stripRect.left));
  });

  test('BiometricBounds.isValidBirthDate accepts 2013 (>= 13y) and rejects < 13y', () {
    final ref = DateTime(2026, 12, 18);
    expect(
      BiometricBounds.isValidBirthDate(DateTime(2013, 6, 1), referenceDate: ref),
      isTrue,
    );
    expect(
      BiometricBounds.isValidBirthDate(DateTime(2013, 12, 18), referenceDate: ref),
      isTrue,
    );
    expect(
      BiometricBounds.isValidBirthDate(DateTime(2014, 1, 1), referenceDate: ref),
      isFalse,
    );
    expect(
      BiometricBounds.isValidBirthDate(DateTime(2013, 12, 19), referenceDate: ref),
      isFalse,
    );
  });
}
