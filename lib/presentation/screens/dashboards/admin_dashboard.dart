import 'package:flutter/material.dart';
import 'package:realty_soln/presentation/widgets/profile_header.dart';
import 'package:realty_soln/presentation/widgets/section_header.dart';
import 'package:realty_soln/app/services/admin_stats_service.dart';
import 'package:realty_soln/presentation/screens/dispute_resolution_screen.dart';
import 'package:realty_soln/presentation/screens/user_management_screen.dart';
import 'package:realty_soln/presentation/screens/broadcast_notifications_screen.dart';
import 'package:realty_soln/presentation/screens/activity_log_screen.dart';
import 'package:realty_soln/presentation/screens/documents_screen.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:realty_soln/app/services/rent_renewal_service.dart';
import 'package:realty_soln/presentation/screens/rent_renewal_screen.dart';
import 'package:realty_soln/presentation/screens/admin_tenancy_approvals_screen.dart';
import 'create_user_screen.dart';
import 'package:intl/intl.dart';

class AdminDashboard extends StatefulWidget {
  final Map<String, dynamic> userData;
  const AdminDashboard({super.key, required this.userData});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final AdminStatsService _statsService = AdminStatsService();
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<Map<String, dynamic>> _statItems = [
    {'label': 'Total Users', 'value': '1,428', 'icon': Icons.people_alt_outlined},
    {'label': 'Open Tickets', 'value': '16', 'icon': Icons.support_agent_outlined},
    {'label': 'Properties', 'value': '512', 'icon': Icons.apartment_outlined},
    {'label': 'Revenue (MTD)', 'value': 'AED 1.2M', 'icon': Icons.trending_up_rounded},
  ];

  late Future<Map<String, dynamic>> _statsFuture;

