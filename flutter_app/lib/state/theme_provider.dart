import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/auth_storage.dart';

class ThemeNotifier extends StateNotifier<ThemeMode> {
  final AuthStorage _storage;

  ThemeNotifier(this._storage, {ThemeMode? initialMode})
      : super(initialMode ?? ThemeMode.system) {
    if (initialMode == null) {
      _load();
    }
  }

  Future<void> _load() async {
    state = await _storage.loadThemeMode();
  }

  Future<void> toggle() async {
    final next = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    state = next;
    await _storage.saveThemeMode(next);
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await _storage.saveThemeMode(mode);
  }
}

final authStorageProvider = Provider<AuthStorage>((ref) => AuthStorage());

final themeProvider = StateNotifierProvider<ThemeNotifier, ThemeMode>((ref) {
  return ThemeNotifier(ref.watch(authStorageProvider));
});
