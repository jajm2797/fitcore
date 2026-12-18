import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/entities/analytics_entities.dart';

/// Horizontal scrollable week strip with color-coded calorie adherence rings.
class WeeklyAdherenceRingsStrip extends StatefulWidget {
  const WeeklyAdherenceRingsStrip({
    super.key,
    required this.selectedDate,
    required this.onDaySelected,
    this.days = const [],
    this.todayOverride,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onDaySelected;
  final List<CalendarDaySummary> days;
  final DateTime? todayOverride;

  @override
  State<WeeklyAdherenceRingsStrip> createState() =>
      _WeeklyAdherenceRingsStripState();
}

class _WeeklyAdherenceRingsStripState extends State<WeeklyAdherenceRingsStrip> {
  static const List<String> _weekdayLabels = <String>[
    'Dom',
    'Lun',
    'Mar',
    'Mié',
    'Jue',
    'Vie',
    'Sáb',
  ];

  final ScrollController _scrollController = ScrollController();
  bool _hasUserScrolled = false;
  bool _didInitialScroll = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToLatest());
  }

  @override
  void didUpdateWidget(covariant WeeklyAdherenceRingsStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_hasUserScrolled &&
        (oldWidget.days.length != widget.days.length ||
            oldWidget.todayOverride != widget.todayOverride)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToLatest());
    }
  }

  void _scrollToLatest() {
    if (!mounted || _hasUserScrolled || !_scrollController.hasClients) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    if (maxExtent > 0) {
      _scrollController.jumpTo(maxExtent);
    }
    _didInitialScroll = true;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String _formatDateKey(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  Future<void> _openLegendModal(BuildContext context) async {
    HapticFeedback.selectionClick();
    final palette = context.palette;
    final theme = Theme.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: palette.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(color: palette.borderStrong),
        ),
        title: Text(
          'Colores de los Anillos Explicados',
          style: theme.textTheme.titleMedium?.copyWith(
            color: palette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _LegendItem(
              color: palette.secondary,
              label: 'Verde — En meta',
              description: 'Calorías dentro de tu meta (+100 kcal máx.).',
            ),
            const SizedBox(height: AppSpacing.sm),
            _LegendItem(
              color: palette.warning,
              label: 'Amarillo — Ligeramente arriba',
              description: 'Entre +101 y +199 kcal sobre tu meta.',
            ),
            const SizedBox(height: AppSpacing.sm),
            _LegendItem(
              color: palette.danger,
              label: 'Rojo — Excedido',
              description: '+200 kcal o más sobre tu meta diaria.',
            ),
            const SizedBox(height: AppSpacing.sm),
            _LegendItem(
              color: palette.borderStrong,
              dashed: true,
              label: 'Punteado — Sin registros',
              description: 'No hay comidas registradas ese día.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final today = widget.todayOverride ?? DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final selectedKey = _formatDateKey(widget.selectedDate);

    final statusByDate = <String, CalendarDayStatus>{
      for (final d in widget.days) d.date: d.status,
    };

    // Show 7 days ending today (or current week Sun..Sat if preferred; 7-day strip ending today + scrollable 14 days).
    final stripDates = List<DateTime>.generate(
      14,
      (i) => todayDate.subtract(Duration(days: 13 - i)),
      growable: false,
    );

    return Container(
      key: const ValueKey<String>('weekly_rings_strip'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 64,
              child: NotificationListener<UserScrollNotification>(
                onNotification: (notification) {
                  if (_didInitialScroll &&
                      notification.direction != ScrollDirection.idle) {
                    _hasUserScrolled = true;
                  }
                  return false;
                },
                child: SingleChildScrollView(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var index = 0; index < stripDates.length; index++) ...[
                        if (index > 0) const SizedBox(width: AppSpacing.xs),
                        Builder(
                          builder: (context) {
                            final date = stripDates[index];
                            final key = _formatDateKey(date);
                            final status =
                                statusByDate[key] ?? CalendarDayStatus.empty;
                            final isSelected = key == selectedKey;
                            final weekdayIndex = date.weekday % 7;

                            return Semantics(
                              button: true,
                              selected: isSelected,
                              label: '${_weekdayLabels[weekdayIndex]} ${date.day}',
                              child: InkWell(
                                key: ValueKey<String>('ring_day_$key'),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  widget.onDaySelected(date);
                                },
                              borderRadius:
                                  BorderRadius.circular(AppRadii.control),
                              child: Container(
                                width: AppSpacing.minTouchTarget,
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppSpacing.hairline,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? palette.accentSoft
                                      : Colors.transparent,
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.control),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _weekdayLabels[weekdayIndex],
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: isSelected
                                            ? palette.accent
                                            : palette.textMuted,
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xxs),
                                    SizedBox(
                                      width: 32,
                                      height: 32,
                                      child: CustomPaint(
                                        painter: _RingPainter(
                                          status: status,
                                          greenColor: palette.secondary,
                                          yellowColor: palette.warning,
                                          redColor: palette.danger,
                                          dashedColor: palette.borderStrong,
                                        ),
                                        child: Center(
                                          child: Text(
                                            '${date.day}',
                                            style: AppTheme.tabularFigures(
                                              theme.textTheme.labelMedium
                                                  ?.copyWith(
                                                color: isSelected
                                                    ? palette.accent
                                                    : palette.textPrimary,
                                                fontWeight: isSelected
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          ),
          IconButton(
            key: const ValueKey<String>('rings_legend_button'),
            tooltip: 'Colores de los Anillos Explicados',
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            onPressed: () => _openLegendModal(context),
            icon: Icon(
              Icons.help_outline_rounded,
              size: AppIconSize.sm,
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    required this.description,
    this.dashed = false,
  });

  final Color color;
  final String label;
  final String description;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.hairline),
          child: SizedBox(
            width: 20,
            height: 20,
            child: CustomPaint(
              painter: _RingPainter(
                status: dashed
                    ? CalendarDayStatus.empty
                    : CalendarDayStatus.onTarget,
                greenColor: color,
                yellowColor: color,
                redColor: color,
                dashedColor: color,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.status,
    required this.greenColor,
    required this.yellowColor,
    required this.redColor,
    required this.dashedColor,
  });

  final CalendarDayStatus status;
  final Color greenColor;
  final Color yellowColor;
  final Color redColor;
  final Color dashedColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - 3) / 2;

    if (status == CalendarDayStatus.empty) {
      final paint = Paint()
        ..color = dashedColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      const dashCount = 8;
      const step = (2 * math.pi) / dashCount;
      const sweep = step * 0.55;
      final rect = Rect.fromCircle(center: center, radius: radius);
      for (var i = 0; i < dashCount; i++) {
        canvas.drawArc(rect, i * step, sweep, false, paint);
      }
      return;
    }

    final color = switch (status) {
      CalendarDayStatus.onTarget => greenColor,
      CalendarDayStatus.slightlyOver => yellowColor,
      CalendarDayStatus.overTarget => redColor,
      CalendarDayStatus.empty => dashedColor,
    };

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.status != status ||
        oldDelegate.greenColor != greenColor ||
        oldDelegate.yellowColor != yellowColor ||
        oldDelegate.redColor != redColor ||
        oldDelegate.dashedColor != dashedColor;
  }
}
