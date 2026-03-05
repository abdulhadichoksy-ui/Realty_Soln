import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../app/services/auth_service.dart';
import '../../app/services/firestore_service.dart';
import '../../app/services/notification_service.dart';
import '../../app/services/rating_service.dart';
import '../../data/models/rating_model.dart';
import '../widgets/rating_dialog.dart';
import 'history_screen.dart';
import 'pending_tickets_screen.dart';
import 'manage_tags_screen.dart';
import 'support_screen.dart';

class ProfileScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  final List<Map<String, dynamic>> historyEvents;
  final VoidCallback? onSwitchProperty;
  final Map<String, dynamic>? selectedProperty;

  const ProfileScreen({
    super.key,
    required this.userData,
    required this.historyEvents,
    this.onSwitchProperty,
    this.selectedProperty,
  });
  
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}



class _ProfileScreenState extends State<ProfileScreen> with AutomaticKeepAliveClientMixin {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  
  Map<String, dynamic> _stats = {};
  bool _isLoadingStats = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

  @override
  void didUpdateWidget(ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userData != oldWidget.userData) {
      _fetchStats();
      setState(() {}); // Force rebuild to use new widget.userData
    }
  }

  Future<void> _fetchStats() async {
    if (!mounted) return;
    
    setState(() {
      _isLoadingStats = true;
    });

    try {
      final role = widget.userData['role']?.toString().toLowerCase();
      final uid = widget.userData['uid'] ?? widget.userData['id']; // Handle different id fields if any

      if (role == 'landlord') {
        final stats = await _firestoreService.getLandlordStats(uid);
        if (mounted) {
           setState(() {
             _stats = stats;
           });
        }
      } else if (role == 'vendor') {
        final stats = await _firestoreService.getVendorStats(uid);
        if (mounted) {
          setState(() {
            _stats = {
              'inProgress': stats['inProgress'],
              'completed': stats['completed'],
            };
          });
        }
      } else if (role == 'tenant') {
        if (mounted) {
          setState(() {
            _stats = {
              'tickets': 0, // Placeholder
              'daysLeft': 0,
            };
          });
        }
      }
    } catch (e) {
      print("Error fetching profile stats: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingStats = false;
        });
      }
    }
  }

  void _showEditNameDialog(BuildContext context, String currentName) {
    final TextEditingController nameController = TextEditingController(text: currentName);
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Edit Full Name', style: TextStyle(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: nameController, 
          autofocus: true, 
          decoration: InputDecoration(
            hintText: 'Enter your full name',
            filled: true,
            fillColor: const Color(0xFFE5E7EB),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          )
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext), 
            child: Text('Cancel', style: TextStyle(color: Colors.grey[600])),
          ),
          TextButton(
            onPressed: () async {
              final newName = nameController.text.trim();
              if (newName.isNotEmpty && newName != currentName) {
                try {
                  await _authService.updateUserProfile(fullName: newName);
                  if (mounted) Navigator.pop(dialogContext);
                } catch (e) {
                  if (mounted) {
                    Navigator.pop(dialogContext);
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Failed to update profile: $e")));
                  }
                }
              } else {
                Navigator.pop(dialogContext);
              }
            },
            child: const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Confirm Logout', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to sign out?'),
        actions: <Widget>[
          TextButton(
            child: Text('Cancel', style: TextStyle(color: Colors.grey[600])),
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
          TextButton(
            child: const Text('Logout', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _authService.signOut();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final String fullName = widget.userData['fullName'] ?? 'User';
    final String email = widget.userData['email'] ?? 'No email';
    final String role = widget.userData['role'] ?? 'No role';
    final theme = Theme.of(context);
    
    String joinedDate = 'Unknown';
    if (widget.userData['createdAt'] != null) {
      try {
        final timestamp = widget.userData['createdAt'] as Timestamp;
        joinedDate = DateFormat('MMM yyyy').format(timestamp.toDate());
      } catch (e) {
      }
    }

    bool isApproved = false;
    final rawApproved = widget.userData['isApproved'];
    if (rawApproved is bool) {
      isApproved = rawApproved;
    } else if (rawApproved is String) {
      isApproved = rawApproved.toLowerCase() == 'true';
    }

    final bool isSelectionMode = role.toLowerCase() == 'tenant' && widget.selectedProperty == null;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('users').doc(widget.userData['uid'] ?? widget.userData['id']).snapshots(),
      builder: (context, snapshot) {
        // Use fresh data if available, otherwise fallback to widget.userData
        final data = snapshot.hasData && snapshot.data!.exists 
            ? snapshot.data!.data() as Map<String, dynamic> 
            : widget.userData;
        
        // Extract rating from data
        final double rating = (data['rating'] ?? 0.0).toDouble();
        final String ratingString = rating.toStringAsFixed(1);
        
        final String fullName = data['fullName'] ?? widget.userData['fullName'] ?? 'User';
        final String email = data['email'] ?? widget.userData['email'] ?? 'No email';
        final String role = data['role'] ?? widget.userData['role'] ?? 'No role';
        
        bool isApproved = false;
        final rawApproved = data['isApproved'];
        if (rawApproved is bool) {
          isApproved = rawApproved;
        } else if (rawApproved is String) {
          isApproved = rawApproved.toLowerCase() == 'true';
        }

        return Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildHeaderButton(context, Icons.logout_rounded, () => _showLogoutDialog(context)),
                      Text(
                        'Profile',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1A1D1E),
                        ),
                      ),
                      _buildHeaderButton(context, Icons.edit_outlined, () => _showEditNameDialog(context, fullName)),
                    ],
                  ),
                ),
    
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(10.0),
                    child: Column(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(32),
                          ),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            fullName,
                                            style: TextStyle(
                                              color: theme.colorScheme.primary,
                                              fontSize: 24,
                                              fontWeight: FontWeight.bold,
                                              fontStyle: FontStyle.italic,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            role.toUpperCase(),
                                            style: TextStyle(
                                              color: Colors.grey[600],
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 40),
                                    
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          flex: 2,
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Email',
                                                style: TextStyle(
                                                  color: Colors.grey[600],
                                                  fontSize: 12,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                email,
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF1A1D1E),
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                        
                                        Expanded(
                                          flex: 2,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                            child: Row(
                                              children: [
                                                Expanded(child: _buildDashedLine()),
                                                Container(
                                                  padding: const EdgeInsets.all(8),
                                                  decoration: BoxDecoration(
                                                    color: theme.colorScheme.primary,
                                                    shape: BoxShape.circle,
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: theme.colorScheme.primary.withOpacity(0.3),
                                                        blurRadius: 8,
                                                        offset: const Offset(0, 4),
                                                      ),
                                                    ],
                                                  ),
                                                  child: const Icon(Icons.person, color: Colors.white, size: 20),
                                                ),
                                                Expanded(child: _buildDashedLine()),
                                              ],
                                            ),
                                          ),
                                        ),
                                        
                                        Expanded(
                                          flex: 2,
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                'Status',
                                                style: TextStyle(
                                                  color: Colors.grey[600],
                                                  fontSize: 12,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                isApproved ? 'Active' : 'Pending',
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                  color: isApproved ? const Color(0xFF1A1D1E) : Colors.orange,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    
                                    const SizedBox(height: 40),
                                    
                                    Container(
                                      padding: const EdgeInsets.symmetric(vertical: 16),
                                      decoration: const BoxDecoration(
                                        border: Border(
                                          top: BorderSide(color: Colors.black12),
                                          bottom: BorderSide(color: Colors.black12),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          _buildInfoColumn('Joined', joinedDate),
                                          _buildInfoColumn('Verified', isApproved ? 'Yes' : 'No'),
                                          _buildInfoColumn('Rating', ratingString),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
    
                              if (widget.selectedProperty != null)
                                 Container(
                                   width: double.infinity,
                                   padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                                   decoration: const BoxDecoration(
                                     color: Colors.white,
                                     borderRadius: BorderRadius.only(
                                       topLeft: Radius.circular(24),
                                       topRight: Radius.circular(24),
                                     ),
                                     border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6), width: 1)),
                                   ),
                                   child: Row(
                                     children: [
                                       Container(
                                         padding: const EdgeInsets.all(12),
                                         decoration: BoxDecoration(
                                           color: theme.colorScheme.primary.withOpacity(0.1),
                                           shape: BoxShape.circle,
                                         ),
                                         child: Icon(Icons.home_work_rounded, color: theme.colorScheme.primary),
                                       ),
                                       const SizedBox(width: 16),
                                       Expanded(
                                         child: Column(
                                           crossAxisAlignment: CrossAxisAlignment.start,
                                           children: [
                                             Text(
                                               "CURRENT RESIDENCE",
                                               style: TextStyle(
                                                 color: Colors.grey[400],
                                                 fontSize: 10,
                                                 fontWeight: FontWeight.bold,
                                                 letterSpacing: 1.0,
                                               ),
                                             ),
                                             const SizedBox(height: 4),
                                             Text(
                                               widget.selectedProperty!['buildingName'] ?? 'Unknown Property',
                                               style: const TextStyle(
                                                 fontWeight: FontWeight.bold,
                                                 fontSize: 16,
                                                 color: Color(0xFF1A1D1E),
                                               ),
                                             ),
                                             Text(
                                               'Unit ${widget.selectedProperty!['unitNumber'] ?? '-'}',
                                               style: TextStyle(
                                                 color: Colors.grey[600],
                                                 fontSize: 13,
                                               ),
                                             ),
                                           ],
                                         ),
                                       ),
                                     ],
                                   ),
                                 ),
                              
    
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: widget.selectedProperty != null 
                                      ? BorderRadius.zero 
                                      : const BorderRadius.only(
                                          topLeft: Radius.circular(24),
                                          topRight: Radius.circular(24),
                                        ),
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Column(
                                  children: [
                                    // Only show activity history and pending tickets if a property is selected (for tenants)
                                    // or always show for other roles
                                    if (!isSelectionMode) ...[
                                      _buildSettingsTile(
                                        icon: Icons.history_rounded,
                                        title: 'Activity History',
                                        onTap: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => HistoryScreen(
                                                userId: widget.userData['uid'] ?? widget.userData['id'],
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                      if (role.toLowerCase() == 'tenant') ...[
                                        Divider(height: 1, color: Colors.grey[100], indent: 56),
                                        _buildSettingsTile(
                                          icon: Icons.pending_actions_rounded,
                                          title: 'Pending Tickets',
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) => const PendingTicketsScreen(),
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ],
                                    
                                    // ADDED: Review and Rating Option
                                    if (_shouldShowRatingButton(data)) ...[
                                      _buildSettingsTile(
                                        icon: Icons.rate_review_outlined,
                                        title: 'Review and Rating',
                                        onTap: () => _showRatingDialog(context, data),
                                      ),
                                      Divider(height: 1, color: Colors.grey[100], indent: 56),
                                    ],

                                    if (role.toLowerCase() == 'tenant') ...[
                                      _buildSettingsTile(
                                        icon: Icons.swap_horiz_rounded,
                                        title: 'Switch Property',
                                        onTap: widget.onSwitchProperty,
                                      ),
                                      Divider(height: 1, color: Colors.grey[100], indent: 56),
                                    ],
                                    _buildSettingsTile(
                                      icon: Icons.help_outline_rounded,
                                      title: 'Help & Support',
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => const SupportScreen(),
                                          ),
                                        );
                                      },
                                    ),
                                    if (role.toLowerCase() == 'vendor') ...[
                                      Divider(height: 1, color: Colors.grey[100], indent: 56),
                                      _buildSettingsTile(
                                        icon: Icons.tag_rounded,
                                        title: 'Manage Service Tags',
                                        onTap: () async {
                                          await Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => ManageTagsScreen(userData: widget.userData),
                                            ),
                                          );
                                          _fetchStats();
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              
                               Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF60A5FA),
                                  borderRadius: BorderRadius.only(
                                    bottomLeft: Radius.circular(32),
                                    bottomRight: Radius.circular(32),
                                  ),
                                ),
                                child: _buildRoleBasedStats(role.toLowerCase(), ratingString),
                              ),
                            ],
                          ),
                        ),
                        
                        const SizedBox(height: 100),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    );
  }


  Widget _buildRoleBasedStats(String role, String rating) {
    if (_isLoadingStats) {
       return const Center(child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)));
    }

    List<Widget> children = [];

    if (role == 'landlord' || role == 'admin') {
      children = [
        _buildFooterStat('Properties', (_stats['properties'] ?? 0).toString()),
        Container(width: 1, height: 40, color: Colors.black12),
        _buildFooterStat('Tenants', (_stats['tenants'] ?? 0).toString()),
        Container(width: 1, height: 40, color: Colors.black12),
        _buildFooterStat('Rating', rating),
      ];
    } else if (role == 'vendor') {
       children = [
        _buildFooterStat('Jobs', (_stats['inProgress'] ?? 0).toString()),
        Container(width: 1, height: 40, color: Colors.black12),
        _buildFooterStat('Done', (_stats['completed'] ?? 0).toString()),
        Container(width: 1, height: 40, color: Colors.black12),
        _buildFooterStat('Rating', rating),
       ];
    } else if (role == 'tenant') {
       children = [
        _buildFooterStat('Tickets', widget.userData['ticketCount']?.toString() ?? '0'),
        Container(width: 1, height: 40, color: Colors.black12),
        _buildFooterStat('Points', '150'),
        Container(width: 1, height: 40, color: Colors.black12),
        _buildFooterStat('Rating', rating),
       ];
    } else {
       children = [
         _buildFooterStat('Stats', '-'),
       ];
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: children,
    );
  }

  Widget _buildHeaderButton(BuildContext context, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: const BoxDecoration(
          color: Color(0xFFF3F4F6),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: const Color(0xFF1A1D1E), size: 20),
      ),
    );
  }

  Widget _buildDashedLine() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.constrainWidth();
        const dashWidth = 4.0;
        const dashHeight = 1.0;
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          children: List.generate(dashCount, (_) {
            return const SizedBox(
              width: dashWidth,
              height: dashHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Color(0xFFE5E7EB)),
              ),
            );
          }),
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
        );
      },
    );
  }

  Widget _buildInfoColumn(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[500],
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF1A1D1E),
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildFooterStat(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.black.withOpacity(0.6),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Icon(icon, size: 24, color: Colors.black87),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.black,
                  ),
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.grey[400]),
            ],
          ),
        ),
      ),
    );
  }


  // Check if the current user should see a rating button for this profile
  bool _shouldShowRatingButton(Map<String, dynamic> profileData) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return false;
    
    // Don't show rating button on own profile
    final profileUserId = profileData['uid'] ?? profileData['id'];
    if (currentUser.uid == profileUserId) return false;
    
    // We need to determine the current user's role
    // For now, we'll show the rating button for cross-role interactions
    // In a real app, you'd fetch the current user's role from Firestore or from cache
    return true; // Simplified - show for all other profiles
  }

  void _showRatingDialog(BuildContext context, Map<String, dynamic> profileData) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    final profileUserId = profileData['uid'] ?? profileData['id'];
    final profileRole = (profileData['role'] ?? '').toString().toLowerCase();
    
    // Fetch current user's role
    final currentUserDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUser.uid)
        .get();
    
    if (!currentUserDoc.exists) return;
    final currentUserRole = (currentUserDoc.data()?['role'] ?? '').toString().toLowerCase();

    // Determine rating type and title based on roles
    String title = 'Rate User';
    String message = 'How is your experience with this user?';
    RatingType ratingType;
    
    if (currentUserRole == 'tenant' && profileRole == 'landlord') {
      title = 'Rate Landlord';
      message = 'How is your experience with your landlord?';
      ratingType = RatingType.landlord;
    } else if (currentUserRole == 'landlord' && profileRole == 'tenant') {
      title = 'Rate Tenant';
      message = 'How is your experience with this tenant?';
      ratingType = RatingType.tenant;
    } else if (currentUserRole == 'tenant' && profileRole == 'vendor') {
      title = 'Rate Vendor';
      message = 'How is your experience with this vendor?';
      ratingType = RatingType.vendor;
    } else {
      // Invalid combination, don't show dialog
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You cannot rate this user type.')),
        );
      }
      return;
    }

    // Check if already rated
    final ratingService = RatingService();
    final hasRated = await ratingService.hasRatedUser(
      fromUserId: currentUser.uid,
      toUserId: profileUserId,
    );
    
    if (hasRated) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You have already rated this user.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => RatingDialog(
        title: title,
        message: message,
        submitButtonText: 'Submit Rating',
        onSubmit: (rating, comment) async {
          try {
            final ratingModel = RatingModel(
              id: '',
              fromUserId: currentUser.uid,
              toUserId: profileUserId,
              rating: rating,
              review: comment,
              timestamp: DateTime.now(),
              type: ratingType,
            );

            await ratingService.submitRating(ratingModel);
            
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Rating submitted successfully!'),
                  backgroundColor: Colors.green,
                ),
              );
            }
          } catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Error submitting rating: $e'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }
        },
      ),
    );
  }

// _showManageTagsDialog was removed in favor of ManageTagsScreen
}