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
    this.onBeforeStep,
  });

  final GlobalKey targetKey;
  final String title;
  final String description;
  final IconData icon;

  /// Optional callback invoked before scrolling/measuring this step
  /// (e.g., switching dashboard tabs when needed).
  final Future<void> Function()? onBeforeStep;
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

class _GuidedTourOverlayState extends State<GuidedTourOverlay>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  int _index = 0;
  int _resolveGeneration = 0;
  Rect? _fromRect;
  Rect? _targetRect;
  bool _pulseInitialized = false;

  late final AnimationController _morphController;
  late final Animation<double> _morphCurve;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _morphController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _morphCurve = CurvedAnimation(
      parent: _morphController,
      curve: Curves.easeInOutCubic,
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveCurrentStep());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _morphController.duration = Duration.zero;
      _pulseController.stop();
      _pulseController.value = 0;
    } else {
      _morphController.duration = const Duration(milliseconds: 360);
      if (!_pulseInitialized) {
        _pulseInitialized = true;
        _pulseController.repeat(reverse: true);
      }
    }
  }

  @override
  void didUpdateWidget(covariant GuidedTourOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveCurrentStep());
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveCurrentStep());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _morphController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _resolveCurrentStep() async {
    if (!mounted) return;
    final gen = ++_resolveGeneration;

    if (_index >= widget.steps.length) {
      widget.onFinish();
      return;
    }

    var candidate = _index;
    while (candidate < widget.steps.length) {
      final step = widget.steps[candidate];
      if (step.onBeforeStep != null) {
        await step.onBeforeStep!();
        if (!mounted || gen != _resolveGeneration) return;
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted || gen != _resolveGeneration) return;
      }

      final targetCtx = step.targetKey.currentContext;
      if (targetCtx == null || !targetCtx.mounted) {
        candidate++;
        continue;
      }

      // Scroll off-screen targets into view before measuring their GlobalKey rect.
      final scrollDuration = AppMotion.resolve(
        context,
        const Duration(milliseconds: 350),
      );
      try {
        await Scrollable.ensureVisible(
          targetCtx,
          duration: scrollDuration,
          curve: Curves.easeInOutCubic,
          alignment: 0.35,
        );
      } catch (_) {
        // Non-scrollable targets (e.g. AppBar or bottom NavigationBar) are already in place.
      }
      if (!mounted || gen != _resolveGeneration) return;

      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || gen != _resolveGeneration) return;

      final overlayRender = context.findRenderObject();
      final settledCtx = step.targetKey.currentContext;
      final targetRender = settledCtx?.findRenderObject();
      if (overlayRender is RenderBox &&
          overlayRender.hasSize &&
          targetRender is RenderBox &&
          targetRender.hasSize) {
        final topLeft = targetRender.localToGlobal(
          Offset.zero,
          ancestor: overlayRender,
        );
        final rawRect = topLeft & targetRender.size;
        final bounds = Offset.zero & overlayRender.size;
        final clamped = Rect.fromLTRB(
          rawRect.left.clamp(0.0, bounds.width),
          rawRect.top.clamp(0.0, bounds.height),
          rawRect.right.clamp(0.0, bounds.width),
          rawRect.bottom.clamp(0.0, bounds.height),
        );

        if (candidate != _index || _targetRect != clamped) {
          setState(() {
            _fromRect = _currentAnimatedRect() ?? clamped;
            _index = candidate;
            _targetRect = clamped;
          });
          _morphController.forward(from: 0);
        }
        return;
      }
      candidate++;
    }

    if (mounted && gen == _resolveGeneration) {
      widget.onFinish();
    }
  }

  Rect? _currentAnimatedRect() {
    if (_targetRect == null) return null;
    if (_fromRect == null) return _targetRect;
    return Rect.lerp(_fromRect, _targetRect, _morphCurve.value);
  }

  void _nextStep() {
    HapticFeedback.selectionClick();
    if (_index + 1 >= widget.steps.length) {
      widget.onFinish();
      return;
    }
    setState(() {
      _index++;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveCurrentStep());
  }

  void _previousStep() {
    if (_index <= 0) return;
    HapticFeedback.selectionClick();
    setState(() {
      _index--;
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
    final isLast = _index == widget.steps.length - 1;
    final tooltipDuration = AppMotion.resolve(context, AppMotion.medium);

    // Compute tooltip vertical placement above or below the settled target rect.
    final spotlight = _targetRect?.inflate(6);
    const estimatedCardHeight = 220.0;
    double cardTop = safeTop;
    if (spotlight != null) {
      final spaceBelow = screenSize.height - safeBottom - spotlight.bottom;
      if (spaceBelow >= estimatedCardHeight) {
        cardTop = spotlight.bottom + AppSpacing.sm;
      } else {
        cardTop = (spotlight.top - estimatedCardHeight - AppSpacing.sm).clamp(
          safeTop,
          (screenSize.height - safeBottom - estimatedCardHeight).clamp(
            safeTop,
            screenSize.height,
          ),
        );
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
                child: AnimatedBuilder(
                  animation: Listenable.merge([
                    _morphCurve,
                    _pulseController,
                  ]),
                  builder: (context, _) {
                    final morphed = _currentAnimatedRect()?.inflate(6);
                    return CustomPaint(
                      size: screenSize,
                      painter: _SpotlightPainter(
                        backdropColor: palette.canvas.withValues(alpha: 0.78),
                        borderColor: palette.accent,
                        cutout: morphed,
                        pulseProgress: _pulseController.value,
                      ),
                    );
                  },
                ),
              ),
            ),
            AnimatedPositioned(
              duration: tooltipDuration,
              curve: Curves.easeInOutCubic,
              left: AppSpacing.lg,
              right: AppSpacing.lg,
              top: cardTop,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: AnimatedSwitcher(
                    duration: tooltipDuration,
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      final slide = Tween<Offset>(
                        begin: const Offset(0, 0.06),
                        end: Offset.zero,
                      ).animate(animation);
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: slide,
                          child: child,
                        ),
                      );
                    },
                    child: Container(
                      key: ValueKey<String>('guided_tour_card_$_index'),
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
                        key: const ValueKey<String>('guided_tour_card'),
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
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              for (var i = 0; i < widget.steps.length; i++)
                                AnimatedContainer(
                                  duration: tooltipDuration,
                                  margin: const EdgeInsets.only(
                                    right: AppSpacing.hairline * 2,
                                  ),
                                  width: i == _index ? 18 : 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: i == _index
                                        ? palette.accent
                                        : palette.borderStrong,
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.pill,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              TextButton(
                                key: const ValueKey<String>('tour_skip_button'),
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  widget.onFinish();
                                },
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(
                                    0,
                                    AppSpacing.minTouchTarget,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xs,
                                  ),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text(
                                  'Saltar',
                                  maxLines: 1,
                                  softWrap: false,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (_index > 0) ...[
                                        OutlinedButton(
                                          key: const ValueKey<String>(
                                            'tour_prev_button',
                                          ),
                                          onPressed: _previousStep,
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(
                                              0,
                                              AppSpacing.minTouchTarget,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: AppSpacing.sm,
                                            ),
                                            tapTargetSize:
                                                MaterialTapTargetSize.shrinkWrap,
                                          ),
                                          child: const Text(
                                            'Anterior',
                                            maxLines: 1,
                                            softWrap: false,
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.xs),
                                      ],
                                      FilledButton(
                                        key: const ValueKey<String>(
                                          'tour_next_button',
                                        ),
                                        onPressed: _nextStep,
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size(
                                            0,
                                            AppSpacing.minTouchTarget,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.sm,
                                          ),
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: Text(
                                          isLast ? 'Finalizar' : 'Siguiente',
                                          maxLines: 1,
                                          softWrap: false,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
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
    required this.pulseProgress,
  });

  final Color backdropColor;
  final Color borderColor;
  final Rect? cutout;
  final double pulseProgress;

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

    // Subtle breathing pulse ring around the spotlight cutout.
    final pulseExpand = 2.0 + (pulseProgress * 4.0);
    final pulseAlpha = 0.55 - (pulseProgress * 0.35);
    final pulseRRect = RRect.fromRectAndRadius(
      cutout!.inflate(pulseExpand),
      const Radius.circular(AppRadii.card + 4),
    );
    final pulsePaint = Paint()
      ..color = borderColor.withValues(alpha: pulseAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRRect(pulseRRect, pulsePaint);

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
        oldDelegate.borderColor != borderColor ||
        oldDelegate.pulseProgress != pulseProgress;
  }
}
