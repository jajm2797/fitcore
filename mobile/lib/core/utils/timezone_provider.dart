import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// Provides the device's IANA timezone identifier (e.g., `America/Caracas`).
abstract interface class TimezoneProvider {
  Future<String> getLocalTimezone();
}

/// Platform-channel backed [TimezoneProvider] that falls back to `UTC`
/// when running in tests or environments without a native timezone channel.
class MethodChannelTimezoneProvider implements TimezoneProvider {
  MethodChannelTimezoneProvider({
    MethodChannel? channel,
  }) : _channel = channel ??
            const MethodChannel('com.fitcore.fitcore_mobile/timezone');

  final MethodChannel _channel;
  String? _cached;

  @override
  Future<String> getLocalTimezone() async {
    if (_cached != null) return _cached!;
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      return 'UTC';
    }
    try {
      final tz = await _channel.invokeMethod<String>('getLocalTimezone');
      final trimmed = tz?.trim();
      if (trimmed != null && trimmed.isNotEmpty) {
        _cached = trimmed;
        return trimmed;
      }
    } on MissingPluginException {
      // Fall back to UTC in headless widget/unit tests.
    } on PlatformException {
      // Fall back to UTC if native call fails.
    } catch (_) {
      // Fall back to UTC if ServicesBinding is not initialized (pure unit tests).
    }
    return 'UTC';
  }
}
