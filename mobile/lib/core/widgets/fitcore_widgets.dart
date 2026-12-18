import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// App-wide ambient telemetry backdrop with safe-area discipline.
class TelemetryScaffold extends StatelessWidget {
  const TelemetryScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomBar,
    this.floatingActionButton,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomBar;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: appBar,
      bottomNavigationBar: bottomBar,
      floatingActionButton: floatingActionButton,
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

/// Shared modal bottom sheet wrapper guaranteeing Android 3-button / gesture bar
/// clearance (`SafeArea`), keyboard inset elevation, and a tokenized drag handle.
class FitCoreBottomSheetContainer extends StatelessWidget {
  const FitCoreBottomSheetContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.sm,
      AppSpacing.lg,
      AppSpacing.lg,
    ),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      top: false,
      child: AnimatedPadding(
        duration: AppMotion.resolve(context, AppMotion.fast),
        curve: AppMotion.standardCurve,
        padding: EdgeInsets.only(bottom: viewInsetsBottom),
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: ExcludeSemantics(
                  child: Container(
                    width: AppSpacing.iconBoxSm,
                    height: AppSpacing.xxs,
                    decoration: BoxDecoration(
                      color: palette.borderStrong,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Flexible(child: child),
            ],
          ),
        ),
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
    this.accentColor,
    this.badge,
  });

  final String label;
  final String? subtitle;
  final String value;
  final String? unit;
  final Color? accentColor;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final resolvedAccent = accentColor ?? palette.textPrimary;

    return Semantics(
      container: true,
      label: '$label ${subtitle ?? ''}: $value ${unit ?? ''} ${badge ?? ''}'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim(),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(AppRadii.readout),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.hairline,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      border: Border.all(color: palette.borderStrong),
                    ),
                    child: Text(
                      badge!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: resolvedAccent,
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
                          color: resolvedAccent,
                        ),
                      ),
                    ),
                    if (unit != null) ...[
                      const TextSpan(text: ' '),
                      TextSpan(
                        text: unit,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: palette.textSecondary,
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
                  color: palette.textMuted,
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
    final palette = context.palette;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: palette.dangerSoft,
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(color: palette.danger),
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.error_outline_rounded,
                color: palette.danger,
                size: AppIconSize.md,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: palette.textPrimary,
                ),
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(width: AppSpacing.xs),
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  foregroundColor: palette.textPrimary,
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
    paint.color = GoogleBrandColors.blue;
    canvas.drawArc(rect, -0.15, 1.35, false, paint);

    // Green bottom-left arc.
    paint.color = GoogleBrandColors.green;
    canvas.drawArc(rect, 1.20, 1.35, false, paint);

    // Yellow left arc.
    paint.color = GoogleBrandColors.yellow;
    canvas.drawArc(rect, 2.55, 1.15, false, paint);

    // Red top arc.
    paint.color = GoogleBrandColors.red;
    canvas.drawArc(rect, 3.70, 1.65, false, paint);

    // Blue crossbar.
    final barPaint = Paint()
      ..color = GoogleBrandColors.blue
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

/// Circular user avatar displaying a Google profile photo with graceful fallback to initials.
class FitCoreUserAvatar extends StatelessWidget {
  const FitCoreUserAvatar({
    super.key,
    required this.fullName,
    this.avatarUrl,
    this.size = AppSpacing.iconBoxMd,
    this.textStyle,
  });

  final String fullName;
  final String? avatarUrl;
  final double size;
  final TextStyle? textStyle;

  /// Extracts up to two uppercase initials from [fullName], falling back to `FC`.
  static String buildInitials(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) return 'FC';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts[1].substring(0, 1)}'
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final initials = buildInitials(fullName);
    final resolvedStyle = (textStyle ?? theme.textTheme.labelLarge)?.copyWith(
      color: palette.accent,
      fontWeight: FontWeight.w700,
    );

    final fallback = Center(
      child: Text(initials, style: resolvedStyle),
    );

    final trimmedUrl = avatarUrl?.trim();
    final parsedUri =
        trimmedUrl != null && trimmedUrl.isNotEmpty ? Uri.tryParse(trimmedUrl) : null;
    final hasPhoto = parsedUri != null &&
        (parsedUri.scheme == 'http' || parsedUri.scheme == 'https') &&
        parsedUri.host.isNotEmpty;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.accentSoft,
        shape: BoxShape.circle,
        border: Border.all(color: palette.accent),
      ),
      child: ClipOval(
        child: hasPhoto
            ? Image.network(
                trimmedUrl!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
                loadingBuilder: (_, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return fallback;
                },
              )
            : fallback,
      ),
    );
  }
}
