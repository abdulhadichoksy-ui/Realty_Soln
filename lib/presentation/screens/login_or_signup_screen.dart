import 'package:flutter/material.dart';
import 'login_screen.dart';

class LoginOrSignUpScreen extends StatelessWidget {
  const LoginOrSignUpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // This screen's only responsibility is now to show the LoginScreen.
    // All the page toggling logic has been removed.
    return const LoginScreen();
  }
}