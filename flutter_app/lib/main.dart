import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'state/auth_provider.dart';
import 'state/theme_provider.dart';
import 'theme/app_palette.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: TripChitApp()));
}

class TripChitApp extends ConsumerWidget {
  const TripChitApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);
    final auth = ref.watch(authProvider);

    return MaterialApp(
      title: 'TripChit',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(AppPalette.light),
      darkTheme: AppTheme.build(AppPalette.dark),
      themeMode: themeMode,
      home: !auth.initialized
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : (auth.isAuthenticated ? const HomeScreen() : const LoginScreen()),
    );
  }
}
