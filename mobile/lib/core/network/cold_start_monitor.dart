import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Tracks in-flight API requests and signals when a cold start exceeds [threshold].
class ColdStartMonitor {
  ColdStartMonitor({
    this.threshold = const Duration(seconds: 3),
  });

  final Duration threshold;
  final ValueNotifier<bool> isWakingServer = ValueNotifier<bool>(false);

  final Map<RequestOptions, Timer> _pendingTimers = <RequestOptions, Timer>{};
  final Set<RequestOptions> _slowRequests = <RequestOptions>{};

  late final Interceptor interceptor = InterceptorsWrapper(
    onRequest: (options, handler) {
      _trackStart(options);
      handler.next(options);
    },
    onResponse: (response, handler) {
      _trackFinish(response.requestOptions);
      handler.next(response);
    },
    onError: (err, handler) {
      _trackFinish(err.requestOptions);
      handler.next(err);
    },
  );

  void _trackStart(RequestOptions options) {
    _pendingTimers[options]?.cancel();
    _pendingTimers[options] = Timer(threshold, () {
      _slowRequests.add(options);
      if (!isWakingServer.value) {
        isWakingServer.value = true;
      }
    });
  }

  void _trackFinish(RequestOptions options) {
    _pendingTimers.remove(options)?.cancel();
    _slowRequests.remove(options);
    if (_slowRequests.isEmpty && isWakingServer.value) {
      isWakingServer.value = false;
    }
  }

  /// Manually resets the slow-server state and cancels pending timers.
  void dispose() {
    for (final timer in _pendingTimers.values) {
      timer.cancel();
    }
    _pendingTimers.clear();
    _slowRequests.clear();
    isWakingServer.dispose();
  }
}

/// Subtle banner shown when initial or cold-start server requests exceed 3 seconds.
class ColdStartStatusBanner extends StatelessWidget {
  const ColdStartStatusBanner({
    super.key,
    this.visible = true,
  });

  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    final palette = context.palette;
    final theme = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey<String>('cold_start_banner'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: palette.surfaceElevated,
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(color: palette.borderStrong),
        ),
        child: Row(
          children: [
            SizedBox(
              width: AppIconSize.sm,
              height: AppIconSize.sm,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: palette.accent,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Despertando el servidor, un momento...',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: palette.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
