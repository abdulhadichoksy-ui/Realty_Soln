import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../app/services/auth_service.dart';
import 'complete_profile_screen.dart';
import 'main_dashboard_shell.dart';
import 'pending_approval_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    print("DEBUG: HomeScreen build called");
    // Get the current authenticated user from FirebaseAuth.
    final User? user = FirebaseAuth.instance.currentUser;

    // This is a fallback safety check. The AuthGate should prevent this screen
    // from ever being built if the user is null.
    if (user == null) {
      print("DEBUG: HomeScreen - No user found, showing error");
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.background,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text("An error occurred. No user is signed in."),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => AuthService().signOut(),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text("Sign Out"),
              ),
            ],
          ),
        ),
      );
    }

    print("DEBUG: HomeScreen - User found: ${user.uid}");
    
    // We use a StreamBuilder to listen for real-time updates to the user's document.
    // This is powerful: if an admin changes a user's role, their UI will update instantly
    // on their next app open without needing to log out and back in.
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
      builder: (context, snapshot) {
        print("DEBUG: HomeScreen StreamBuilder - ConnectionState: ${snapshot.connectionState}, HasData: ${snapshot.hasData}, HasError: ${snapshot.hasError}");
        
        // --- 1. Handle Connection & Error States ---
        if (snapshot.connectionState == ConnectionState.waiting) {
          print("DEBUG: HomeScreen - Waiting for Firestore data...");
          return Scaffold(
            backgroundColor: Theme.of(context).colorScheme.background,
            body: Center(
              child: CircularProgressIndicator(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          print("DEBUG: HomeScreen - Error fetching user data: ${snapshot.error}");
          return Scaffold(
            backgroundColor: Theme.of(context).colorScheme.background,
            body: Center(child: Text("Error fetching user data: ${snapshot.error}")),
          );
        }

        // --- 2. Logic: Route User Based on Profile Completeness ---
        
        // If the user's document doesn't exist in Firestore OR if the 'role' field is missing/null,
        // it means their profile setup is not complete.
        final data = snapshot.data?.data() as Map<String, dynamic>?;
        print("DEBUG: HomeScreen - User data exists: ${snapshot.data?.exists}, Role: ${data?['role']}");
        
        if (!snapshot.hasData || !snapshot.data!.exists || data?['role'] == null) {
          print("DEBUG: HomeScreen - Profile incomplete, navigating to CompleteProfileScreen");
          // Therefore, we must direct them to the CompleteProfileScreen.
          return const CompleteProfileScreen();
        }
        
        // --- 3. Check Admin Approval ---
        
        // Robustly parse isApproved
        bool isApproved = false;
        final rawApproved = data?['isApproved'];
        if (rawApproved is bool) {
          isApproved = rawApproved;
        } else if (rawApproved is String) {
          isApproved = rawApproved.toLowerCase() == 'true';
        }

        final email = data?['email'] ?? '';
        final role = data?['role'] ?? '';

        // SUPER ADMIN EXCEPTION: 'admin@gmail.com' always bypasses approval
        // Also allow admins to bypass if the field is missing (backward compatibility)
        if (email == 'admin@gmail.com' || (role == 'admin' && rawApproved == null)) {
          isApproved = true;
        }

        if (!isApproved) {
          print("DEBUG: HomeScreen - Account pending approval, navigating to PendingApprovalScreen");
          return const PendingApprovalScreen();
        }
        
        // --- 4. Success State ---
        print("DEBUG: HomeScreen - Profile complete and approved, loading MainDashboardShell");

        // If we have the user's data and their role is set, we can show the main app.
        final userData = snapshot.data!.data() as Map<String, dynamic>;
        
        // We pass the complete user data to the MainDashboardShell, which will then
        // build the appropriate UI for that specific user.
        return MainDashboardShell(userData: userData);
      },
    );
  }
}