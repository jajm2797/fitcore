import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';

/// Single spotlight step in the interactive CU-30 guided walkthrough.
class GuidedTourStep {
  const GuidedTourStep({
    required this.targetKey,
    required this.title,
    required this.description,
    required this.icon,
  });

  final GlobalKey targetKey;
  final String title;
  final String description;
  final IconData icon;
}

/// Driver.js-style spotlight and tooltip overlay using FitCore theme tokens.
class GuidedTourOverlay extends StatefulWidget {
  const GuidedTourOverlay({
    super.key,
    required this.steps,
    required this.onFinish,
  });

  final List<GuidedTourStep> steps;
  final VoidCallback onFinish;

  @override
  State<GuidedTourOverlay> createState() => _GuidedTourOverlayState();
}

class _GuidedTourOverlayState extends State<GuidedTourOverlay> {
  int _index = 0;
  Rect? _targetRect;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveCurrentStep());
  }

  @override
  void didUpdateWidget(covariant GuidedTourOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveCurrentStep());
  }

  void _resolveCurrentStep() {
    if (!mounted) return;
    if (_index >= widget.steps.length) {
      widget.onFinish();
      return;
    }

    final overlayRender = context.findRenderObject();
    if (overlayRender is! RenderBox || !overlayRender.hasSize) return;

    var candidate = _index;
    Rect? resolved;
    while (candidate < widget.steps.length) {
      final targetCtx = widget.steps[candidate].targetKey.currentContext;
      final targetRender = targetCtx?.findRenderObject();
      if (targetRender is RenderBox && targetRender.hasSize) {
        final topLeft = targetRender.localToGlobal(
          Offset.zero,
          ancestor: overlayRender,
        );
        resolved = topLeft & targetRender.size;
        break;
      }
      candidate++;
    }

    if (resolved == null) {
      widget.onFinish();
      return;
    }

    if (candidate != _index || _targetRect != resolved) {
      setState(() {
        _index = candidate;
        _targetRect = resolved;
      });
    }
  }

  void _nextStep() {
    HapticFeedback.selectionClick();
    if (_index + 1 >= widget.steps.length) {
      widget.onFinish();
      return;
    }
    setState(() {
      _index++;
      _targetRect = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveCurrentStep());
  }

  @override
  Widget build(BuildContext context) {
    if (_index >= widget.steps.length) {
      return const SizedBox.shrink();
    }

    final step = widget.steps[_index];
    final palette = context.palette;
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    final screenSize = media.size;
    final safeTop = media.padding.top + AppSpacing.md;
    final safeBottom = media.padding.bottom + AppSpacing.md;
    final spotlight = _targetRect?.inflate(6);
    final isLast = _index == widget.steps.length - 1;
    final duration = AppMotion.resolve(context, AppMotion.fast);

    // Compute tooltip vertical placement above or below the spotlight.
    const estimatedCardHeight = 200.0;
    double cardTop = safeTop;
    if (spotlight != null) {
      final spaceBelow = screenSize.height - safeBottom - spotlight.bottom;
      if (spaceBelow >= estimatedCardHeight) {
        cardTop = spotlight.bottom + AppSpacing.sm;
      } else {
        cardTop = (spotlight.top - estimatedCardHeight - AppSpacing.sm)
            .clamp(safeTop, screenSize.height - safeBottom - estimatedCardHeight);
      }
    }

    return Positioned.fill(
      key: const ValueKey<String>('guided_tour_overlay'),
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () {},
                child: AnimatedSwitcher(
                  duration: duration,
                  child: CustomPaint(
                    key: ValueKey<int>(_index),
                    size: screenSize,
                    painter: _SpotlightPainter(
                      backdropColor: palette.canvas.withValues(alpha: 0.78),
                      borderColor: palette.accent,
                      cutout: spotlight,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: AppSpacing.lg,
              right: AppSpacing.lg,
              top: cardTop,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Container(
                    key: const ValueKey<String>('guided_tour_card'),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border: Border.all(
                        color: palette.borderStrong,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.xs),
                              decoration: BoxDecoration(
                                color: palette.accentSoft,
                                borderRadius: BorderRadius.circular(
                                  AppRadii.control,
                                ),
                              ),
                              child: Icon(
                                step.icon,
                                size: AppIconSize.sm,
                                color: palette.accent,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                step.title,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: palette.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              '${_index + 1} / ${widget.steps.length}',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: palette.textMuted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          step.description,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              key: const ValueKey<String>('tour_skip_button'),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                widget.onFinish();
                              },
                              style: TextButton.styleFrom(
                                minimumSize: const Size(
                                  AppSpacing.minTouchTarget,
                                  AppSpacing.minTouchTarget,
                                ),
                              ),
                              child: const Text('Saltar'),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            FilledButton(
                              key: const ValueKey<String>('tour_next_button'),
                              onPressed: _nextStep,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(
                                  AppSpacing.minTouchTarget,
                                  AppSpacing.minTouchTarget,
                                ),
                              ),
                              child: Text(isLast ? 'Entendido' : 'Siguiente'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  const _SpotlightPainter({
    required this.backdropColor,
    required this.borderColor,
    required this.cutout,
  });

  final Color backdropColor;
  final Color borderColor;
  final Rect? cutout;

  @override
  void paint(Canvas canvas, Size size) {
    final fullPath = Path()..addRect(Offset.zero & size);
    if (cutout == null) {
      canvas.drawPath(fullPath, Paint()..color = backdropColor);
      return;
    }

    final rrect = RRect.fromRectAndRadius(
      cutout!,
      const Radius.circular(AppRadii.card),
    );
    final holePath = Path()..addRRect(rrect);
    final overlayPath = Path.combine(
      PathOperation.difference,
      fullPath,
      holePath,
    );
    canvas.drawPath(overlayPath, Paint()..color = backdropColor);

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRRect(rrect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.cutout != cutout ||
        oldDelegate.backdropColor != backdropColor ||
        oldDelegate.borderColor != borderColor;
  }
}
