import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../domain/services/rest_timer_notification_service.dart';

/// Inline rest countdown bar that manages a periodic [Timer] cleanly,
/// tracks wall-clock time across background transitions, and schedules a
/// background notification if the app is paused before rest completes.
class RestCountdownBanner extends StatefulWidget {
  const RestCountdownBanner({
    super.key,
    required this.initialSeconds,
    required this.onDismiss,
    this.notificationService,
  });

  final int initialSeconds;
  final VoidCallback onDismiss;
  final RestTimerNotificationService? notificationService;

  @override
  State<RestCountdownBanner> createState() => _RestCountdownBannerState();
}

class _RestCountdownBannerState extends State<RestCountdownBanner>
    with WidgetsBindingObserver {
  Timer? _timer;
  late int _remainingSeconds;
  late int _totalSeconds;
  DateTime? _endTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startCountdown(widget.initialSeconds);
  }

  @override
  void didUpdateWidget(covariant RestCountdownBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSeconds != widget.initialSeconds) {
      _startCountdown(widget.initialSeconds);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (_remainingSeconds > 0) {
        widget.notificationService
            ?.scheduleRestComplete(Duration(seconds: _remainingSeconds));
      }
    } else if (state == AppLifecycleState.resumed) {
      widget.notificationService?.cancelRestComplete();
      _syncWithWallClock();
    }
  }

  void _syncWithWallClock() {
    final end = _endTime;
    if (end == null || !mounted) return;
    final secs = end.difference(DateTime.now()).inSeconds;
    if (secs <= 0) {
      _timer?.cancel();
      HapticFeedback.mediumImpact();
      setState(() => _remainingSeconds = 0);
    } else {
      setState(() => _remainingSeconds = secs);
    }
  }

  void _startCountdown(int seconds) {
    _timer?.cancel();
    _totalSeconds = seconds.clamp(1, 600);
    _remainingSeconds = _totalSeconds;
    _endTime = DateTime.now().add(Duration(seconds: _totalSeconds));
    widget.notificationService?.cancelRestComplete();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        HapticFeedback.mediumImpact();
        widget.notificationService?.cancelRestComplete();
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
      _endTime = DateTime.now().add(Duration(seconds: _remainingSeconds));
    });
    if (_remainingSeconds > 0 && (_timer == null || !_timer!.isActive)) {
      _startCountdown(_remainingSeconds);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _timer = null;
    widget.notificationService?.cancelRestComplete();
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
                key: const ValueKey<String>('rest_add_30_button'),
                onPressed: () => _addSeconds(30),
                child: const Text('+30 s'),
              ),
              const SizedBox(width: AppSpacing.xs),
              TextButton(
                key: const ValueKey<String>('rest_skip_button'),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  _timer?.cancel();
                  widget.notificationService?.cancelRestComplete();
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
