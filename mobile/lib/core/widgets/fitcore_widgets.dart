import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// App-wide ambient carbon-grid backdrop with safe-area discipline.
class TelemetryScaffold extends StatelessWidget {
  const TelemetryScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomBar,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: appBar,
      bottomNavigationBar: bottomBar,
      body: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.75, -0.85),
                  radius: 1.15,
                  colors: [
                    palette.accentGlow,
                    palette.canvas,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(child: body),
        ],
      ),
    );
  }
}

/// Compact precision readout tile with tabular figures.
class MetricReadoutTile extends StatelessWidget {
  const MetricReadoutTile({
    super.key,
    required this.label,
    required this.value,
    this.subtitle,
    this.unit,
    this.accentColor = AppColors.textPrimary,
    this.badge,
  });

  final String label;
  final String? subtitle;
  final String value;
  final String? unit;
  final Color accentColor;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      label: '$label ${subtitle ?? ''}: $value ${unit ?? ''} ${badge ?? ''}'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim(),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.readout),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.labelMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      border: Border.all(color: AppColors.borderStrong),
                    ),
                    child: Text(
                      badge!,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: accentColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            ExcludeSemantics(
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: value,
                      style: AppTheme.tabularFigures(
                        theme.textTheme.displaySmall?.copyWith(
                          color: accentColor,
                        ),
                      ),
                    ),
                    if (unit != null) ...[
                      const TextSpan(text: ' '),
                      TextSpan(
                        text: unit,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                subtitle!,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: AppColors.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Inline actionable error banner following `frontend-design` guidance (direct, non-apologetic).
class InlineErrorBanner extends StatelessWidget {
  const InlineErrorBanner({
    super.key,
    required this.message,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.dangerSoft,
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(color: AppColors.danger),
        ),
        child: Row(
          children: [
            const ExcludeSemantics(
              child: Icon(
                Icons.error_outline_rounded,
                color: AppColors.danger,
                size: AppIconSize.md,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(width: AppSpacing.xs),
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  minimumSize: const Size(
                    AppSpacing.minTouchTarget,
                    AppSpacing.minTouchTarget,
                  ),
                ),
                child: const Text('Reintentar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Official four-color vector Google "G" emblem rendered via [CustomPainter] (no raster or emoji).
class GoogleVectorMark extends StatelessWidget {
  const GoogleVectorMark({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _GoogleMarkPainter()),
      ),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.19;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Blue right-bottom arc + horizontal bar.
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.15, 1.35, false, paint);

    // Green bottom-left arc.
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 1.20, 1.35, false, paint);

    // Yellow left arc.
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.55, 1.15, false, paint);

    // Red top arc.
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, 3.70, 1.65, false, paint);

    // Blue crossbar.
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.50,
        size.height * 0.41,
        size.width * 0.46,
        stroke * 0.92,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
