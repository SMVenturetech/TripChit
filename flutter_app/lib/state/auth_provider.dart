import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../services/auth_storage.dart';
import 'theme_provider.dart';

class AuthState {
  final bool loading;
  final bool initialized;
  final String baseUrl;
  final String? token;
  final AppUser? user;
  final String? error;

  const AuthState({
    this.loading = false,
    this.initialized = false,
    this.baseUrl = AuthStorage.defaultApiUrl,
    this.token,
    this.user,
    this.error,
  });

  bool get isAuthenticated => token != null && token!.isNotEmpty && user != null;

  ApiClient get client => ApiClient(baseUrl: baseUrl, token: token);

  AuthState copyWith({
    bool? loading,
    bool? initialized,
    String? baseUrl,
    String? token,
    AppUser? user,
    String? error,
    bool clearSession = false,
  }) {
    return AuthState(
      loading: loading ?? this.loading,
      initialized: initialized ?? this.initialized,
      baseUrl: baseUrl ?? this.baseUrl,
      token: clearSession ? null : (token ?? this.token),
      user: clearSession ? null : (user ?? this.user),
      error: error,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthStorage _storage;

  AuthNotifier(this._storage, {AuthState? initialState})
      : super(initialState ?? const AuthState()) {
    if (initialState == null) {
      _bootstrap();
    }
  }

  Future<void> _bootstrap() async {
    final baseUrl = await _storage.loadBaseUrl();
    final session = await _storage.loadSession();
    state = state.copyWith(
      initialized: true,
      baseUrl: baseUrl,
      token: session.token,
      user: session.user,
    );
  }

  Future<void> setBaseUrl(String url) async {
    final cleaned = url.trim().replaceAll(RegExp(r'/$'), '');
    if (cleaned.isEmpty) return;
    await _storage.saveBaseUrl(cleaned);
    state = state.copyWith(baseUrl: cleaned);
  }

  Future<String?> requestOtp(String email, {String purpose = 'signup'}) async {
    state = state.copyWith(loading: true, error: null);
    try {
      final res = await state.client.post('/api/auth/request-otp', {
        'email': email.trim(),
        'purpose': purpose,
      });
      state = state.copyWith(loading: false);
      return res['devOtp']?.toString();
    } catch (e) {
      state = state.copyWith(loading: false, error: e.toString());
      rethrow;
    }
  }

  Future<void> loginWithPassword({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(loading: true, error: null);
    try {
      final res = await state.client.post('/api/auth/login', {
        'email': email.trim(),
        'password': password,
      });
      final token = res['token'].toString();
      final user = AppUser.fromJson(res['user'] as Map<String, dynamic>);
      await _storage.saveSession(token, user);
      state = state.copyWith(loading: false, token: token, user: user);
    } catch (e) {
      state = state.copyWith(loading: false, error: e.toString());
      rethrow;
    }
  }

  Future<void> verifyOtp({
    required String email,
    required String otp,
    required String password,
    String? name,
    String? phone,
  }) async {
    state = state.copyWith(loading: true, error: null);
    try {
      final res = await state.client.post('/api/auth/verify-otp', {
        'email': email.trim(),
        'otp': otp.trim(),
        'password': password,
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      });
      final token = res['token'].toString();
      final user = AppUser.fromJson(res['user'] as Map<String, dynamic>);
      await _storage.saveSession(token, user);
      state = state.copyWith(loading: false, token: token, user: user);
    } catch (e) {
      state = state.copyWith(loading: false, error: e.toString());
      rethrow;
    }
  }

  Future<void> updateProfile({String? name, String? phone, String? upiId}) async {
    final res = await state.client.patch('/api/auth/me', {
      if (name != null) 'name': name,
      if (phone != null) 'phone': phone,
      if (upiId != null) 'upiId': upiId,
    });
    final updated = AppUser.fromJson(res['user'] as Map<String, dynamic>);
    if (state.token != null) {
      await _storage.saveSession(state.token!, updated);
    }
    state = state.copyWith(user: updated);
  }

  Future<void> logout() async {
    await _storage.clearSession();
    state = state.copyWith(clearSession: true, error: null);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(authStorageProvider));
});
