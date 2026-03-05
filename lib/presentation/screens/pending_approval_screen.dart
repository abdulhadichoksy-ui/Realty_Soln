import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../app/services/auth_service.dart';

class PendingApprovalScreen extends StatelessWidget {
  const PendingApprovalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authService = AuthService();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Illustration or Icon
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 80,
                  color: theme.colorScheme.primary,
                ),
              ).animate()
               .fadeIn(duration: 600.ms)
               .scale(delay: 200.ms, duration: 400.ms),

              const SizedBox(height: 40),

              // Title
              Text(
                'Approval Pending',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ).animate()
               .fadeIn(delay: 400.ms, duration: 600.ms)
               .moveY(begin: 20, end: 0, delay: 400.ms, duration: 600.ms),

              const SizedBox(height: 16),

              // Description
              Text(
                'Your account has been created successfully. For security reasons, an administrator needs to verify and approve your account before you can start using it.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: Colors.black54,
                  height: 1.5,
                ),
              ).animate()
               .fadeIn(delay: 600.ms, duration: 600.ms),

              const SizedBox(height: 48),

              // Status Indicator
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.amber.shade700),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Waiting for Admin...',
                      style: TextStyle(
                        color: Colors.amber.shade800,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ).animate()
               .fadeIn(delay: 800.ms, duration: 600.ms),

              const SizedBox(height: 60),

              // Sign Out Button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => authService.signOut(),
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign Out'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: BorderSide(color: Colors.grey.shade300),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ).animate()
               .fadeIn(delay: 1000.ms, duration: 600.ms),
              
              const SizedBox(height: 16),
              
              Text(
                'Wrong account? Sign out and try another one.',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.grey[500],
                ),
              ).animate()
               .fadeIn(delay: 1100.ms, duration: 600.ms),
            ],
          ),
        ),
      ),
    );
  }
}
