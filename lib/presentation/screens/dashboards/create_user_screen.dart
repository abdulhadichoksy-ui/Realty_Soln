import 'dart:io';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../app/services/auth_service.dart';
import '../../../app/services/firestore_service.dart';
import '../../widgets/custom_dropdown.dart';

class CreateUserScreen extends StatefulWidget {
  const CreateUserScreen({super.key});

  @override
  State<CreateUserScreen> createState() => _CreateUserScreenState();
}

class _CreateUserScreenState extends State<CreateUserScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService(); // <-- NEW
  final _formKey = GlobalKey<FormState>();

  // Text editing controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  
  // State variables
  String? _selectedRole;
  final List<String> _roles = ['Tenant', 'Landlord', 'Vendor', 'Admin']; 
  List<String> _selectedSpecializations = [];
  final List<String> _specializations = ['Plumber', 'Electrician', 'HVAC Technician', 'Handyman', 'General', 'Cleaner', 'Security Specialist', 'Painter', 'Pest Control'];
  String? _selectedVendorType; // <-- NEW
  File? _tradeLicense; // <-- NEW
  File? _bankDocuments; // <-- NEW
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Future<void> _createUser() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Documents are now optional for admins
    /*
    if (_selectedRole == 'Vendor' && _selectedVendorType == 'Third-party') {
      if (_tradeLicense == null || _bankDocuments == null) {
        _showSnackBar("Please upload both Trade License and Bank Documents for third-party vendors.", isError: true);
        return;
      }
    }
    */

    setState(() { _isLoading = true; });

    try {
      String? tradeLicenseUrl;
      String? bankDocumentsUrl;

      // 1. Upload documents if third-party vendor (and they were actually selected)
      if (_selectedRole == 'Vendor' && _selectedVendorType == 'Third-party') {
        if (_tradeLicense != null) {
          tradeLicenseUrl = await _uploadFile(_tradeLicense!, 'trade_licenses');
        }
        if (_bankDocuments != null) {
          bankDocumentsUrl = await _uploadFile(_bankDocuments!, 'bank_documents');
        }
      }

      // 2. Create user via Cloud Function
      final String? newUid = await _authService.createUserByAdmin(
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
        role: _selectedRole!,
        landlordEmail: null,
        propertyId: null,
        specialization: _selectedRole == 'Vendor' ? _selectedSpecializations : null,
        vendorType: _selectedRole == 'Vendor' ? _selectedVendorType : null,
        tradeLicenseUrl: tradeLicenseUrl,
        bankDocumentsUrl: bankDocumentsUrl,
      );

      // 3. Add to documents collection if uploaded
      if (newUid != null) {
        if (_tradeLicense != null) {
          await _firestoreService.uploadDocument(
            file: _tradeLicense!,
            fileName: _tradeLicense!.path.split('/').last,
            landlordId: '', 
            vendorId: newUid,
          );
        }
        if (_bankDocuments != null) {
          await _firestoreService.uploadDocument(
            file: _bankDocuments!,
            fileName: _bankDocuments!.path.split('/').last,
            landlordId: '',
            vendorId: newUid,
          );
        }
      }

      _showSnackBar("User created successfully!");
      _formKey.currentState?.reset();
      _nameController.clear();
      _emailController.clear();
      _passwordController.clear();
      setState(() {
        _selectedRole = null;
        _selectedVendorType = null;
        _selectedSpecializations = [];
        _tradeLicense = null;
        _bankDocuments = null;
      });

    } on FirebaseFunctionsException catch (e) {
      _showSnackBar(e.message ?? "An unknown Cloud Function error occurred.", isError: true);
    } catch (e) {
      _showSnackBar("An unexpected error occurred: ${e.toString()}", isError: true);
    } finally {
      if (mounted) {
        setState(() { _isLoading = false; });
      }
    }
  }

  Future<String> _uploadFile(File file, String folder) async {
    final fileName = '${const Uuid().v4()}_${file.path.split('/').last}';
    final ref = FirebaseStorage.instance.ref().child(folder).child(fileName);
    await ref.putFile(file);
    return await ref.getDownloadURL();
  }

  Future<void> _pickFile(String type) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );

    if (result != null && result.files.single.path != null) {
      setState(() {
        if (type == 'trade') {
          _tradeLicense = File(result.files.single.path!);
        } else {
          _bankDocuments = File(result.files.single.path!);
        }
      });
    }
  }

  Widget _buildFilePicker({required String label, File? file, required VoidCallback onPick}) {
    return GestureDetector(
      onTap: onPick,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: file != null ? Colors.green : Colors.grey[300]!),
        ),
        child: Row(
          children: [
            Icon(
              file != null ? Icons.check_circle : Icons.upload_file,
              color: file != null ? Colors.green : Colors.grey[600],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  if (file != null)
                    Text(
                      file.path.split('/').last,
                      style: TextStyle(color: Colors.grey[600], fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  else
                    Text(
                      'Tap to upload (PDF, JPG, PNG)',
                      style: TextStyle(color: Colors.grey[400], fontSize: 11),
                    ),
                ],
              ),
            ),
            if (file != null)
              const Icon(Icons.edit_outlined, size: 16, color: Colors.grey)
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Create New User'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(10.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Ticket-Style Role Selection Card
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6), // Outer Grey Background
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // 1. Grey Header (No decoration needed, takes outer color)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          'Role Selection',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ),

                    // 2. White Body (With top rounded corners)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(32),
                          topRight: Radius.circular(32),
                        ),
                      ),
                      child: Column(
                        children: [
                          // Route Visualization
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'NEW',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  Text(
                                    'User',
                                    style: TextStyle(
                                      color: Colors.black.withOpacity(0.5),
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                              
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: Row(
                                    children: [
                                      Expanded(child: _buildDashedLine()),
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF0385EF), // Blue
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          _selectedRole != null ? _getRoleIcon(_selectedRole!) : Icons.person_add,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                      Expanded(child: _buildDashedLine()),
                                    ],
                                  ),
                                ),
                              ),
                              
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    _selectedRole?.toUpperCase() ?? 'SELECT',
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  Text(
                                    'Role',
                                    style: TextStyle(
                                      color: Colors.black.withOpacity(0.5),
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          
                          const SizedBox(height: 24),
                          Divider(color: Colors.grey[200], height: 1),
                          const SizedBox(height: 24),
                          
                          // Horizontal Role List
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: _roles.map((role) {
                                final isSelected = _selectedRole == role;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 16.0),
                                  child: GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _selectedRole = role;
                                      });
                                    },
                                    child: Column(
                                      children: [
                                        AnimatedContainer(
                                          duration: const Duration(milliseconds: 200),
                                          width: 60,
                                          height: 60,
                                          decoration: BoxDecoration(
                                            color: isSelected ? const Color(0xFF0385EF) : const Color(0xFFF3F4F6),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            _getRoleIcon(role),
                                            size: 24,
                                            color: isSelected ? Colors.white : Colors.black54,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          role,
                                          style: textTheme.bodySmall?.copyWith(
                                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                            color: isSelected ? Colors.black : Colors.black54,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 3. Blue Footer
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 20.0),
                      decoration: const BoxDecoration(
                        color: Color(0xFF0385EF),
                        borderRadius: BorderRadius.only(
                          bottomLeft: Radius.circular(32),
                          bottomRight: Radius.circular(32),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildFooterStat('Access', _selectedRole != null ? 'Granted' : 'Pending'),
                          Container(width: 1, height: 30, color: Colors.white.withOpacity(0.3)),
                          _buildFooterStat('Type', _selectedRole ?? 'None'),
                          Container(width: 1, height: 30, color: Colors.white.withOpacity(0.3)),
                          _buildFooterStat('Status', 'Active'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 32),
              
              // Form Fields Section
              Text(
                'User Details',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  hintText: 'Full Name',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (value) => (value == null || value.isEmpty) ? 'Please enter a name.' : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  hintText: 'Email',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (value) => (value == null || !value.contains('@')) ? 'Please enter a valid email.' : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  hintText: 'Password',
                  prefixIcon: Icon(Icons.lock_outline_rounded),
                ),
                validator: (value) => (value == null || value.length < 6) ? 'Password must be at least 6 characters.' : null,
              ),


              if (_selectedRole == 'Vendor') ...[
                const SizedBox(height: 24),
                Text(
                  'Vendor Details',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                CustomDropdown<String>(
                  value: _selectedVendorType,
                  hint: 'Select Vendor Type',
                  label: 'Vendor Type',
                  prefixIcon: Icons.category_outlined,
                  items: const ['In-house', 'Third-party'],
                  itemToString: (value) => value,
                  onChanged: (value) => setState(() {
                    _selectedVendorType = value;
                    if (value == 'In-house') {
                      _tradeLicense = null;
                      _bankDocuments = null;
                    }
                  }),
                  validator: (value) => value == null ? 'Please select a vendor type.' : null,
                ),
                const SizedBox(height: 16),
                Text(
                  'Specializations',
                  style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _specializations.map((spec) {
                    final isSelected = _selectedSpecializations.contains(spec);
                    return FilterChip(
                      label: Text(spec),
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _selectedSpecializations.add(spec);
                          } else {
                            _selectedSpecializations.remove(spec);
                          }
                        });
                      },
                      selectedColor: theme.colorScheme.primary.withOpacity(0.2),
                      checkmarkColor: theme.colorScheme.primary,
                      labelStyle: TextStyle(
                        color: isSelected ? theme.colorScheme.primary : Colors.black87,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    );
                  }).toList(),
                ),
                if (_selectedVendorType == 'Third-party') ...[
                  const SizedBox(height: 24),
                  Text(
                    'Vendor Documents (Optional for Admin)',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildFilePicker(
                    label: 'Trade License',
                    file: _tradeLicense,
                    onPick: () => _pickFile('trade'),
                  ),
                  const SizedBox(height: 12),
                  _buildFilePicker(
                    label: 'Bank Documents',
                    file: _bankDocuments,
                    onPick: () => _pickFile('bank'),
                  ),
                ],
              ],
              
              const SizedBox(height: 32),

              ElevatedButton(
                onPressed: _isLoading || _selectedRole == null ? null : _createUser,
                child: _isLoading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                      )
                    : const Text('CREATE USER'),
              ),
              
              const SizedBox(height: 100),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashedLine() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.constrainWidth();
        const dashWidth = 4.0;
        final dashHeight = 1.0;
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          children: List.generate(dashCount, (_) {
            return SizedBox(
              width: dashWidth,
              height: dashHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.black.withOpacity(0.3)),
              ),
            );
          }),
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
        );
      },
    );
  }

  Widget _buildFooterStat(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.8),
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  IconData _getRoleIcon(String role) {
    switch (role) {
      case 'Admin':
        return Icons.admin_panel_settings_outlined;
      case 'Landlord':
        return Icons.apartment_outlined;
      case 'Tenant':
        return Icons.person_outline;
      case 'Vendor':
        return Icons.engineering_outlined;
      default:
        return Icons.help_outline;
    }
  }
}