import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/entities/analytics_entities.dart';
import '../../domain/services/progress_photo_local_store.dart';
import '../bloc/progress_analytics_bloc.dart';
import '../widgets/progress_photos_section.dart';
import '../widgets/weekly_adherence_section.dart';
import 'milestones_page.dart';

/// Progress analytics view with range selectors, weight trend line chart
/// (with 7-day moving average), milestones, private local photos, and calorie adherence.
class ProgressAnalyticsPage extends StatelessWidget {
  const ProgressAnalyticsPage({
    super.key,
    this.photoLocalStore,
  });

  final ProgressPhotoLocalStore? photoLocalStore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<ProgressAnalyticsBloc, ProgressAnalyticsState>(
      builder: (context, state) {
        return RefreshIndicator(
          color: context.palette.accent,
          backgroundColor: context.palette.surfaceElevated,
          onRefresh: () async {
            final completer = Completer<void>();
            context.read<ProgressAnalyticsBloc>().add(
                  ProgressAnalyticsLoadRequested(
                    silent: true,
                    completer: completer,
                  ),
                );
            await completer.future;
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: [
              _RangeSelectorBar(
                selected: state.selectedRange,
                isLoading: state.isLoading,
                onSelected: (range) {
                  HapticFeedback.selectionClick();
                  context
                      .read<ProgressAnalyticsBloc>()
                      .add(ProgressAnalyticsLoadRequested(range: range));
                },
              ),
              const SizedBox(height: AppSpacing.md),
              if (state.errorMessage != null && state.errorMessage!.isNotEmpty)
                _AnalyticsErrorBanner(
                  message: state.errorMessage!,
                  onRetry: () {
                    context
                        .read<ProgressAnalyticsBloc>()
                        .add(const ProgressAnalyticsLoadRequested());
                  },
                ),
              if (state.isLoading && state.analytics.calorieSeries.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                  child: Center(
                    child: CircularProgressIndicator(color: context.palette.accent),
                  ),
                )
              else ...[
                if (state.milestones != null) ...[
                  MilestonesSummaryRow(
                    report: state.milestones!,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              MilestonesPage(report: state.milestones!),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (state.weeklyAdherence != null) ...[
                  WeeklyAdherenceSection(report: state.weeklyAdherence!),
                  const SizedBox(height: AppSpacing.md),
                ],
                _WeightTrendCard(
                  points: state.analytics.weightTrend,
                  rangeLabel: state.selectedRange.label,
                ),
                const SizedBox(height: AppSpacing.md),
                _CalorieAdherenceCard(
                  series: state.analytics.calorieSeries,
                  rangeLabel: state.selectedRange.label,
                ),
                const SizedBox(height: AppSpacing.md),
                ProgressPhotosSection(
                  photos: state.progressPhotos,
                  localStore: photoLocalStore,
                  currentWeightKg: state.analytics.weightTrend.isNotEmpty
                      ? state.analytics.weightTrend.last.weightKg
                      : null,
                  onPhotoCaptured: (fileName, category) {
                    context.read<ProgressAnalyticsBloc>().add(
                          ProgressAnalyticsPhotoAdded(
                            fileName: fileName,
                            category: category,
                            weightKgSnapshot:
                                state.analytics.weightTrend.isNotEmpty
                                    ? state.analytics.weightTrend.last.weightKg
                                    : null,
                          ),
                        );
                  },
                  onPhotoDeleted: (photoId) {
                    final target = state.progressPhotos
                        .where((p) => p.id == photoId)
                        .firstOrNull;
                    context.read<ProgressAnalyticsBloc>().add(
                          ProgressAnalyticsPhotoDeleted(
                            photoId,
                            fileName: target?.fileName,
                          ),
                        );
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Zona horaria: ${state.analytics.timezone}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: context.palette.textMuted,
                  ),
                  textAlign: TextAlign.end,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _RangeSelectorBar extends StatelessWidget {
  const _RangeSelectorBar({
    required this.selected,
    required this.isLoading,
    required this.onSelected,
  });

  final AnalyticsRange selected;
  final bool isLoading;
  final ValueChanged<AnalyticsRange> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: AnalyticsRange.values.map((range) {
        final isSelected = range == selected;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: range == AnalyticsRange.d90 ? 0 : AppSpacing.xs,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadii.control),
              onTap: isLoading ? null : () => onSelected(range),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouchTarget,
                ),
                child: AnimatedContainer(
                  duration: AppMotion.resolve(context, AppMotion.fast),
                  curve: AppMotion.standardCurve,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? context.palette.accentSoft
                        : context.palette.surface,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(
                      color: isSelected
                          ? context.palette.accent
                          : context.palette.border,
                    ),
                  ),
                  child: Text(
                    range.label,
                    style: AppTheme.tabularFigures(
                      theme.textTheme.labelLarge?.copyWith(
                            color: isSelected
                                ? context.palette.accent
                                : context.palette.textSecondary,
                            fontWeight: FontWeight.w700,
                          ) ??
                          const TextStyle(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(growable: false),
    );
  }
}

class _AnalyticsErrorBanner extends StatelessWidget {
  const _AnalyticsErrorBanner({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.palette.dangerSoft,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: context.palette.danger),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(
              Icons.error_outline_rounded,
              color: context.palette.danger,
              size: AppIconSize.md,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.palette.textPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
}

class _WeightTrendCard extends StatelessWidget {
  const _WeightTrendCard({
    required this.points,
    required this.rangeLabel,
  });

  final List<WeightTrendPoint> points;
  final String rangeLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final latest = points.isNotEmpty ? points.last : null;
    final first = points.isNotEmpty ? points.first : null;
    final delta = (latest != null && first != null)
        ? latest.weightKg - first.weightKg
        : 0.0;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: context.palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tendencia de peso',
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      'Últimos $rangeLabel',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: context.palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (latest != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${latest.weightKg.toStringAsFixed(1)} kg',
                      style: AppTheme.tabularFigures(
                        theme.textTheme.titleLarge?.copyWith(
                              color: context.palette.secondary,
                            ) ??
                            TextStyle(color: context.palette.secondary),
                      ),
                    ),
                    if (points.length >= 2)
                      Text(
                        '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)} kg',
                        style: AppTheme.tabularFigures(
                          theme.textTheme.labelMedium?.copyWith(
                                color: delta <= 0
                                    ? context.palette.secondary
                                    : context.palette.warning,
                              ) ??
                              const TextStyle(),
                        ),
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (points.isEmpty)
            const _EmptyChartState(
              icon: Icons.monitor_weight_outlined,
              message:
                  'Sin registros de peso en este período. Registra tu peso en Hoy para ver tu curva.',
            )
          else ...[
            SizedBox(
              height: 190,
              child: _WeightLineChart(points: points),
            ),
            if (points.length >= 2) ...[
              const SizedBox(height: AppSpacing.xs),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _ChartLegendDot(
                    color: context.palette.secondary,
                    label: 'Peso',
                  ),
                  const SizedBox(width: AppSpacing.md),
                  _ChartLegendDot(
                    color: context.palette.accent,
                    label: 'Media móvil 7d',
                    dashed: true,
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _WeightLineChart extends StatelessWidget {
  const _WeightLineChart({required this.points});

  final List<WeightTrendPoint> points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weights = points.map((e) => e.weightKg);
    final minW = weights.reduce(math.min);
    final maxW = weights.reduce(math.max);
    final pad = math.max(1.0, (maxW - minW) * 0.2);
    final minY = (minW - pad).floorToDouble();
    final maxY = (maxW + pad).ceilToDouble();

    final spots = [
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), points[i].weightKg),
    ];

    // Compute 7-day moving average over preceding points within 7 days.
    final movingAvgSpots = <FlSpot>[];
    for (var i = 0; i < points.length; i++) {
      final currentDt = points[i].recordedAt;
      var sum = 0.0;
      var count = 0;
      for (var j = i; j >= 0; j--) {
        if (currentDt.difference(points[j].recordedAt).inDays <= 6) {
          sum += points[j].weightKg;
          count++;
        } else {
          break;
        }
      }
      if (count > 0) {
        movingAvgSpots.add(FlSpot(i.toDouble(), sum / count));
      }
    }

    return LineChart(
      duration: AppMotion.resolve(context, AppMotion.medium),
      LineChartData(
        minY: minY,
        maxY: maxY,
        minX: 0,
        maxX: math.max(1, points.length - 1).toDouble(),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: math.max(1.0, ((maxY - minY) / 3).ceilToDouble()),
          getDrawingHorizontalLine: (_) => FlLine(
            color: context.palette.border,
            strokeWidth: 0.8,
            dashArray: const [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 42,
              interval: math.max(1.0, ((maxY - minY) / 3).ceilToDouble()),
              getTitlesWidget: (value, meta) => Text(
                value.toStringAsFixed(0),
                style: AppTheme.tabularFigures(
                  theme.textTheme.labelSmall?.copyWith(
                        color: context.palette.textMuted,
                      ) ??
                      TextStyle(color: context.palette.textMuted),
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: math.max(1, (points.length / 3).floor()).toDouble(),
              getTitlesWidget: (value, meta) {
                final idx = value.round();
                if (idx < 0 || idx >= points.length) {
                  return const SizedBox.shrink();
                }
                final raw = points[idx].date;
                final shortLabel = raw.length >= 10 ? raw.substring(5) : raw;
                return Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    shortLabel,
                    style: AppTheme.tabularFigures(
                      theme.textTheme.labelSmall?.copyWith(
                            color: context.palette.textMuted,
                          ) ??
                          TextStyle(color: context.palette.textMuted),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => context.palette.surfaceElevated,
            getTooltipItems: (touchedSpots) => touchedSpots.map((spot) {
              final idx = spot.spotIndex;
              final pt = points[idx];
              final bmiText = pt.bmi != null
                  ? '\nIMC ${pt.bmi!.toStringAsFixed(1)}'
                  : '';
              return LineTooltipItem(
                '${pt.date}\n${pt.weightKg.toStringAsFixed(1)} kg$bmiText',
                theme.textTheme.labelSmall?.copyWith(
                      color: context.palette.textPrimary,
                      fontWeight: FontWeight.w600,
                    ) ??
                    TextStyle(color: context.palette.textPrimary),
              );
            }).toList(growable: false),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: points.length > 2,
            color: context.palette.secondary,
            barWidth: 3,
            dotData: FlDotData(
              show: points.length <= 15,
              getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
                radius: 3.5,
                color: context.palette.secondary,
                strokeWidth: 1.5,
                strokeColor: context.palette.surface,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              color: context.palette.secondarySoft,
            ),
          ),
          if (movingAvgSpots.length >= 2)
            LineChartBarData(
              spots: movingAvgSpots,
              isCurved: true,
              color: context.palette.accent,
              barWidth: 2,
              dashArray: const [6, 4],
              dotData: const FlDotData(show: false),
            ),
        ],
      ),
    );
  }
}

class _ChartLegendDot extends StatelessWidget {
  const _ChartLegendDot({
    required this.color,
    required this.label,
    this.dashed = false,
  });

  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: dashed ? 14 : 8,
          height: dashed ? 2 : 8,
          decoration: BoxDecoration(
            color: color,
            shape: dashed ? BoxShape.rectangle : BoxShape.circle,
          ),
        ),
        const SizedBox(width: AppSpacing.xxs),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: context.palette.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _CalorieAdherenceCard extends StatelessWidget {
  const _CalorieAdherenceCard({
    required this.series,
    required this.rangeLabel,
  });

  final List<DailyCalorieAdherencePoint> series;
  final String rangeLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasAnyCalories = series.any(
      (pt) => pt.caloriesConsumed > 0 || pt.caloriesBurned > 0,
    );
    final target = series.isNotEmpty ? series.last.caloriesTarget : 0.0;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: context.palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Adherencia calórica',
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      'Consumidas vs meta diaria ($rangeLabel)',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: context.palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (target > 0)
                Text(
                  'Meta ${target.round()}',
                  style: AppTheme.tabularFigures(
                    theme.textTheme.labelMedium?.copyWith(
                          color: context.palette.secondary,
                          fontWeight: FontWeight.w700,
                        ) ??
                        TextStyle(color: context.palette.secondary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              _LegendDot(color: context.palette.accent, label: 'Consumidas'),
              const SizedBox(width: AppSpacing.md),
              _LegendDot(color: context.palette.secondary, label: 'Meta diaria'),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (!hasAnyCalories)
            const _EmptyChartState(
              icon: Icons.bar_chart_rounded,
              message:
                  'Sin registros calóricos en este período. Registra tus comidas en Hoy para ver tu adherencia.',
            )
          else
            SizedBox(
              height: 200,
              child: _CalorieBarChart(series: series),
            ),
        ],
      ),
    );
  }
}

class _CalorieBarChart extends StatelessWidget {
  const _CalorieBarChart({required this.series});

  final List<DailyCalorieAdherencePoint> series;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxConsumed = series.fold<double>(
      0,
      (prev, pt) => math.max(prev, pt.caloriesConsumed),
    );
    final maxTarget = series.fold<double>(
      0,
      (prev, pt) => math.max(prev, pt.caloriesTarget),
    );
    final maxY = math.max(2000.0, math.max(maxConsumed, maxTarget) * 1.15);
    final target = series.isNotEmpty ? series.last.caloriesTarget : 0.0;
    final barWidth = series.length <= 7
        ? 18.0
        : series.length <= 14
            ? 10.0
            : series.length <= 30
                ? 5.0
                : 2.5;

    return BarChart(
      duration: AppMotion.resolve(context, AppMotion.medium),
      BarChartData(
        maxY: maxY,
        minY: 0,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: (maxY / 4).ceilToDouble(),
          getDrawingHorizontalLine: (_) => FlLine(
            color: context.palette.border,
            strokeWidth: 0.8,
            dashArray: const [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        extraLinesData: target > 0
            ? ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(
                    y: target,
                    color: context.palette.secondary,
                    strokeWidth: 1.5,
                    dashArray: const [6, 4],
                  ),
                ],
              )
            : const ExtraLinesData(),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              interval: (maxY / 4).ceilToDouble(),
              getTitlesWidget: (value, meta) => Text(
                value.round().toString(),
                style: AppTheme.tabularFigures(
                  theme.textTheme.labelSmall?.copyWith(
                        color: context.palette.textMuted,
                      ) ??
                      TextStyle(color: context.palette.textMuted),
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              getTitlesWidget: (value, meta) {
                final idx = value.round();
                if (idx < 0 || idx >= series.length) {
                  return const SizedBox.shrink();
                }
                final step = math.max(1, (series.length / 4).floor());
                if (idx % step != 0 && idx != series.length - 1) {
                  return const SizedBox.shrink();
                }
                final raw = series[idx].date;
                final shortLabel = raw.length >= 10 ? raw.substring(5) : raw;
                return Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    shortLabel,
                    style: AppTheme.tabularFigures(
                      theme.textTheme.labelSmall?.copyWith(
                            color: context.palette.textMuted,
                          ) ??
                          TextStyle(color: context.palette.textMuted),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => context.palette.surfaceElevated,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final pt = series[group.x];
              return BarTooltipItem(
                '${pt.date}\nConsumidas: ${pt.caloriesConsumed.round()} kcal\nQuemadas: ${pt.caloriesBurned.round()} kcal',
                theme.textTheme.labelSmall?.copyWith(
                      color: context.palette.textPrimary,
                      fontWeight: FontWeight.w600,
                    ) ??
                    TextStyle(color: context.palette.textPrimary),
              );
            },
          ),
        ),
        barGroups: [
          for (var i = 0; i < series.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: series[i].caloriesConsumed,
                  width: barWidth,
                  color: series[i].caloriesTarget > 0 &&
                          series[i].caloriesConsumed > series[i].caloriesTarget
                      ? context.palette.warning
                      : context.palette.accent,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadii.readout),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: AppSpacing.xs,
          height: AppSpacing.xs,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: AppSpacing.xxs),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: context.palette.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _EmptyChartState extends StatelessWidget {
  const _EmptyChartState({
    required this.icon,
    required this.message,
  });

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(
              icon,
              color: context.palette.textMuted,
              size: AppIconSize.md,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.palette.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
