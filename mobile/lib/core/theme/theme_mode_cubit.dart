import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistence abstraction for storing the user's selected [ThemeMode].
abstract interface class ThemeStorage {
  Future<String?> readThemeMode();
  Future<void> writeThemeMode(String value);
}

/// [SharedPreferences]-backed implementation of [ThemeStorage].
class SharedPreferencesThemeStorage implements ThemeStorage {
  static const String _key = 'fitcore_theme_mode';

  @override
  Future<String?> readThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key);
  }

  @override
  Future<void> writeThemeMode(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, value);
  }
}

/// Manages and persists the active [ThemeMode] (`system`, `dark`, or `light`).
class ThemeModeCubit extends Cubit<ThemeMode> {
  ThemeModeCubit({ThemeStorage? storage})
      : _storage = storage ?? SharedPreferencesThemeStorage(),
        super(ThemeMode.dark);

  final ThemeStorage _storage;

  /// Loads the persisted [ThemeMode] if one has been saved.
  Future<void> load() async {
    try {
      final raw = await _storage.readThemeMode();
      if (raw == null) return;
      emit(_fromString(raw));
    } catch (_) {
      // Keep default dark theme if storage is unavailable.
    }
  }

  /// Persists and applies [mode].
  Future<void> setThemeMode(ThemeMode mode) async {
    emit(mode);
    try {
      await _storage.writeThemeMode(_toString(mode));
    } catch (_) {
      // Ignore storage write errors while keeping active UI state.
    }
  }

  /// Toggles between dark and light (using [platformBrightness] when in `system` mode).
  Future<void> toggleLightDark(Brightness platformBrightness) async {
    final isCurrentlyDark = state == ThemeMode.dark ||
        (state == ThemeMode.system && platformBrightness == Brightness.dark);
    await setThemeMode(isCurrentlyDark ? ThemeMode.light : ThemeMode.dark);
  }

  static ThemeMode _fromString(String raw) {
    return switch (raw) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
  }

  static String _toString(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
  }
}
