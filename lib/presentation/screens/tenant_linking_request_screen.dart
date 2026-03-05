import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'package:realty_soln/app/services/firestore_service.dart';

class TenantLinkingRequestScreen extends StatefulWidget {
  final String propertyId;
  final String landlordId;
  final String propertyName;

  const TenantLinkingRequestScreen({
    super.key,
    required this.propertyId,
    required this.landlordId,
    required this.propertyName,
  });

  @override
  State<TenantLinkingRequestScreen> createState() => _TenantLinkingRequestScreenState();
}

class _TenantLinkingRequestScreenState extends State<TenantLinkingRequestScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  File? _selectedContract;
  Map<String, dynamic>? _foundTenant;
  bool _hasSearched = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _searchTenant() async {
    if (_emailController.text.trim().isEmpty) return;

    setState(() {
      _isLoading = true;
      _hasSearched = true;
      _foundTenant = null;
    });

    try {
      final user = await _firestoreService.getUserByEmail(_emailController.text.trim());
      
      if (user != null && (user['role'] == 'Tenant' || user['role'] == 'tenant')) {
        // Check if already linked
        final isLinked = await _firestoreService.isTenantLinked(user['uid']);
        if (isLinked) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('This tenant is already linked to another property.')),
            );
          }
        } else {
          setState(() {
            _foundTenant = user;
          });
        }
      } else if (user != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('User found but is a ${user['role']}, not a Tenant.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error searching tenant: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pickContract() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );

      if (result != null) {
        setState(() {
          _selectedContract = File(result.files.single.path!);
        });
      }
    } catch (e) {
      print('Error picking file: $e');
    }
  }

  Future<void> _submitRequest() async {
    if (_foundTenant == null || _selectedContract == null) return;

    setState(() => _isLoading = true);

    try {
      // 1. Upload Contract
      final contractUrl = await _firestoreService.uploadTenancyContract(_selectedContract!);

      // 2. Submit Request
      await _firestoreService.requestTenantLink(
        propertyId: widget.propertyId,
        landlordId: widget.landlordId,
        tenantId: _foundTenant!['uid'],
        contractUrl: contractUrl,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Linking request submitted for Admin approval.')),
        );
        Navigator.pop(context, true); // Return success
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error submitting request: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Link Tenant')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Link Tenant to ${widget.propertyName}',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Search for a tenant by email and upload the tenancy contract to request linking.',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 24),

              // Search Section
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _emailController,
                      decoration: const InputDecoration(
                        labelText: 'Tenant Email',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.search,
                      onFieldSubmitted: (_) => _searchTenant(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _searchTenant,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    ),
                    child: _isLoading 
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('SEARCH'),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Search Result
              if (_hasSearched && _foundTenant == null && !_isLoading)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: Colors.orange),
                      SizedBox(width: 8),
                      Expanded(child: Text('Tenant not found or not eligible.')),
                    ],
                  ),
                ),

              if (_foundTenant != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Colors.green,
                        child: Text(_foundTenant!['fullName'][0].toUpperCase(), style: const TextStyle(color: Colors.white)),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _foundTenant!['fullName'],
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            Text(_foundTenant!['email']),
                          ],
                        ),
                      ),
                      const Icon(Icons.check_circle, color: Colors.green),
                    ],
                  ),
                ),

              const SizedBox(height: 32),

              // Contract Upload Section
              const Text(
                'Tenancy Contract',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: _pickContract,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 150,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _selectedContract != null ? Colors.blue : Colors.grey.shade300,
                      width: 2,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _selectedContract != null ? Icons.description : Icons.cloud_upload_outlined,
                        size: 48,
                        color: _selectedContract != null ? Colors.blue : Colors.grey,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _selectedContract != null 
                            ? _selectedContract!.path.split('/').last
                            : 'Tap to upload Contract (PDF/Image)',
                        style: TextStyle(
                          color: _selectedContract != null ? Colors.blue : Colors.grey.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 48),

              // Submit Button
              ElevatedButton(
                onPressed: (_foundTenant != null && _selectedContract != null && !_isLoading) 
                    ? _submitRequest 
                    : null,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade300,
                ),
                child: _isLoading
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white))
                    : const Text('SUBMIT FOR APPROVAL', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