  @override
  void initState() {
    super.initState();
    _statsFuture = Future.wait([
      _statsService.getUserCountsByRole(),
      _statsService.getPendingRenewalCount(),
    ]).then((results) => {
      'userCounts': results[0] as Map<String, int>,
      'renewalCount': results[1] as int,
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The temporary buttons have been removed.

          ProfileHeader(
            userName: widget.userData['fullName'] ?? 'Admin',
            showSearchBar: false,
            showFilters: false,
          ),

          // Stats with live data
          FutureBuilder<Map<String, dynamic>>(
            future: _statsFuture,
            builder: (context, snapshot) {
              final totalUsers = (snapshot.data?['userCounts'] as Map<String, int>?)?['total'] ?? 0;
              final renewalCount = snapshot.data?['renewalCount'] as int? ?? 0;

              final List<Map<String, dynamic>> dynamicStatItems = [
                {'label': 'Total Users', 'value': totalUsers.toString(), 'icon': Icons.people_alt_outlined},
                {'label': 'Renewal Requests', 'value': renewalCount.toString(), 'icon': Icons.history_edu_outlined},
              ];

              return SizedBox(
                height: 200,
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: dynamicStatItems.length,
                  onPageChanged: (int page) {
                    setState(() {
                      _currentPage = page;
                    });
                  },
                  itemBuilder: (context, index) {
                    final item = dynamicStatItems[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: _buildStatCard(
                        context: context,
                        label: item['label'],
                        value: item['value'],
                        icon: item['icon'],
                        onManagePressed: () {
                          if (item['label'] == 'Total Users') {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const UserManagementScreen()),
                            );
                          } else if (item['label'] == 'Renewal Requests') {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => RentRenewalScreen(userData: widget.userData)),
                            );
                          }
                        },
                      ),
                    );
                  },
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          
          // Page indicator
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(2, (index) {
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 4.0),
                height: 8.0,
                width: _currentPage == index ? 24.0 : 8.0,
                decoration: BoxDecoration(
                  color: _currentPage == index
                      ? Theme.of(context).colorScheme.primary
                      : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(12),
                ),
              );
            }),
          ),
          
          const SectionHeader(title: 'System Management', isSmall: true),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10.0),
            child: _buildSystemManagementCard(context),
          ),

          const SizedBox(height: 120),
        ],
      ),
    );
  }
  
  Widget _buildStatCard({
    required BuildContext context,
    required String label,
    required String value,
    required IconData icon,
    VoidCallback? onManagePressed,
  }) {
    return Container(
      height: 180, // Height for the new layout
      padding: const EdgeInsets.all(24.0),
      decoration: BoxDecoration(
        color: const Color(0xFF0099FF), // Bright Blue
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Top Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left: MY + Label
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'MY',
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label.split(' ').first, // e.g., "Total" or "Open"
                    style: TextStyle(
                      color: Colors.black.withOpacity(0.6),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),

              // Center: Icon with Dashed Lines
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                  child: Row(
                    children: [
                      Expanded(child: _buildDashedLine()),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF006080), // Darker Blue for Icon Bg
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, color: Colors.white, size: 20),
                      ),
                      Expanded(child: _buildDashedLine()),
                    ],
                  ),
                ),
              ),

              // Right: Value + Label
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label.split(' ').last, // e.g., "Users" or "Tickets"
                    style: TextStyle(
                      color: Colors.black.withOpacity(0.6),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Bottom Section: Buttons
          Row(
            children: [
              // Manage Button (Black Pill)
              Expanded(
                child: ElevatedButton(
                  onPressed: onManagePressed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    'Manage ${label.split(' ').last}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // Refresh Button (White Circle)
              Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  onPressed: () {
                    // Refresh logic - setState will trigger rebuild which refetches futures
                    setState(() {});
                  },
                  icon: const Icon(Icons.sync, color: Colors.black),
                  padding: const EdgeInsets.all(12),
                  constraints: const BoxConstraints(), // Removes default padding
                ),
              ),
            ],
          ),
        ],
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
                decoration: BoxDecoration(color: Colors.black.withOpacity(0.2)),
              ),
            );
          }),
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
        );
      },
    );
  }

  Widget _buildSystemManagementCard(BuildContext context) {
    final theme = Theme.of(context);
    
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6), // Grey background
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        children: [
          // Top Section (Grey)
          Container(
            padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 24.0),
            child: Column(
              children: [
                // Title
                Text(
                  'Admin Portal',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 16),
                
                // Icon with dashed lines
                Row(
                  children: [
                    Expanded(child: _buildDashedLine()),
                    Container(
                      padding: const EdgeInsets.all(14),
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
                      child: const Icon(Icons.admin_panel_settings, color: Colors.white, size: 28),
                    ),
                    Expanded(child: _buildDashedLine()),
                  ],
                ),
                
                const SizedBox(height: 14),
              ],
            ),
          ),
          
          // Management options list (edge-to-edge with top border radius)
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
              border: Border(
                top: BorderSide(color: Colors.grey[200]!, width: 1),
              ),
            ),
            child: Column(
              children: [
                _buildManagementOption(
                  icon: Icons.person_add_alt_1_outlined,
                  title: 'Create User',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const CreateUserScreen()),
                    );
                  },
                ),
                Divider(height: 1, color: Colors.grey[100], indent: 20, endIndent: 20),
                _buildManagementOption(
                  icon: Icons.verified_user_outlined,
                  title: 'Manage Users',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const UserManagementScreen()),
                    );
                  },
                ),
                Divider(height: 1, color: Colors.grey[100], indent: 20, endIndent: 20),
                _buildManagementOption(
                  icon: Icons.flag_outlined,
                  title: 'Disputes',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => DisputeResolutionScreen(userData: widget.userData),
                      ),
                    );
                  },
                ),
                Divider(height: 1, color: Colors.grey[100], indent: 20, endIndent: 20),

                _buildManagementOption(
                  icon: Icons.send_outlined,
                  title: 'Broadcast',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const BroadcastNotificationsScreen()),
                    );
                  },
                ),
                Divider(height: 1, color: Colors.grey[100], indent: 20, endIndent: 20),
                _buildManagementOption(
                  icon: Icons.history_edu_outlined, // Good icon for logs
                  title: 'Activity Logs',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const ActivityLogScreen()),
                    );
                  },
                ),
                Divider(height: 1, color: Colors.grey[100], indent: 20, endIndent: 20),
                _buildManagementOption(
                  icon: Icons.approval,
                  title: 'Tenancy Approvals',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const AdminTenancyApprovalsScreen()),
                    );
                  },
                ),
                Divider(height: 1, color: Colors.grey[100], indent: 20, endIndent: 20),
                _buildManagementOption(
                  icon: Icons.autorenew_rounded,
                  title: 'Rent Renewals',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => RentRenewalScreen(userData: widget.userData)),
                    );
                  },
                ),
              ],
            ),
          ),
          
          // Footer Section (Blue)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 20),
            decoration: BoxDecoration(
              color: const Color(0xFF60A5FA), // Light Blue (matching other cards)
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(32),
                bottomRight: Radius.circular(32),
              ),
            ),
            child: Center(
              child: Text(
                'ADMIN ACCESS ONLY',
                style: TextStyle(
                  color: Colors.black.withOpacity(0.7),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManagementOption({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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
                    color: Colors.black87,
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
}