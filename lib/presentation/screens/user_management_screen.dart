import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/app/services/auth_service.dart';
import 'package:realty_soln/app/services/logging_service.dart';
import 'package:realty_soln/presentation/screens/link_tenant_screen.dart';
import 'package:realty_soln/presentation/screens/admin_user_detail_screen.dart';
import 'package:realty_soln/app/services/firestore_service.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService(); // Initialize AuthService
  final LoggingService _loggingService = LoggingService();
  final FirestoreService _firestoreService = FirestoreService();
  String _selectedRole = 'All';
  final List<String> _roles = ['All', 'tenant', 'landlord', 'vendor', 'admin'];
  String _searchQuery = '';


  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SafeArea(
        child: Column(
          children: [
            // Header with Back Button and Notification Icon
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.black87),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Text(
                    'User Management',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.notifications_outlined, color: Colors.black87),
                    onPressed: () {
                      // TODO: Navigate to notifications
                    },
                  ),
                ],
              ),
            ),
            
            // Header Section
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: Column(
                children: [
                  // Search Bar
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5E7EB), // Light Grey
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search by name or email...',
                        hintStyle: TextStyle(color: Colors.grey[500]),
                        prefixIcon: Icon(Icons.search, color: Colors.grey[600]),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      ),
                      onChanged: (value) {
                        setState(() {
                          _searchQuery = value.toLowerCase();
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  // Filter Buttons
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _roles.map((role) {
                        final isSelected = _selectedRole == role;
                        
                        IconData getRoleIcon() {
                          switch (role) {
                            case 'All': return Icons.grid_view;
                            case 'admin': return Icons.admin_panel_settings_outlined;
                            case 'landlord': return Icons.apartment_outlined;
                            case 'tenant': return Icons.person_outline;
                            case 'vendor': return Icons.engineering_outlined;
                            default: return Icons.help_outline;
                          }
                        }

                        return Padding(
                          padding: const EdgeInsets.only(right: 12.0),
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _selectedRole = role;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                              decoration: BoxDecoration(
                                color: isSelected ? const Color(0xFF2196F3) : const Color(0xFFE0E0E0),
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    getRoleIcon(),
                                    size: 18,
                                    color: isSelected ? Colors.white : Colors.black87,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    role == 'All' ? 'All' : '${role[0].toUpperCase()}${role.substring(1)}',
                                    style: TextStyle(
                                      color: isSelected ? Colors.white : Colors.black87,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
            
            // Users List
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                // Fetch ALL users simply, no complex queries to avoid index issues.
                stream: _firestore.collection('users').snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Center(child: Text('Error: ${snapshot.error}'));
                  }

                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return const Center(child: Text('No users found'));
                  }

                  // 1. Initial Data
                  var docs = snapshot.data!.docs;
                  
                  // 2. Client-side Filtering
                  final filteredDocs = docs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final role = data['role'] ?? '';
                    final name = (data['fullName'] ?? '').toString().toLowerCase();
                    final email = (data['email'] ?? '').toString().toLowerCase();
                    
                    // Role Filter
                    if (_selectedRole != 'All' && role.toString().toLowerCase() != _selectedRole.toLowerCase()) {
                      return false;
                    }

                    // Search Filter
                    if (_searchQuery.isNotEmpty) {
                      final matchesName = name.contains(_searchQuery);
                      final matchesEmail = email.contains(_searchQuery);
                      if (!matchesName && !matchesEmail) {
                         return false;
                      }
                    }
                    
                    return true;
                  }).toList();

                  if (filteredDocs.isEmpty) {
                     return const Center(child: Text('No users match your search'));
                  }
                  
                  // 3. Client-side Sorting (by Name)
                  filteredDocs.sort((a, b) {
                     final nameA = (a.data() as Map<String, dynamic>)['fullName'] ?? '';
                     final nameB = (b.data() as Map<String, dynamic>)['fullName'] ?? '';
                     return nameA.toString().compareTo(nameB.toString());
                  });
                  
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    itemCount: filteredDocs.length,
                    itemBuilder: (context, index) {
                      final userData = filteredDocs[index].data() as Map<String, dynamic>;
                      final userId = filteredDocs[index].id;
                      
                      return _buildTicketUserCard(context, userId, userData);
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

  Widget _buildTicketUserCard(BuildContext context, String userId, Map<String, dynamic> userData) {
    final role = userData['role'] ?? 'N/A';
    final name = userData['fullName'] ?? 'Unknown User';
    final email = userData['email'] ?? 'No email';
    
    // Robustly parse isApproved
    bool isApproved = false;
    final rawApproved = userData['isApproved'];
    if (rawApproved is bool) {
      isApproved = rawApproved;
    } else if (rawApproved is String) {
      isApproved = rawApproved.toLowerCase() == 'true';
    }

    IconData getRoleIcon() {
      switch (role.toString().toLowerCase()) {
        case 'admin': return Icons.admin_panel_settings_outlined;
        case 'landlord': return Icons.apartment_outlined;
        case 'tenant': return Icons.person_outline;
        case 'vendor': return Icons.engineering_outlined;
        default: return Icons.help_outline;
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: const Color(0xFFE0E0E0), // Darker Grey Header
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: GestureDetector(
        onTap: () {
           Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AdminUserDetailScreen(
                userId: userId,
                userData: {...userData, 'uid': userId},
              ),
            ),
          ).then((_) {
             if (mounted) setState(() {});
          });
        },
        child: Column(
          children: [
            // 1. Grey Header (User Name)
            Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: Text(
                name,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ),
          ),

          // 2. White Body (Route Visualization + Email)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
            ),
            child: Column(
              children: [
                // Role Visualization Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Left: Role
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          role.toString().toUpperCase(),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          'Role',
                          style: TextStyle(
                            color: Colors.black.withOpacity(0.5),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    
                    // Center: Icon with Dashed Lines
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            Expanded(child: _buildDashedLine()),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                color: Color(0xFF0385EF), // Standard Blue
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                getRoleIcon(),
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            Expanded(child: _buildDashedLine()),
                          ],
                        ),
                      ),
                    ),
                    
                    // Right: Status
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          isApproved ? 'ACTIVE' : 'PENDING',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isApproved ? const Color(0xFF4CAF50) : const Color(0xFFFFA000),
                          ),
                        ),
                        Text(
                          'Status',
                          style: TextStyle(
                            color: Colors.black.withOpacity(0.5),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                
                const SizedBox(height: 16),
              ],
            ),
          ),

          // 3. Blue Footer (Actions)
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: Color(0xFF0385EF), // Standard Blue
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
            ),
            child: Row(
              children: [
                // Approve/Revoke Action
                Expanded(
                  child: InkWell(
                    onTap: () {
                      if (isApproved) {
                        _revokeApproval(userId);
                      } else {
                        _approveUser(userId);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Column(
                        children: [
                          Icon(
                            isApproved ? Icons.block : Icons.check_circle,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isApproved ? 'Revoke' : 'Approve',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                
              ],
            ),
          ),
        ],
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
                decoration: BoxDecoration(color: Colors.grey[300]),
              ),
            );
          }),
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
        );
      },
    );
  }



  Widget _buildUserCard(BuildContext context, String userId, Map<String, dynamic> userData) {
    final theme = Theme.of(context);
    final role = userData['role'] ?? 'N/A';
    final name = userData['fullName'] ?? 'Unknown';
    final email = userData['email'] ?? 'No email';
    // Robustly parse isApproved to handle both bool and String types from Firestore
    bool isApproved = false;
    final rawApproved = userData['isApproved'];
    if (rawApproved is bool) {
      isApproved = rawApproved;
    } else if (rawApproved is String) {
      isApproved = rawApproved.toLowerCase() == 'true';
    }
    
    Color getRoleColor() {
      switch (role) {
        case 'admin':
          return Colors.purple;
        case 'landlord':
          return Colors.blue;
        case 'tenant':
          return Colors.green;
        case 'vendor':
          return Colors.orange;
        default:
          return Colors.grey;
      }
    }

    IconData getRoleIcon() {
      switch (role) {
        case 'admin':
          return Icons.admin_panel_settings;
        case 'landlord':
          return Icons.apartment;
        case 'tenant':
          return Icons.person;
        case 'vendor':
          return Icons.engineering;
        default:
          return Icons.help;
      }
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: getRoleColor().withOpacity(0.1),
                  child: Icon(getRoleIcon(), color: getRoleColor()),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: getRoleColor().withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              role.toUpperCase(),
                              style: TextStyle(
                                color: getRoleColor(),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                // Approval Status
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isApproved ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isApproved ? Colors.green : Colors.orange,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isApproved ? Icons.check_circle : Icons.pending,
                        color: isApproved ? Colors.green : Colors.orange,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isApproved ? 'Approved' : 'Pending',
                        style: TextStyle(
                          color: isApproved ? Colors.green : Colors.orange,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                // Action Buttons
                if (!isApproved)
                  TextButton.icon(
                    onPressed: () => _approveUser(userId),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Approve'),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.green,
                    ),
                  ),
                PopupMenuButton<String>(
                  onSelected: (value) => _handleUserAction(context, userId, userData, value),
                  itemBuilder: (context) => [
                    if (role == 'tenant')
                      PopupMenuItem(
                        value: 'link_tenant',
                        child: Row(
                          children: const [
                            Icon(Icons.link, size: 20, color: Colors.blue),
                            SizedBox(width: 8),
                            Text('Link to Property', style: TextStyle(color: Colors.blue)),
                          ],
                        ),
                      ),
                    if (isApproved)
                      PopupMenuItem(
                        value: 'revoke',
                        child: Row(
                          children: const [
                            Icon(Icons.block, size: 20, color: Colors.orange),
                            SizedBox(width: 8),
                            Text('Revoke Approval', style: TextStyle(color: Colors.orange)),
                          ],
                        ),
                      ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: const [
                          Icon(Icons.delete, size: 20, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Delete User', style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                  ],
                  child: Icon(Icons.more_vert, color: theme.colorScheme.primary),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _approveUser(String userId) async {
    try {
      await _firestore.collection('users').doc(userId).update({
        'isApproved': true,
      });

      await _loggingService.logActivity(
        action: 'User Approved',
        details: 'Approved user $userId',
        category: 'User',
        performedBy: 'Admin',
        relatedEntityId: userId,
      );
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('User approved successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error approving user: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _revokeApproval(String userId) async {
    try {
      // 1. Super Admin Protection
      final userDoc = await _firestore.collection('users').doc(userId).get();
      final userData = userDoc.data() as Map<String, dynamic>? ?? {};
      final email = userData['email'] ?? '';

      if (email == 'admin@gmail.com') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Super Admin account cannot be revoked.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      await _firestore.collection('users').doc(userId).update({
        'isApproved': false,
      });

      await _loggingService.logActivity(
        action: 'User Approval Revoked',
        details: 'Revoked approval for user $userId',
        category: 'User',
        performedBy: 'Admin',
        relatedEntityId: userId,
      );
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('User approval revoked'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error revoking approval: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleUserAction(
    BuildContext context,
    String userId,
    Map<String, dynamic> userData,
    String action,
  ) async {
    switch (action) {
      case 'link_tenant':
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LinkTenantScreen(
              tenantData: {...userData, 'uid': userId},
            ),
          ),
        );
        // Optionally refresh the list if linking was successful
        if (result == true && mounted) {
          setState(() {});
        }
        break;
      case 'revoke':
        await _revokeApproval(userId);
        break;
      case 'delete':
        await _showDeleteConfirmation(context, userId, userData['fullName']);
        break;
    }
  }


  Future<void> _showDeleteConfirmation(BuildContext context, String userId, String userName) async {
    // 1. Super Admin Protection
    final userDoc = await _firestore.collection('users').doc(userId).get();
    final userData = userDoc.data() as Map<String, dynamic>? ?? {};
    final email = userData['email'] ?? '';
    final role = userData['role'] ?? '';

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
    if (role == 'landlord') {
      final stats = await _firestoreService.getLandlordStats(userId);
      final propertyCount = stats['properties'] ?? 0;

      if (propertyCount > 0) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Deletion Blocked'),
            content: Text(
              '$userName has $propertyCount active properties. '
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

    if (role == 'tenant') {
      final isLinked = await _firestoreService.isTenantLinked(userId);
      if (isLinked) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Deletion Blocked'),
            content: Text(
              '$userName is currently linked to a property. '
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete User'),
        content: Text('Are you sure you want to delete "$userName"? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _deleteUser(userId);
      if (mounted) setState(() {});
    }
  }

  Future<void> _deleteUser(String userId) async {
    try {
      // Try to delete via Cloud Function (handles Auth + Firestore)
      await _authService.deleteUserByAdmin(userId);

      await _loggingService.logActivity(
        action: 'User Deleted',
        details: 'Deleted user $userId (Auth & Data)',
        category: 'User',
        performedBy: 'Admin',
        relatedEntityId: userId,
      );
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('User deleted successfully (Auth & Data)'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print("Error deleting user via Admin SDK: $e");
      // Fallback: Delete from Firestore directly if Cloud Function fails or doesn't exist
      try {
        await _firestore.collection('users').doc(userId).delete();

        await _loggingService.logActivity(
          action: 'User Deleted (Data Only)',
          details: 'Deleted user data for $userId',
          category: 'User',
          performedBy: 'Admin',
          relatedEntityId: userId,
        );
         if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('User data deleted from database (Auth might remain)'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      } catch (firestoreError) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error deleting user: $firestoreError'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }
}
