import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import '../main_layout.dart';
import 'login_screen.dart';

class SplashScreen extends ConsumerStatefulWidget {
  /// Lets notification taps wait until there is a screen to open on top of.
  static bool isShowing = true;

  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    var isLoggedIn = false;
    try {
      // The first event arrives once the saved session has been restored.
      final auth = ref.read(authServiceProvider);
      final user = await auth.authStateChanges.first.timeout(
        const Duration(seconds: 10),
        onTimeout: () => auth.currentUser,
      );
      isLoggedIn = user != null;
    } catch (e) {
      debugPrint('Auth check failed: $e');
    }
    if (!mounted) return;
    SplashScreen.isShowing = false;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => isLoggedIn ? const MainLayout() : const LoginScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'AKALT',
              style: Theme.of(context).textTheme.displayLarge?.copyWith(
                color: Colors.white,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 20),
            const CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}
