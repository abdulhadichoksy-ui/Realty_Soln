// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:flutter/gestures.dart';
// import 'package:flutter/material.dart';
// import '../../app/services/auth_service.dart';

// class SignUpScreen extends StatefulWidget {
//   final void Function()? onTap;
//   const SignUpScreen({super.key, required this.onTap});

//   @override
//   State<SignUpScreen> createState() => _SignUpScreenState();
// }

// class _SignUpScreenState extends State<SignUpScreen> {
//   final AuthService _authService = AuthService();
//   final TextEditingController _nameController = TextEditingController();
//   final TextEditingController _emailController = TextEditingController();
//   final TextEditingController _passwordController = TextEditingController();
//   final TextEditingController _confirmPasswordController = TextEditingController();

//   bool _isLoading = false;

//   @override
//   void dispose() {
//     _nameController.dispose();
//     _emailController.dispose();
//     _passwordController.dispose();
//     _confirmPasswordController.dispose();
//     super.dispose();
//   }

//   void _showErrorSnackBar(String message) {
//     if (!mounted) return;
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text(message),
//         backgroundColor: Colors.red,
//         behavior: SnackBarBehavior.floating,
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
//         margin: const EdgeInsets.all(16),
//       ),
//     );
//   }
  
//   void _signUp() async {
//     if (_nameController.text.trim().isEmpty) {
//       _showErrorSnackBar("Please enter your full name.");
//       return;
//     }
//     if (_passwordController.text != _confirmPasswordController.text) {
//       _showErrorSnackBar("Passwords do not match.");
//       return;
//     }
//     if (_passwordController.text.length < 6) {
//       _showErrorSnackBar("Password must be at least 6 characters long.");
//       return;
//     }

//     setState(() { _isLoading = true; });

//     try {
//       await _authService.signUpWithEmail(
//         fullName: _nameController.text.trim(),
//         email: _emailController.text.trim(),
//         password: _passwordController.text.trim(),
//       );
//       // AuthGate will handle navigation automatically.
//     } on FirebaseAuthException catch (e) {
//       _showErrorSnackBar(e.message ?? "An unknown error occurred.");
//     } finally {
//       if (mounted) {
//         setState(() { _isLoading = false; });
//       }
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     final textTheme = Theme.of(context).textTheme;

//     return Scaffold(
//       // The AppBar now follows the new, clean theme.
//       appBar: AppBar(
//         // The back button is automatically handled by Flutter's navigation.
//         leading: IconButton(
//           icon: const Icon(Icons.arrow_back_ios_new_rounded),
//           onPressed: widget.onTap,
//         ),
//       ),
//       backgroundColor: Theme.of(context).colorScheme.background,
//       body: SafeArea(
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.symmetric(horizontal: 24.0),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.stretch,
//             children: [
//               // --- HEADER ---
//               Text(
//                 'Create Account',
//                 textAlign: TextAlign.center,
//                 style: textTheme.headlineLarge,
//               ),
//               const SizedBox(height: 8),
//               Text(
//                 'Let\'s get you started!',
//                 textAlign: TextAlign.center,
//                 style: textTheme.bodyMedium,
//               ),
//               const SizedBox(height: 48),

//               // --- INPUT FIELDS ---
//               TextField(
//                 controller: _nameController,
//                 decoration: const InputDecoration(
//                   hintText: 'Full Name',
//                   prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
//                 ),
//               ),
//               const SizedBox(height: 16),
//               TextField(
//                 controller: _emailController,
//                 keyboardType: TextInputType.emailAddress,
//                 decoration: const InputDecoration(
//                   hintText: 'Email',
//                   prefixIcon: Icon(Icons.email_outlined, size: 20),
//                 ),
//               ),
//               const SizedBox(height: 16),
//               TextField(
//                 controller: _passwordController,
//                 obscureText: true,
//                 decoration: const InputDecoration(
//                   hintText: 'Password',
//                   prefixIcon: Icon(Icons.lock_outline, size: 20),
//                 ),
//               ),
//               const SizedBox(height: 16),
//               TextField(
//                 controller: _confirmPasswordController,
//                 obscureText: true,
//                 decoration: const InputDecoration(
//                   hintText: 'Confirm Password',
//                   prefixIcon: Icon(Icons.lock_reset_outlined, size: 20),
//                 ),
//               ),
//               const SizedBox(height: 32),

//               // --- SIGN UP BUTTON ---
//               ElevatedButton(
//                 onPressed: _isLoading ? null : _signUp,
//                 child: _isLoading
//                     ? const SizedBox(
//                         height: 24,
//                         width: 24,
//                         child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
//                       )
//                     : const Text('CREATE ACCOUNT'),
//               ),
//               const SizedBox(height: 48),
              
//               // --- LOGIN LINK ---
//               Center(
//                 child: RichText(
//                   text: TextSpan(
//                     style: textTheme.bodyMedium,
//                     children: [
//                       const TextSpan(text: "Already have an account? "),
//                       TextSpan(
//                         text: "Login",
//                         style: TextStyle(
//                           color: Theme.of(context).colorScheme.primary,
//                           fontWeight: FontWeight.bold,
//                         ),
//                         recognizer: TapGestureRecognizer()..onTap = widget.onTap,
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//                const SizedBox(height: 24),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }