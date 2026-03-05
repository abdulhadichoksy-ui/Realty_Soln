import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart'; // This will show an error for now, that's okay.
import 'presentation/screens/splash_screen.dart';
import 'presentation/theme/app_theme.dart';
import 'app/services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  print("DEBUG: WidgetsFlutterBinding initialized");
  
  bool firebaseInitialized = false;
  String? initError;
  
  try {
    // Try simple initialization first - this reads from google-services.json
    // This often works better than using DefaultFirebaseOptions
    print("DEBUG: Starting Firebase.initializeApp (simple mode)");
    await Firebase.initializeApp();
    print("DEBUG: Firebase.initializeApp completed successfully");
    
    // Initialize Notification Service in the background
    print("DEBUG: Starting NotificationService initialization");
    NotificationService().initialize().then((_) {
      print("DEBUG: NotificationService initialization finished");
    }).catchError((e) {
      print("DEBUG: NotificationService initialization failed: $e");
    });
    
    firebaseInitialized = true;

    // Initialize Stripe with the provided live publishable key
    print("DEBUG: Setting Stripe key");
    Stripe.publishableKey = 'pk_live_51Ss4PQ2e5XYtZowpYjwbMFAznfILu3iPSu64pi2PrcyfiekQBhkptolJOg1PL1BeKo3DfCIUIitKdawXlrD4Y47D00Labes2b4';
    Stripe.merchantIdentifier = 'merchant.realty_soln'; // Required for Apple Pay
    print("DEBUG: Stripe key set");
  } catch (e, stack) {
    print("DEBUG: Error during startup: $e");
    print(stack);
    initError = e.toString();
  }
  
  // Always run the app, even if Firebase initialization failed
  runApp(MyApp(
    firebaseInitialized: firebaseInitialized,
    initError: initError,
  ));
}

class MyApp extends StatelessWidget {
  final bool firebaseInitialized;
  final String? initError;
  
  const MyApp({
    super.key,
    required this.firebaseInitialized,
    this.initError,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Real Estate App',
      theme: AppTheme.lightTheme,
      themeMode: ThemeMode.light, 
      debugShowCheckedModeBanner: false,
      home: firebaseInitialized 
        ? const SplashScreen()
        : _ErrorScreen(error: initError ?? 'Unknown initialization error'),
    );
  }
}

class _ErrorScreen extends StatelessWidget {
  final String error;
  
  const _ErrorScreen({required this.error});

  @override
  Widget build(BuildContext context) {
    // Check if error is related to network
    final isNetworkError = error.contains('channel-error') || 
                          error.contains('Unable to establish connection');
    
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Icon(
                isNetworkError ? Icons.wifi_off : Icons.error_outline,
                size: 80,
                color: Colors.red,
              ),
              const SizedBox(height: 24),
              Text(
                isNetworkError 
                  ? 'Network Connection Required'
                  : 'Initialization Error',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                isNetworkError
                  ? 'This app requires an active internet connection to initialize Firebase and load resources.'
                  : 'The app failed to initialize properly.',
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.black54,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.info_outline, color: Colors.blue, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Quick Fixes:',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildFixItem('1', 'Enable WiFi or mobile data on your device'),
                    const SizedBox(height: 8),
                    _buildFixItem('2', 'Check if you can access other apps or websites'),
                    const SizedBox(height: 8),
                    _buildFixItem('3', 'Restart your router/modem if using WiFi'),
                    const SizedBox(height: 8),
                    _buildFixItem('4', 'Try again after connecting to the internet'),
                  ],
                ),
              ),
              if (!isNetworkError) ...[
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Technical Details:',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.red,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        error,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.black87,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    // This will restart the app when the user presses it
                    // For now, they need to restart the app manually
                  },
                  icon: const Icon(Icons.refresh, color: Colors.white),
                  label: const Text(
                    'Try Again',
                    style: TextStyle(fontSize: 16, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildFixItem(String number, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: Colors.blue,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.black87,
              ),
            ),
          ),
        ),
      ],
    );
  }
}