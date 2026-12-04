import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripchit/main.dart';
import 'package:tripchit/models/user.dart';
import 'package:tripchit/services/auth_storage.dart';
import 'package:tripchit/state/auth_provider.dart';
import 'package:tripchit/state/theme_provider.dart';

class _FakeAuthStorage implements AuthStorage {
  @override
  Future<void> clearSession() async {}

  @override
  Future<String> loadBaseUrl() async => AuthStorage.defaultApiUrl;

  @override
  Future<({String? token, AppUser? user})> loadSession() async =>
      (token: null, user: null);

  @override
  Future<ThemeMode> loadThemeMode() async => ThemeMode.light;

  @override
  Future<void> saveBaseUrl(String url) async {}

  @override
  Future<void> saveSession(String token, AppUser user) async {}

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {}
}

void main() {
  testWidgets('TripChitApp renders password login and OTP signup toggle',
      (WidgetTester tester) async {
    final storage = _FakeAuthStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStorageProvider.overrideWithValue(storage),
          themeProvider.overrideWith(
            (ref) => ThemeNotifier(storage, initialMode: ThemeMode.light),
          ),
          authProvider.overrideWith(
            (ref) => AuthNotifier(
              storage,
              initialState: const AuthState(initialized: true),
            ),
          ),
        ],
        child: const TripChitApp(),
      ),
    );
    await tester.pump();

    expect(find.text('TripChit'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Sign Up (OTP)'), findsOneWidget);

    await tester.tap(find.text('Sign Up (OTP)'));
    await tester.pump();
    expect(find.text('Send OTP'), findsOneWidget);
  });
}
