import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'auth_gate.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    print("DEBUG: SplashScreen initState called");
    _navigateToHome();
  }

  _navigateToHome() async {
    print("DEBUG: SplashScreen _navigateToHome started");
    await Future.delayed(const Duration(seconds: 3));
    print("DEBUG: SplashScreen delay completed, navigating to AuthGate");
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const AuthGate()),
      );
      print("DEBUG: SplashScreen navigation triggered");
    } else {
      print("DEBUG: SplashScreen widget not mounted, cannot navigate");
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Logo
            SizedBox(
              width: 120,
              height: 120,
              child: Image.asset(
                'assets/images/logo.png',
                fit: BoxFit.contain,
              ),
            ).animate()
             .fadeIn(duration: 600.ms)
             .scale(delay: 200.ms, duration: 400.ms),
            
            const SizedBox(height: 24),
            
            // App Name
            Text(
              'Realty Solutions',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
                letterSpacing: 1.2,
              ),
            ).animate()
             .fadeIn(delay: 400.ms, duration: 600.ms)
             .moveY(begin: 20, end: 0, delay: 400.ms, duration: 600.ms),
             
            const SizedBox(height: 8),
            
            Text(
              'Premium Property Management',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.grey[600],
              ),
            ).animate()
             .fadeIn(delay: 600.ms, duration: 600.ms),
          ],
        ),
      ),
    );
  }
}
