import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitcore_mobile/core/theme/app_theme.dart';
import 'package:fitcore_mobile/features/analytics/domain/entities/analytics_entities.dart';
import 'package:fitcore_mobile/features/analytics/presentation/widgets/weekly_adherence_section.dart';

void main() {
  group('WeeklyAdherenceSection', () {
    testWidgets('renders adherence percentages and plateau alert when triggered', (
      tester,
    ) async {
      const report = WeeklyAdherenceReport(
        timezone: 'America/Caracas',
        startDate: '2026-12-08',
        endDate: '2026-12-14',
        calorieAdherencePct: 88.5,
        hydrationAdherencePct: 92.0,
        trainingSessionsCompleted: 3,
        trainingSessionsPlanned: 4,
        trainingAdherencePct: 75.0,
        wearableSummary: WearableWeeklySummary(
          daysSynced: 5,
          avgSteps: 9100,
          avgActiveCalories: 420,
          avgHeartRate: 68,
          avgSleepMinutes: 430,
        ),
        plateau: PlateauAlert(
          triggered: true,
          status: 'plateau',
          weightDeltaKg: -0.05,
          recentAvgWeightKg: 79.95,
          priorAvgWeightKg: 80.0,
          calorieAdherencePct: 88.5,
          messageKey: 'plateau_detected',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: WeeklyAdherenceSection(report: report),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Resumen semanal y adherencia'), findsOneWidget);
      expect(find.text('Alerta de estancamiento'), findsOneWidget);
      expect(find.text('89%'), findsOneWidget);
      expect(find.text('92%'), findsOneWidget);
      expect(find.text('75%'), findsOneWidget);
      expect(find.text('9100'), findsOneWidget);
    });

    testWidgets('hides plateau alert when not triggered', (tester) async {
      const report = WeeklyAdherenceReport(
        timezone: 'UTC',
        startDate: '2026-12-08',
        endDate: '2026-12-14',
        calorieAdherencePct: 60.0,
        hydrationAdherencePct: 80.0,
        trainingSessionsCompleted: 2,
        trainingSessionsPlanned: 4,
        trainingAdherencePct: 50.0,
        wearableSummary: WearableWeeklySummary.empty(),
        plateau: PlateauAlert.none(),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: WeeklyAdherenceSection(report: report),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Resumen semanal y adherencia'), findsOneWidget);
      expect(find.text('Alerta de estancamiento'), findsNothing);
    });
  });
}
