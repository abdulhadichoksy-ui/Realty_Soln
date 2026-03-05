import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'home_screen.dart';
import 'login_or_signup_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    print("DEBUG: AuthGate build called");
    return Scaffold(
      // Using a Scaffold to provide a consistent background color during transitions.
      backgroundColor: Theme.of(context).colorScheme.background,
      body: StreamBuilder<User?>(
        // This stream listens to real-time changes in the user's authentication state.
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          // --- Authentication Logic ---
          print("DEBUG: AuthGate StreamBuilder - ConnectionState: ${snapshot.connectionState}, HasData: ${snapshot.hasData}");

          // While the stream is connecting, we can show a loading indicator.
          if (snapshot.connectionState == ConnectionState.waiting) {
            print("DEBUG: AuthGate - Showing loading indicator (waiting for auth state)");
            return const Center(child: CircularProgressIndicator());
          }

          // If the snapshot has data, it means the user is logged in.
          if (snapshot.hasData) {
            print("DEBUG: AuthGate - User is logged in, navigating to HomeScreen");
            // So, we direct them to the main HomeScreen.
            return const HomeScreen();
          } else {
            print("DEBUG: AuthGate - User is not logged in, showing LoginOrSignUpScreen");
            // If there's no data, the user is not logged in.
            // We show them the LoginOrSignUpScreen to let them sign in or register.
            return const LoginOrSignUpScreen();
          }
        },
      ),
    );
  }
}