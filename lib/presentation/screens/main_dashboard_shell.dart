import 'package:flutter/material.dart';
import 'dart:ui';
import 'package:intl/intl.dart';
import 'dashboards/admin_dashboard.dart';
import 'dashboards/landlord_dashboard.dart';
import 'dashboards/tenant_dashboard.dart';
import 'dashboards/vendor_dashboard.dart';
import 'documents_screen.dart';
import 'profile_screen.dart';
import 'report_issue_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../app/services/firestore_service.dart';
import 'dart:io';
import 'tenant_property_selection_screen.dart';

typedef HistoryCallback = void Function({
  required String type,
  required String title,
  required String date,
  String? amount,
});

class MainDashboardShell extends StatefulWidget {
  final Map<String, dynamic> userData;
  const MainDashboardShell({super.key, required this.userData});

  @override
  State<MainDashboardShell> createState() => _MainDashboardShellState();
}

class _MainDashboardShellState extends State<MainDashboardShell> {
  int _selectedIndex = 0;
  late List<Widget> _pages;
  final FirestoreService _firestoreService = FirestoreService();

  // Tenant specific state
  String? _selectedPropertyId;
  Map<String, dynamic>? _selectedPropertyData;

  final List<Map<String, dynamic>> _localHistoryEvents = [];

  @override
  void initState() {
    super.initState();
    _initializePages();
  }

  @override
  void didUpdateWidget(MainDashboardShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userData != oldWidget.userData) {
      setState(() {
        _initializePages();
      });
    }
  }
  

  void _addLocalHistoryEvent({
    required String type,
    required String title,
    required String date,
    String? amount,
  }) {
    setState(() {
      _localHistoryEvents.insert(0, {
        'type': type,
        'title': title,
        'date': date,
        'amount': amount,
      });
    });
  }

  void _initializePages() {
    final homeDashboard = _getDashboardForRole(
      widget.userData['role'],
      widget.userData,
      _addLocalHistoryEvent,
    );
    
    final bool isAdmin = widget.userData['role'] == 'Admin';
    
    _pages = [homeDashboard];
    
    // Admin manages documents per-user in User Management, so standalone Docs is redundant for them.
    if (!isAdmin) {
      _pages.add(DocumentsScreen(
        userData: widget.userData,
        firestoreService: _firestoreService,
        selectedLandlordId: _selectedPropertyData?['landlordId'],
      ));
    }

    if (widget.userData['role'] == 'Tenant') {
      _pages.add(ReportIssueScreen(
        userData: widget.userData,
        onSubmitted: () {
          _onItemTapped(0);
        },
        selectedPropertyId: _selectedPropertyId,
        selectedLandlordId: _selectedPropertyData?['landlordId'],
      ));
    }

    _pages.add(
      ProfileScreen(
        userData: widget.userData,
        historyEvents: _localHistoryEvents,
        selectedProperty: _selectedPropertyData,
        onSwitchProperty: () {
          if (widget.userData['role'] == 'Tenant') {
            setState(() {
              _selectedPropertyId = null;
              _selectedPropertyData = null;
              _selectedIndex = 0; // Go back to home tab to show selection screen
              _initializePages();
            });
            // Show toast/snackbar?
             ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Switched to property selection mode")));
          }
        },
      ),
    );
  }

  Widget _getDashboardForRole(String? role, Map<String, dynamic> userData, HistoryCallback addHistoryCallback) {
    switch (role) {
      case 'Tenant': 
        if (_selectedPropertyId == null) {
          return TenantPropertySelectionScreen(
            userData: userData,
            onPropertySelected: (property, id) {
              setState(() {
                _selectedPropertyData = property;
                _selectedPropertyId = id;
                _initializePages(); // Rebuild pages with new dashboard
              });
            },
          );
        }
        return TenantDashboard(
          userData: userData, 
          onReportIssue: addHistoryCallback,
          propertyData: _selectedPropertyData!,
          propertyId: _selectedPropertyId!,
        );
      case 'Landlord': return LandlordDashboard(userData:userData);
      case 'Vendor': return VendorDashboard(userData: userData);
      case 'Agency':
      case 'Admin': return AdminDashboard(userData: userData);
      default: return const Center(child: Text("No dashboard found for this role."));
    }
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(index: _selectedIndex, children: _pages),
          Align(
            alignment: Alignment.bottomCenter,
            child: _buildFloatingNavBar(context),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingNavBar(BuildContext context) {
    // Determine if we are in "Property Selection Mode" (Tenant only, no property selected)
    final bool isTenantSelectionMode = widget.userData['role'] == 'Tenant' && _selectedPropertyId == null;

    final List<Widget> navItems = [];
    
    // Home Icon
    navItems.add(_buildNavItem(icon: Icons.home_outlined, label: 'Home', index: 0));

    // Docs Icon (Hidden in Selection Mode and for Admins)
    final bool isAdmin = widget.userData['role'] == 'Admin';
    if (!isTenantSelectionMode && !isAdmin) {
      navItems.add(_buildNavItem(icon: Icons.description_outlined, label: 'Docs', index: 1));
    }

    // Report Icon (Tenant Only, Hidden in Selection Mode)
    if (widget.userData['role'] == 'Tenant' && !isTenantSelectionMode) {
      navItems.add(_buildNavItem(icon: Icons.add_circle_outline, label: 'Report', index: 2));
    }

    // Profile is always the last item in _pages

    int lastIndex = _pages.length - 1;
    
    navItems.add(_buildNavItem(icon: Icons.person_outline, label: 'Me', index: lastIndex));

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        alignment: Alignment.bottomCenter,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(40.0),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1A).withOpacity(0.7),
                borderRadius: BorderRadius.circular(40.0),
                border: Border.all(
                  color: Colors.white.withOpacity(0.1),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  )
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: navItems,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({required IconData icon, required String label, required int index}) {
    final bool isSelected = _selectedIndex == index;
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: GestureDetector(
        onTap: () => _onItemTapped(index),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected ? Theme.of(context).colorScheme.primary : Colors.black,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: isSelected ? Colors.white : Colors.white.withOpacity(0.7),
            size: 24,
          ),
        ),
      ),
    );
  }
}