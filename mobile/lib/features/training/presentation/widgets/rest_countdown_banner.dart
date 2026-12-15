import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_tokens.dart';

/// Inline rest countdown bar that manages a periodic [Timer] cleanly
/// and cancels it on disposal or skip.
class RestCountdownBanner extends StatefulWidget {
  const RestCountdownBanner({
    super.key,
    required this.initialSeconds,
    required this.onDismiss,
  });

  final int initialSeconds;
  final VoidCallback onDismiss;

  @override
  State<RestCountdownBanner> createState() => _RestCountdownBannerState();
}

class _RestCountdownBannerState extends State<RestCountdownBanner> {
  Timer? _timer;
  late int _remainingSeconds;
  late int _totalSeconds;

  @override
  void initState() {
    super.initState();
    _startCountdown(widget.initialSeconds);
  }

  @override
  void didUpdateWidget(covariant RestCountdownBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSeconds != widget.initialSeconds) {
      _startCountdown(widget.initialSeconds);
    }
  }

  void _startCountdown(int seconds) {
    _timer?.cancel();
    _totalSeconds = seconds.clamp(1, 600);
    _remainingSeconds = _totalSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        HapticFeedback.mediumImpact();
        setState(() => _remainingSeconds = 0);
        return;
      }
      setState(() => _remainingSeconds -= 1);
    });
  }

  void _addSeconds(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _remainingSeconds = (_remainingSeconds + delta).clamp(0, 600);
      if (_remainingSeconds > _totalSeconds) {
        _totalSeconds = _remainingSeconds;
      }
    });
    if (_remainingSeconds > 0 && (_timer == null || !_timer!.isActive)) {
      _startCountdown(_remainingSeconds);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  String _format(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final progress = _totalSeconds > 0 ? _remainingSeconds / _totalSeconds : 0.0;
    final done = _remainingSeconds == 0;

    return AnimatedContainer(
      duration: AppMotion.resolve(context, AppMotion.fast),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: done ? palette.secondarySoft : palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(
          color: done ? palette.secondary : palette.accent,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: Icon(
                  done
                      ? Icons.check_circle_outline_rounded
                      : Icons.timer_outlined,
                  color: done ? palette.secondary : palette.accent,
                  size: AppIconSize.md,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  done ? 'Descanso completado' : 'Descanso activo',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                _format(_remainingSeconds),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: done ? palette.secondary : palette.accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: AppSpacing.xxs,
              backgroundColor: palette.surfaceMuted,
              valueColor: AlwaysStoppedAnimation<Color>(
                done ? palette.secondary : palette.accent,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => _addSeconds(15),
                child: const Text('+15 s'),
              ),
              const SizedBox(width: AppSpacing.xs),
              TextButton(
                onPressed: () {
                  _timer?.cancel();
                  widget.onDismiss();
                },
                child: Text(done ? 'Cerrar' : 'Saltar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
