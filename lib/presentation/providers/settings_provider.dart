import 'package:bluetooth_chat_app/data/datasources/chat_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

/// App theme preference (system / light / dark), persisted in SQLite.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const String _key = 'theme_mode';
  static ThemeMode _preloaded = ThemeMode.system;

  /// Reads the saved mode before the first frame so the app does not
  /// flash the wrong theme on launch.
  static Future<void> preload() async {
    try {
      final saved = await ChatDatabase.instance.getSetting(_key);
      _preloaded = ThemeMode.values.firstWhere(
        (m) => m.name == saved,
        orElse: () => ThemeMode.system,
      );
    } catch (_) {
      _preloaded = ThemeMode.system;
    }
  }

  @override
  ThemeMode build() => _preloaded;

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    _preloaded = mode;
    await ChatDatabase.instance.setSetting(_key, mode.name);
  }
}
