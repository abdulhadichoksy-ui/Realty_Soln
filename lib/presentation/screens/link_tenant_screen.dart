import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';

class LinkTenantScreen extends StatefulWidget {
  final Map<String, dynamic> tenantData;

  const LinkTenantScreen({super.key, required this.tenantData});

  @override
  State<LinkTenantScreen> createState() => _LinkTenantScreenState();
}

class _LinkTenantScreenState extends State<LinkTenantScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final _formKey = GlobalKey<FormState>();
  
  String? _selectedLandlordId;
  String? _selectedPropertyId;
  List<Map<String, dynamic>> _landlords = [];
  List<Map<String, dynamic>> _properties = [];
  bool _isLoading = false;
  bool _isLoadingLandlords = true;
  File? _selectedContract;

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

  @override
  void initState() {
    super.initState();
    _selectedLandlordId = widget.tenantData['landlordId'];
    _selectedPropertyId = widget.tenantData['propertyId'];
    if (_selectedLandlordId != null) {
      _loadPropertiesForLandlord(_selectedLandlordId!);
    }
    _loadLandlords();
  }

  // Helper for safe label lookup
  String _getLandlordName(String id) {
    try {
      return _landlords.firstWhere((l) => l['uid'] == id)['fullName'];
    } catch (_) {
      return 'Loading...';
    }
  }

  String _getLandlordEmail(String id) {
    try {
      return _landlords.firstWhere((l) => l['uid'] == id)['email'];
    } catch (_) {
      return '';
    }
  }

  String _getPropertyName(String id) {
    try {
      return _properties.firstWhere((p) => p['propertyId'] == id)['name'];
    } catch (_) {
      return 'Loading...';
    }
  }

  String _getPropertySubline(String id) {
    try {
      final p = _properties.firstWhere((p) => p['propertyId'] == id);
      return 'Unit ${p['unitNumber']} - ${p['city']}';
    } catch (_) {
      return '';
    }
  }

  Future<void> _loadLandlords() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'Landlord')
          .get();

      setState(() {
        _landlords = snapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'uid': doc.id,
            'fullName': data['fullName'] ?? 'Unknown',
            'email': data['email'] ?? '',
          };
        }).toList();
        _isLoadingLandlords = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingLandlords = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading landlords: $e')),
        );
      }
    }
  }

  Future<void> _loadPropertiesForLandlord(String landlordId) async {
    setState(() {
      _properties = [];
      _selectedPropertyId = null;
    });

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('properties')
          .where('landlordId', isEqualTo: landlordId)
          .get();

      setState(() {
        _properties = snapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'propertyId': doc.id,
            'name': data['name'] ?? 'Unknown Property',
            'unitNumber': data['unitNumber'] ?? '',
            'city': data['city'] ?? '',
            'status': data['status'] ?? 'vacant',
          };
        }).toList();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading properties: $e')),
        );
      }
    }
  }

  Future<void> _linkTenant() async {
    if (_selectedLandlordId == null || _selectedPropertyId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select both landlord and property')),
      );
      return;
    }

    if (_selectedContract == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please upload the tenancy contract')),
      );
      return;
    }

    // Safety check for occupied property
    try {
      final selectedProp = _properties.firstWhere((p) => p['propertyId'] == _selectedPropertyId);
      if (selectedProp['status'] == 'occupied') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selected property is occupied. Please choose another.')),
        );
        return;
      }
    } catch (_) {
      // Property not found in list, might handle or ignore
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Check for handover audit
      final handoverAudit = await _firestoreService.getLatestConditionAudit(_selectedPropertyId!, 'handover');
      
      if (handoverAudit == null) {
        // Show warning but allow proceeding
        final proceed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Missing Handover Sheet'),
            content: const Text(
              'A handover condition report has not been uploaded for this property yet. '
              'It is recommended to record the property condition before linking a tenant. '
              'Do you want to proceed regardless?'
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('CANCEL'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('PROCEED'),
              ),
            ],
          ),
        );

        if (proceed != true) {
          setState(() => _isLoading = false);
          return;
        }
      }

      // Upload Contract
      final contractUrl = await _firestoreService.uploadTenancyContract(_selectedContract!);

      // Calculate Lease Dates
      final now = DateTime.now();
      final leaseStartDate = now;
      final leaseEndDate = DateTime(now.year + 1, now.month, now.day);
      final renewalReminderDate = leaseEndDate.subtract(const Duration(days: 90));

      // Update property to mark as occupied and link tenant
      final batch = FirebaseFirestore.instance.batch();
      
      final propertyRef = FirebaseFirestore.instance.collection('properties').doc(_selectedPropertyId);
      batch.update(propertyRef, {
        'tenantId': widget.tenantData['uid'],
        'status': 'occupied',
        'tenancyContractUrl': contractUrl,
        'tenancyStatus': 'approved',
        'tenancyApprovedAt': FieldValue.serverTimestamp(),
        'leaseStartDate': Timestamp.fromDate(leaseStartDate),
        'leaseEndDate': Timestamp.fromDate(leaseEndDate),
        'renewalReminderDate': Timestamp.fromDate(renewalReminderDate),
      });

      // Also update tenant user if needed (seems redundant if property has tenantId, but keeping consistent)
      final userRef = FirebaseFirestore.instance.collection('users').doc(widget.tenantData['uid']);
      batch.update(userRef, {
        'propertyId': _selectedPropertyId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tenant linked successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true); // Return true to indicate success
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error linking tenant: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildSelectionCard({
    required String label,
    required String subtitle,
    required IconData icon,
    required VoidCallback? onTap,
    bool isEnabled = true,
  }) {
    return Material(
      color: isEnabled ? Colors.grey.shade200 : Colors.grey.shade100, // Darker gray background
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(icon, color: isEnabled ? Colors.grey.shade700 : Colors.grey, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label, 
                      style: TextStyle(
                        fontWeight: FontWeight.w700, 
                        fontSize: 14,
                        color: isEnabled ? const Color(0xFF1A1D1E) : Colors.grey,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle, 
                        style: TextStyle(
                          color: Colors.grey.shade600, 
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              Icon(Icons.unfold_more_rounded, color: Colors.grey.shade600, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showLandlordSelector() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        padding: const EdgeInsets.symmetric(vertical: 32),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          children: [
            const Text(
              "Select Landlord", 
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF1A1D1E)),
            ),
            const SizedBox(height: 8),
            Text(
              "Assign an owner to this tenant",
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 32),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                itemCount: _landlords.length,
                itemBuilder: (context, index) {
                  final landlord = _landlords[index];
                  final isSelected = _selectedLandlordId == landlord['uid'];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: isSelected ? Colors.blue.withOpacity(0.05) : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        onTap: () => Navigator.pop(context, landlord['uid']),
                        borderRadius: BorderRadius.circular(20),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: isSelected ? Colors.blue : Colors.white,
                                radius: 20,
                                child: Text(
                                  landlord['fullName'][0].toUpperCase(),
                                  style: TextStyle(
                                    color: isSelected ? Colors.white : Colors.blue,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      landlord['fullName'], 
                                      style: TextStyle(
                                        color: isSelected ? Colors.blue : const Color(0xFF1A1D1E), 
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    Text(
                                      landlord['email'],
                                      style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                const Icon(Icons.check_circle_rounded, color: Colors.blue, size: 24),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (result != null) {
      setState(() {
        _selectedLandlordId = result;
        _loadPropertiesForLandlord(result);
      });
    }
  }

  Future<void> _showPropertySelector() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        padding: const EdgeInsets.symmetric(vertical: 32),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          children: [
            const Text(
              "Select Property", 
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF1A1D1E)),
            ),
            const SizedBox(height: 8),
            Text(
              "Pick an available asset",
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 32),
            Expanded(
              child: _properties.isEmpty 
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.home_work_outlined, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        Text("No properties found", style: TextStyle(color: Colors.grey.shade400)),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: _properties.length,
                    itemBuilder: (context, index) {
                      final property = _properties[index];
                      final isSelected = _selectedPropertyId == property['propertyId'];
                      final isOccupied = property['status'] == 'occupied';
                      
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Material(
                          color: isOccupied 
                              ? Colors.grey.shade200 
                              : (isSelected ? Colors.blue.withOpacity(0.05) : Colors.grey.shade50),
                          borderRadius: BorderRadius.circular(20),
                          child: InkWell(
                            onTap: isOccupied 
                                ? () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('This property is already occupied'),
                                        duration: Duration(seconds: 1),
                                      ),
                                    );
                                  }
                                : () => Navigator.pop(context, property['propertyId']),
                            borderRadius: BorderRadius.circular(20),
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: isSelected ? Colors.blue : Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.home_rounded, 
                                      color: isSelected ? Colors.white : Colors.grey.shade400,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          property['name'], 
                                          style: TextStyle(
                                            color: isSelected ? Colors.blue : const Color(0xFF1A1D1E), 
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                          ),
                                        ),
                                        Text(
                                          'Unit ${property['unitNumber']} - ${property['city']}',
                                          style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isOccupied)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        'OCCUPIED',
                                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.orange),
                                      ),
                                    ),
                                  if (isSelected) ...[
                                    const SizedBox(width: 8),
                                    const Icon(Icons.check_circle_rounded, color: Colors.blue, size: 24),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
            ),
          ],
        ),
      ),
    );

    if (result != null) {
      setState(() {
        _selectedPropertyId = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    final bool isAlreadyLinked = widget.tenantData['landlordId'] != null && 
                                  widget.tenantData['propertyId'] != null;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Link Tenant'),
        centerTitle: true,
      ),
      body: _isLoadingLandlords
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Tenant Info Card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: theme.colorScheme.primary.withOpacity(0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.person, 
                                   color: theme.colorScheme.primary, 
                                   size: 32),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.tenantData['fullName'] ?? 'Tenant',
                                      style: textTheme.titleLarge?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      widget.tenantData['email'] ?? '',
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                        ],
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Landlord Selection
                    Text(
                      'Select Landlord',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1A1D1E),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildSelectionCard(
                      label: _selectedLandlordId == null 
                          ? 'Choose a landlord' 
                          : _getLandlordName(_selectedLandlordId!),
                      subtitle: _selectedLandlordId == null 
                          ? 'Assign a primary owner' 
                          : _getLandlordEmail(_selectedLandlordId!),
                      icon: Icons.apartment_rounded,
                      onTap: _showLandlordSelector,
                    ),

                    const SizedBox(height: 24),

                    // Property Selection
                    Text(
                      'Select Property',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1A1D1E),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildSelectionCard(
                      label: _selectedPropertyId == null 
                          ? (_selectedLandlordId == null ? 'Select landlord first' : 'Choose a property')
                          : _getPropertyName(_selectedPropertyId!),
                      subtitle: _selectedPropertyId == null 
                          ? 'Available assets for this landlord' 
                          : _getPropertySubline(_selectedPropertyId!),
                      icon: Icons.home_work_rounded,
                      onTap: _selectedLandlordId == null ? null : _showPropertySelector,
                      isEnabled: _selectedLandlordId != null,
                    ),

                    const SizedBox(height: 24),

                    // Contract Selection
                    Text(
                      'Tenancy Contract',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1A1D1E),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildSelectionCard(
                      label: _selectedContract != null 
                          ? _selectedContract!.path.split('/').last 
                          : 'Upload Contract',
                      subtitle: _selectedContract != null 
                          ? 'Tap to change file' 
                          : 'Required (PDF, JPG, PNG)',
                      icon: Icons.description_rounded,
                      onTap: _pickContract,
                      isEnabled: true,
                    ),

                    const SizedBox(height: 32),

                    // Link Button
                    ElevatedButton(
                      onPressed: _isLoading ? null : _linkTenant,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              'LINK TENANT',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
