import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';

class AuthStorage {
  static const _keyToken = 'tripchit_jwt_token';
  static const _keyUser = 'tripchit_user_json';
  static const _keyBaseUrl = 'tripchit_api_base_url';
  static const _keyThemeMode = 'tripchit_theme_mode';

  static const defaultApiUrl = String.fromEnvironment(
    'TRIPCHIT_API_URL',
    defaultValue: 'https://tripchit-api.smventuretech.workers.dev',
  );

  Future<void> saveSession(String token, AppUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToken, token);
    await prefs.setString(_keyUser, jsonEncode(user.toJson()));
  }

  Future<({String? token, AppUser? user})> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_keyToken);
    final rawUser = prefs.getString(_keyUser);
    if (token == null || token.isEmpty || rawUser == null) {
      return (token: null, user: null);
    }
    try {
      final map = jsonDecode(rawUser) as Map<String, dynamic>;
      return (token: token, user: AppUser.fromJson(map));
    } catch (_) {
      return (token: null, user: null);
    }
  }

  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyUser);
  }

  Future<String> loadBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyBaseUrl) ?? defaultApiUrl;
  }

  Future<void> saveBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyBaseUrl, url.trim().replaceAll(RegExp(r'/$'), ''));
  }

  Future<ThemeMode> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final val = prefs.getString(_keyThemeMode) ?? 'system';
    switch (val) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyThemeMode, mode.name);
  }
}
