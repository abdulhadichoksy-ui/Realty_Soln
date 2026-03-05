import 'package:flutter/material.dart';
import '../../app/services/auth_service.dart';

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final AuthService _authService = AuthService();
  String? _selectedRole;
  final List<String> _roles = ['Tenant', 'Landlord', 'Vendor', 'Agency'];
  bool _isLoading = false;

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _saveProfile() async {
    if (_selectedRole == null) {
      _showErrorSnackBar("Please select a role to continue.");
      return;
    }

    setState(() { _isLoading = true; });

    try {
      // --- THIS IS THE FIX ---
      // Calling the correct function name that exists in AuthService.
      await _authService.createUserDocument(role: _selectedRole!);
      
    } catch (e) {
      _showErrorSnackBar("Failed to save profile: ${e.toString()}");
    } finally {
      if (mounted) {
        setState(() { _isLoading = false; });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'One Last Step',
                textAlign: TextAlign.center,
                style: textTheme.headlineLarge,
              ),
              const SizedBox(height: 12),
              Text(
                'Please select your primary role to complete your profile setup.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: 48),

              DropdownButtonFormField<String>(
                value: _selectedRole,
                hint: const Text('I am a...'),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.person_search_outlined, size: 20),
                ),
                items: _roles.map<DropdownMenuItem<String>>((String value) {
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Text(value),
                  );
                }).toList(),
                onChanged: (String? newValue) {
                  setState(() {
                    _selectedRole = newValue;
                  });
                },
              ),
              const SizedBox(height: 32),

              ElevatedButton(
                onPressed: _isLoading ? null : _saveProfile,
                child: _isLoading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                      )
                    : const Text('SAVE & CONTINUE'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}