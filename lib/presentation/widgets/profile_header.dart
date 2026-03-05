import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:realty_soln/presentation/screens/notifications_screen.dart';

class ProfileHeader extends StatelessWidget {
  final String userName;
  final String? title; // Custom title override
  final Widget? subtitleWidget; // Custom subtitle widget override
  final List<String>? filterItems; // Custom filter items
  final Function(int)? onFilterSelected; // Callback for filter selection
  final int selectedFilterIndex; // Currently selected filter index
  final bool showNotification; // Option to hide notification icon
  final bool showSearchBar; // Option to hide search bar
  final bool showFilters; // Option to hide filter buttons

  const ProfileHeader({
    super.key,
    required this.userName,
    this.title,
    this.subtitleWidget,
    this.filterItems,
    this.onFilterSelected,
    this.selectedFilterIndex = 0,
    this.showNotification = true,
    this.showSearchBar = true,
    this.showFilters = true,
  });

  @override
  Widget build(BuildContext context) {
    final firstName = userName.split(' ').first;
    final theme = Theme.of(context);
    final now = DateTime.now();
    final dayOfWeek = DateFormat('EEEE').format(now); // e.g., "Monday"

    // Use custom title or default "Good Morning,"
    final displayTitle = title ?? 'Good Morning,';
    
    // Use custom subtitle or default Name + Wave
    final Widget displaySubtitle = subtitleWidget ?? Row(
      children: [
        Text(
          firstName,
          style: theme.textTheme.headlineLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        const SizedBox(width: 8),
        const Text("👋", style: TextStyle(fontSize: 32)),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10.0, 60.0, 10.0, 24.0), // Padding
      color: theme.scaffoldBackgroundColor, // Match background
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Day and Notification
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                dayOfWeek,
                style: TextStyle(
                  color: theme.colorScheme.onBackground.withOpacity(0.6),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (showNotification)
                Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFE5E7EB), // Darker grey filled
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const NotificationsScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.notifications_outlined),
                    color: Colors.black,
                    iconSize: 24,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                  ),
                ),
            ],
          ),
          
          const SizedBox(height: 24),
          
          // Greeting / Title - Grey
          Text(
            displayTitle,
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 32,
              fontWeight: FontWeight.bold,
              height: 1.0, // Reduce line height
            ),
          ),
          // Removed SizedBox(height: 4) to reduce gap
          // Name / Subtitle - Black
          displaySubtitle,
          
          if (showSearchBar) ...[
            const SizedBox(height: 24),
            // Search Bar
            Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: "Search...",
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: const Color(0xFFE5E7EB),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary, // Uses the new Blue
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.tune_rounded, color: Colors.white), // White icon on blue
                ),
              ],
            ),
          ],
          
          if (showFilters) ...[
            const SizedBox(height: 16),
            // Filter Buttons
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: filterItems != null
                    ? List.generate(filterItems!.length, (index) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 12.0),
                          child: _buildFilterButton(
                            context,
                            filterItems![index],
                            _getIconForFilter(filterItems![index]),
                            index == selectedFilterIndex,
                            () => onFilterSelected?.call(index),
                          ),
                        );
                      })
                    : [
                        _buildFilterButton(context, 'Properties', Icons.home_work_outlined, true, () {}),
                        const SizedBox(width: 12),
                        _buildFilterButton(context, 'Tenants', Icons.people_outline, false, () {}),
                        const SizedBox(width: 12),
                        _buildFilterButton(context, 'Tickets', Icons.confirmation_number_outlined, false, () {}),
                        const SizedBox(width: 12),
                        _buildFilterButton(context, 'Reports', Icons.assessment_outlined, false, () {}),
                      ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterButton(BuildContext context, String label, IconData icon, bool isActive, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: isActive ? Theme.of(context).colorScheme.primary : Colors.grey[300],
          borderRadius: BorderRadius.circular(25),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isActive ? Colors.white : Colors.black87,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.white : Colors.black87,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIconForFilter(String filter) {
    switch (filter.toLowerCase()) {
      case 'all': return Icons.dashboard_outlined;
      case 'contracts': return Icons.description_outlined;
      case 'ids': return Icons.badge_outlined;
      case 'receipts': return Icons.receipt_long_outlined;
      default: return Icons.filter_list;
    }
  }
}