import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:realty_soln/app/services/logging_service.dart';
import 'package:realty_soln/app/services/auth_service.dart';
import 'package:realty_soln/presentation/screens/documents_screen.dart';
import 'package:realty_soln/presentation/screens/add_property_screen.dart';
import 'package:realty_soln/presentation/screens/link_tenant_screen.dart';
import 'package:intl/intl.dart';

class AdminUserDetailScreen extends StatefulWidget {
  final String userId;
  final Map<String, dynamic> userData;

  const AdminUserDetailScreen({
    super.key,
    required this.userId,
    required this.userData,
  });

  @override
  State<AdminUserDetailScreen> createState() => _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends State<AdminUserDetailScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final LoggingService _loggingService = LoggingService();
  final AuthService _authService = AuthService();
  
  late Map<String, dynamic> _userData;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _userData = widget.userData;
    // Ensure ID is in data for easier passing
    if (!_userData.containsKey('uid')) {
      _userData['uid'] = widget.userId;
    }
  }

  Future<void> _refreshUserData() async {
    final doc = await FirebaseFirestore.instance.collection('users').doc(widget.userId).get();
    if (doc.exists) {
      setState(() {
        _userData = doc.data()!;
        _userData['uid'] = doc.id;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final String role = _userData['role'] ?? 'User';
    final String name = _userData['fullName'] ?? 'Unknown User';
    final String email = _userData['email'] ?? 'No Email';
    
    // Parse isApproved
    bool isApproved = false;
    final rawApproved = _userData['isApproved'];
    if (rawApproved is bool) {
      isApproved = rawApproved;
    } else if (rawApproved is String) {
      isApproved = rawApproved.toLowerCase() == 'true';
    }

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('User Details'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.black,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
        child: Column(
          children: [
            _buildProfileCard(context, name, email, role, isApproved),
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),
            Text("Management", style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: Colors.grey[700])),
            const SizedBox(height: 16),
            _buildActionCard(
              context,
              icon: Icons.folder_shared_rounded,
              title: "Documents",
              subtitle: "Manage contracts, IDs, etc.",
              color: Colors.blue.shade100,
              iconColor: Colors.blue.shade700,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => DocumentsScreen(
                      userData: {'role': 'Admin', 'uid': 'admin_uid'},
                      firestoreService: _firestoreService,
                      targetUserId: widget.userId,
                      targetUserName: name,
                      targetUserRole: role,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            if (role.toLowerCase() == 'landlord') ...[
              _buildActionCard(
                context,
                icon: Icons.apartment_rounded,
                title: "Properties",
                subtitle: "Add or edit properties",
                color: Colors.orange.shade100,
                iconColor: Colors.orange.shade800,
                onTap: () => _showLandlordProperties(context),
              ),
              const SizedBox(height: 16),
            ],
              if (role.toLowerCase() == 'tenant') ...[
              _buildActionCard(
                context,
                icon: Icons.link_rounded,
                title: "Tenancy Link",
                subtitle: "Link to a property",
                color: Colors.green.shade100,
                iconColor: Colors.green.shade800,
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => LinkTenantScreen(tenantData: _userData),
                    ),
                  );
                  _refreshUserData();
                },
              ),
              const SizedBox(height: 16),
              _buildActionCard(
                context,
                icon: Icons.vpn_key_rounded,
                title: "Linked Properties",
                subtitle: "View rented properties",
                color: Colors.teal.shade100,
                iconColor: Colors.teal.shade800,
                onTap: () => _showTenantProperties(context),
              ),
              const SizedBox(height: 16),
            ],
            const Divider(),
            const SizedBox(height: 16),
            Text("System Actions", style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: Colors.grey[700])),
            const SizedBox(height: 16),
            _buildSystemActionTile(
              context,
              icon: isApproved ? Icons.block : Icons.check_circle,
              title: isApproved ? "Revoke Approval" : "Approve User",
              color: isApproved ? Colors.orange : Colors.green,
              onTap: () async {
                 if (isApproved) {
                   await _revokeApproval();
                 } else {
                   await _approveUser();
                 }
              },
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  // ... (existing _buildProfileCard and other widgets) ...

  // --- UI Builders ---

  Widget _buildProfileCard(BuildContext context, String name, String email, String role, bool isApproved) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: Colors.grey.shade200,
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : 'U',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            name,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87),
            textAlign: TextAlign.center,
          ),
          Text(
            email,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  role.toUpperCase(),
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue, fontSize: 12),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isApproved ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Icon(isApproved ? Icons.check_circle : Icons.pending, size: 14, color: isApproved ? Colors.green : Colors.orange),
                    const SizedBox(width: 4),
                    Text(
                      isApproved ? "APPROVED" : "PENDING",
                      style: TextStyle(fontWeight: FontWeight.bold, color: isApproved ? Colors.green : Colors.orange, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (role.toLowerCase() == 'vendor') ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            const Text( "Vendor Details", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black54)),
            const SizedBox(height: 12),
            _buildVendorTypeSection(),
            const SizedBox(height: 16),
            _buildVendorTagsSection(),
          ],
        ],
      ),
    );
  }

  Widget _buildVendorTagsSection() {
    final Set<String> tagSet = {};
    void addTags(dynamic data) {
      if (data is List) {
        tagSet.addAll(data.map((e) => e.toString()));
      } else if (data is String) {
        tagSet.add(data);
      }
    }
    addTags(_userData['tags']);
    addTags(_userData['specialization']);
    final List<String> currentTags = tagSet.toList();

    final List<String> availableTags = ['Plumber', 'Electrician', 'HVAC Technician', 'Handyman', 'General', 'Cleaner', 'Security Specialist', 'Painter', 'Pest Control'];
    
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.tag_rounded, size: 16, color: Colors.blue.shade600),
              const SizedBox(width: 8),
              const Text(
                "Service Tags",
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 10,
            children: availableTags.map((tag) {
              final isSelected = currentTags.contains(tag);
              return FilterChip(
                label: Text(tag, style: TextStyle(
                  fontSize: 12, 
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? Colors.blue.shade700 : Colors.black87
                )),
                selected: isSelected,
                onSelected: (selected) => _updateVendorTags(tag, selected),
                selectedColor: Colors.blue.withOpacity(0.1),
                checkmarkColor: Colors.blue.shade700,
                backgroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: isSelected ? Colors.blue.shade300 : Colors.grey.shade300),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Future<void> _updateVendorTags(String tag, bool add) async {
    setState(() => _isLoading = true);
    try {
      final List<dynamic> currentTags = List.from(_userData['tags'] is List ? _userData['tags'] : []);
      if (add) {
        if (!currentTags.contains(tag)) currentTags.add(tag);
      } else {
        currentTags.remove(tag);
      }

      await FirebaseFirestore.instance.collection('users').doc(widget.userId).update({
        'tags': currentTags,
      });

      await _refreshUserData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error updating tags: $e'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildVendorTypeSection() {
    final String? currentType = _userData['vendorType'];
    
    // If it's already set, show read-only label
    if (currentType != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.blue.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.blue.withOpacity(0.3)),
        ),
        child: Text(
          currentType,
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
        ),
      );
    }

    // If it's null, allow the admin to set it for the first time
    return Column(
      children: [
        const Text(
          "Select Vendor Type (Immutable once set)",
          style: TextStyle(fontSize: 11, color: Colors.orange, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildTypeChip('In-house', false),
            const SizedBox(width: 12),
            _buildTypeChip('Third-party', false),
          ],
        ),
      ],
    );
  }

  Widget _buildTypeChip(String type, bool isSelected) {
    return ChoiceChip(
      label: Text(type),
      selected: isSelected,
      onSelected: (bool selected) {
        if (selected) {
          _updateVendorType(type);
        }
      },
      selectedColor: Colors.blue.shade100,
      labelStyle: TextStyle(
        color: isSelected ? Colors.blue.shade700 : Colors.black54,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }

  Future<void> _updateVendorType(String type) async {
    setState(() => _isLoading = true);
    try {
      final String tag = type == 'In-house' ? 'inhouse' : 'third-party';
      final List<dynamic> currentTags = List.from(_userData['tags'] is List ? _userData['tags'] : []);
      
      // Ensure we don't have conflicting type tags
      currentTags.remove('inhouse');
      currentTags.remove('third-party');
      if (!currentTags.contains(tag)) currentTags.add(tag);

      await FirebaseFirestore.instance.collection('users').doc(widget.userId).update({
        'vendorType': type,
        'tags': currentTags,
      });
      
      await _loggingService.logActivity(
        action: 'Vendor Type Set',
        details: 'Set vendor type to $type for ${widget.userId}',
        category: 'User',
        performedBy: 'Admin',
        relatedEntityId: widget.userId,
      );
      
      await _refreshUserData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Vendor type set to $type')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }


  Widget _buildActionCard(BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
             BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Text(subtitle, style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.grey.shade300),
          ],
        ),
      ),
    );
  }

  Widget _buildSystemActionTile(BuildContext context, {
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      trailing: Icon(Icons.chevron_right, color: Colors.grey.shade400),
    );
  }

  // --- Logic Methods ---


  Future<void> _showTenantProperties(BuildContext context) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: const BoxDecoration(
          color: Color(0xFFF8F9FB),
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          children: [
            // Handle
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 16, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Rented Properties", 
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF1A1D1E)),
                      ),
                      Text(
                        "Currently linked properties",
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context), 
                    icon: Icon(Icons.close_rounded, color: Colors.grey.shade400),
                  ),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _firestoreService.getPropertiesForTenant(widget.userId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 20),
                              ],
                            ),
                            child: Icon(Icons.vpn_key_off_rounded, size: 48, color: Colors.grey.shade300),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            "No active rentals", 
                            style: TextStyle(color: Colors.grey.shade400, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    );
                  }
                  
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: snapshot.data!.docs.length,
                    itemBuilder: (context, index) {
                      final doc = snapshot.data!.docs[index];
                      final data = doc.data() as Map<String, dynamic>;
                      
                      String displayAddress = "";
                      if (data['streetName'] != null && data['city'] != null) {
                         displayAddress = "${data['streetName']}, ${data['city']}";
                      } else {
                         displayAddress = data['address'] ?? data['locationCoordinates'] ?? 'No Address Data';
                      }

                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            children: [
                              Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: Colors.teal.withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(Icons.home_rounded, color: Colors.teal, size: 24),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      data['name'] ?? 'Property', 
                                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF1A1D1E)),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      displayAddress,
                                      style: TextStyle(color: Colors.grey.shade500, fontSize: 13, fontWeight: FontWeight.w500),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showLandlordProperties(BuildContext context) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Color(0xFFF8F9FB),
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          children: [
            // Handle
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 16, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Owned Properties", 
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF1A1D1E)),
                      ),
                      Text(
                        "Manage list of assets",
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context), 
                    icon: Icon(Icons.close_rounded, color: Colors.grey.shade400),
                  ),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _firestoreService.getPropertiesForLandlord(widget.userId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 20),
                              ],
                            ),
                            child: Icon(Icons.apartment_rounded, size: 48, color: Colors.grey.shade300),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            "No properties registered", 
                            style: TextStyle(color: Colors.grey.shade400, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    );
                  }
                  
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: snapshot.data!.docs.length,
                    itemBuilder: (context, index) {
                      final doc = snapshot.data!.docs[index];
                      final data = doc.data() as Map<String, dynamic>;
                      
                      // Address Logic: Prefer Street + City, fall back to address or coordinates
                      String displayAddress = "";
                      if (data['streetName'] != null && data['city'] != null) {
                         displayAddress = "${data['streetName']}, ${data['city']}";
                      } else {
                         displayAddress = data['address'] ?? data['locationCoordinates'] ?? 'No Address Data';
                      }

                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                               Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => AddPropertyScreen(
                                    landlordId: widget.userId,
                                    propertyId: doc.id,
                                    initialData: data,
                                  ),
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(24),
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Container(
                                    width: 50,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: Colors.blue.withOpacity(0.05),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: const Icon(Icons.home_work_rounded, color: Colors.blue, size: 24),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          data['name'] ?? 'Property', 
                                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF1A1D1E)),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          displayAddress,
                                          style: TextStyle(color: Colors.grey.shade500, fontSize: 13, fontWeight: FontWeight.w500),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.edit_note_rounded, color: Colors.grey.shade400),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AddPropertyScreen(landlordId: widget.userId),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text(
                    "Register Property",
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, letterSpacing: 0.5),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1A1D1E),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    elevation: 0,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Future<void> _approveUser() async {
    setState(() => _isLoading = true);
    await FirebaseFirestore.instance.collection('users').doc(widget.userId).update({'isApproved': true});
    await _loggingService.logActivity(
      action: 'Values Approved',
      details: 'Approved user ${widget.userId}',
      category: 'User',
      performedBy: 'Admin',
      relatedEntityId: widget.userId,
    );
    await _refreshUserData();
    setState(() => _isLoading = false);
  }

  Future<void> _revokeApproval() async {
    final email = _userData['email'] ?? '';
    if (email == 'admin@gmail.com') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Super Admin account cannot be revoked.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    await FirebaseFirestore.instance.collection('users').doc(widget.userId).update({'isApproved': false});
     await _loggingService.logActivity(
      action: 'Approval Revoked',
      details: 'Revoked user ${widget.userId}',
      category: 'User',
      performedBy: 'Admin',
      relatedEntityId: widget.userId,
    );
    await _refreshUserData();
    setState(() => _isLoading = false);
  }
  

  Future<void> _showDeleteConfirmation(BuildContext context) async {
    final email = _userData['email'] ?? '';
    final role = _userData['role'] ?? '';
    final name = _userData['fullName'] ?? 'User';

    // 1. Super Admin Protection
    if (email == 'admin@gmail.com') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Super Admin account cannot be deleted.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // 2. Landlord Protection (Hard Block)
    if (role.toLowerCase() == 'landlord') {
      final stats = await _firestoreService.getLandlordStats(widget.userId);
      final propertyCount = stats['properties'] ?? 0;

      if (propertyCount > 0) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Deletion Blocked'),
            content: Text(
              '$name has $propertyCount active properties. '
              'You must manually reassign or delete these properties via Property Management before deleting this account.'
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }
    }

    // 3. Tenant Protection (Hard Block)
    if (role.toLowerCase() == 'tenant') {
      final isLinked = await _firestoreService.isTenantLinked(widget.userId);
      if (isLinked) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Deletion Blocked'),
            content: Text(
              '$name is currently linked to a property. '
              'Please go to Property Management and unlink this tenant before deleting the account.'
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }
    }

    // 4. Standard Delete Confirmation
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete User'),
        content: const Text('Are you sure? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await _authService.deleteUserByAdmin(widget.userId);
                if (mounted) Navigator.pop(context); // Exit detail screen
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
