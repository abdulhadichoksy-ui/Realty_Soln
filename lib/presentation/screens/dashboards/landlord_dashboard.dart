import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:realty_soln/presentation/screens/add_property_screen.dart';
import 'package:realty_soln/presentation/screens/property_detail_screen.dart'; // Import the new screen
import 'package:realty_soln/presentation/screens/rent_renewal_screen.dart';
import 'package:realty_soln/presentation/widgets/profile_header.dart';
import 'package:realty_soln/presentation/widgets/section_header.dart';
import 'package:realty_soln/presentation/screens/landlord_ticket_detail_screen.dart';
import 'package:realty_soln/presentation/widgets/solanki_ad_card.dart';
import 'package:realty_soln/presentation/widgets/job_tile.dart';
import 'package:realty_soln/presentation/screens/see_all_jobs_screen.dart';
import 'package:realty_soln/presentation/screens/property_detail_screen.dart';
import 'package:realty_soln/presentation/screens/see_all_properties_screen.dart';

class LandlordDashboard extends StatefulWidget {
  final Map<String, dynamic> userData;
  const LandlordDashboard({super.key, required this.userData});

  @override
  State<LandlordDashboard> createState() => _LandlordDashboardState();
}

class _LandlordDashboardState extends State<LandlordDashboard> {
  final FirestoreService _firestoreService = FirestoreService();
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<Map<String, dynamic>> _statItems = [
    {'label': 'Properties', 'value': '...', 'icon': Icons.apartment_outlined},
    {'label': 'Tenants', 'value': '6', 'icon': Icons.people_alt_outlined},
    {'label': 'Open Tickets', 'value': '...', 'icon': Icons.support_agent_outlined},
    {'label': 'Revenue (YTD)', 'value': 'AED 240k', 'icon': Icons.trending_up_rounded},
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestoreService.getTicketsForLandlord(widget.userData['uid']),
        builder: (context, ticketSnapshot) {
          return StreamBuilder<QuerySnapshot>(
            stream: _firestoreService.getPropertiesForLandlord(widget.userData['uid']),
            builder: (context, propertySnapshot) {
              return FutureBuilder<Map<String, dynamic>>( // Added FutureBuilder for stats
                  future: _firestoreService.getLandlordStats(widget.userData['uid']),
                  builder: (context, statsSnapshot) {
              
              if (!ticketSnapshot.hasData || !propertySnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (ticketSnapshot.hasError || propertySnapshot.hasError) {
                return Center(child: Text("Error: ${ticketSnapshot.error ?? propertySnapshot.error}"));
              }

              final allTickets = ticketSnapshot.data!.docs;
              // Filter tickets: Hide if lowestBid is < 500 (Tenant handles it)
              final tickets = allTickets.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final lowestBid = (data['lowestBidMaxAmount'] as num?)?.toDouble() ?? 0.0;
                  // If bid exists and is < 500, hide from landlord
                  if (lowestBid > 0 && lowestBid < 500) {
                      return false;
                  }
                  return true;
              }).toList();
              final properties = propertySnapshot.data!.docs;
              final stats = statsSnapshot.data ?? {'properties': 0, 'totalTenants': 0, 'revenue': 0.0};
              
              final List<Map<String, dynamic>> dynamicStatItems = List.from(_statItems);
              
              // 1. Properties Count (Already Real)
              final propertyStatIndex = dynamicStatItems.indexWhere((item) => item['label'] == 'Properties');
              if (propertyStatIndex != -1) {
                dynamicStatItems[propertyStatIndex]['value'] = properties.length.toString();
              }
              
              // 2. Tenants Count (New)
              final tenantStatIndex = dynamicStatItems.indexWhere((item) => item['label'] == 'Tenants');
              if (tenantStatIndex != -1) {
                 dynamicStatItems[tenantStatIndex]['value'] = stats['tenants'].toString();
              }
              
              // 3. Open Tickets Count (Already Real)
              final ticketStatIndex = dynamicStatItems.indexWhere((item) => item['label'] == 'Open Tickets');
              if (ticketStatIndex != -1) {
                 // Filter for 'Open' or 'New' status if needed, roughly checking length for now
                 final openTickets = tickets.where((doc) {
                    final status = (doc.data() as Map<String, dynamic>)['status'];
                    return status == 'New' || status == 'Open' || status == 'In Progress';
                 }).length;
                 dynamicStatItems[ticketStatIndex]['value'] = openTickets.toString();
              }
              
              // 4. Revenue (New)
              final revenueStatIndex = dynamicStatItems.indexWhere((item) => item['label'] == 'Revenue (YTD)');
              if (revenueStatIndex != -1) {
                  final revenue = stats['revenue'] as double? ?? 0.0;
                // Format to K if needed, simplistic for now
                dynamicStatItems[revenueStatIndex]['value'] = 'AED ${(revenue / 1000).toStringAsFixed(1)}k';
              }
              
              // --- CALCULATION LOGIC FOR RENT RENEWALS CARD ---
              final occupiedProperties = properties.where((doc) => (doc.data() as Map<String, dynamic>)['status'] == 'occupied').toList();
              final totalProperties = properties.length;
              final totalLeases = occupiedProperties.length;
              
              int overdue = 0;
              int pending = 0;
              DateTime? nextExpiry;
              final now = DateTime.now();
              final ninetyDays = now.add(const Duration(days: 90));
              
              for (var doc in occupiedProperties) {
                  final data = doc.data() as Map<String, dynamic>;
                  final endDate = (data['leaseEndDate'] as Timestamp?)?.toDate();
                  if (endDate != null) {
                      if (endDate.isBefore(now)) {
                        overdue++;
                      } else if (endDate.isBefore(ninetyDays)) {
                        pending++;
                      }
                      
                      if (endDate.isAfter(now)) {
                          if (nextExpiry == null || endDate.isBefore(nextExpiry!)) nextExpiry = endDate;
                      }
                  }
              }
              
              final occupancy = totalProperties > 0 ? (totalLeases / totalProperties * 100).toStringAsFixed(0) : '0';
              final upcomingMonth = nextExpiry != null ? DateFormat('MMMM yyyy').format(nextExpiry) : 'N/A';
              // ------------------------------------------------

// Demo images removed
              final theme = Theme.of(context);

               return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ProfileHeader(
                      userName: widget.userData['fullName'] ?? 'Landlord',
                      showSearchBar: false,
                      showFilters: false,
                    ),
                    
                    // --- 1. PORTFOLIO CARD (Blue) ---
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24.0),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0095FF), // Bright Blue from image
                          borderRadius: BorderRadius.circular(32),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      "MY",
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      "Portfolio",
                                      style: TextStyle(
                                        color: Colors.black.withOpacity(0.6),
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                                // Center Icon with Dashed Line
                                Expanded(
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      // Dashed Line
                                      CustomPaint(
                                        size: const Size(double.infinity, 1),
                                        painter: DashedLinePainter(color: Colors.black.withOpacity(0.2)),
                                      ),
                                      // Icon
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF005F99), // Darker Blue circle
                                          shape: BoxShape.circle,
                                          border: Border.all(color: const Color(0xFF0095FF), width: 4),
                                        ),
                                        child: const Icon(Icons.home_rounded, color: Colors.white, size: 20),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      properties.length.toString(),
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      "Properties",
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
                            const SizedBox(height: 32),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => AddPropertyScreen(landlordId: widget.userData['uid']),
                                        ),
                                      );
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.black,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 16),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(30),
                                      ),
                                      elevation: 0,
                                    ),
                                    child: const Text("Add Property", style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Container(
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: IconButton(
                                    onPressed: () {},
                                    icon: const Icon(Icons.sync),
                                    color: Colors.black,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Ad Card
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10.0),
                      child: SolankiAdCard(),
                    ),
                    const SizedBox(height: 24),

                    // --- MY PROPERTIES (Grid Layout) ---
                    SectionHeader(
                      title: 'My Properties', 
                      isSmall: true, 
                      bottomPadding: 4.0,
                      onSeeAll: properties.length > 3 ? () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => SeeAllPropertiesScreen(
                              properties: properties.map((p) {
                                final data = p.data() as Map<String, dynamic>;
                                data['propertyId'] = p.id;
                                return data;
                              }).toList(),
                            ),
                          ),
                        );
                      } : null,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: 0.8, // Taller cards
                        ),
                        itemCount: properties.length > 4 ? 4 : properties.length, // Showing 4 to keep grid balanced
                        itemBuilder: (context, index) {
                          final property = properties[index];
                          final data = property.data() as Map<String, dynamic>;
                          data['propertyId'] = property.id;
                          final List<dynamic>? storedImages = data['images'] as List<dynamic>?;
                          final String? firstImage = (storedImages != null && storedImages.isNotEmpty) 
                              ? (storedImages.first as String?) 
                              : null;

                          return InkWell(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => PropertyDetailScreen(propertyData: data),
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(24),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                color: Colors.grey[300], // Placeholder background
                                image: firstImage != null 
                                  ? DecorationImage(
                                      image: NetworkImage(firstImage),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                              ),
                              child: Stack(
                                children: [
                                  // Placeholder Icon if no image
                                  if (firstImage == null)
                                    Center(
                                      child: Icon(
                                        Icons.apartment_rounded,
                                        size: 48,
                                        color: Colors.grey[500],
                                      ),
                                    ),
                                  
                                  // Gradient Overlay (Always show to make text readable)
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(24),
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          Colors.black.withOpacity(0.2),
                                          Colors.black.withOpacity(0.7),
                                        ],
                                        stops: const [0.6, 0.8, 1.0],
                                      ),
                                    ),
                                  ),
                                  // Top Right Arrow
                                  Positioned(
                                    top: 12,
                                    right: 12,
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.3), // Semi-transparent
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.arrow_outward_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                  // Missing Tenant Tag
                                  if (data['tenantId'] == null)
                                    Positioned(
                                      top: 12,
                                      left: 12,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.red.withOpacity(0.9),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: const Row(
                                          children: [
                                            Icon(Icons.link_off, color: Colors.white, size: 12),
                                            SizedBox(width: 4),
                                            Text(
                                              'No Tenant Yet',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  // Bottom Content
                                  Positioned(
                                    bottom: 16,
                                    left: 16,
                                    right: 16,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          data['name'] ?? 'Property',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.location_on,
                                              color: Colors.white70,
                                              size: 14,
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                data['city'] ?? data['streetName'] ?? 'No Location',
                                                style: const TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            if (data['bedrooms'] != null && data['bedrooms'] > 0)
                                              Container(
                                                margin: const EdgeInsets.only(right: 8),
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: Colors.white.withOpacity(0.2),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  '${data['bedrooms']} Beds',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            if (data['rentAmount'] != null)
                                              Text(
                                                'AED ${(data['rentAmount'] / 1000).toStringAsFixed(0)}k/yr',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),

                    // --- 2. RENT RENEWALS CARD (Layered Design) ---
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6), // Light grey layer
                          borderRadius: BorderRadius.circular(32),
                        ),
                        child: InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => RentRenewalScreen(userData: widget.userData),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(32),
                          child: Column(
                            children: [
                            const SizedBox(height: 20),
                            Text(
                              "Property Overview",
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF1A1D1E),
                              ),
                            ),
                            const SizedBox(height: 20),
                            
                            // Inner Card (White + Blue Footer)
                            Container(
                              // Margin removed as requested
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(32), // Matched outer radius
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  // White Section
                                  Padding(
                                    padding: const EdgeInsets.all(24.0),
                                    child: Column(
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  "Rent",
                                                  style: theme.textTheme.headlineSmall?.copyWith(
                                                    fontWeight: FontWeight.bold,
                                                    color: const Color(0xFF1A1D1E),
                                                  ),
                                                ),
                                                Text(
                                                  "Renewals",
                                                  style: theme.textTheme.bodyMedium?.copyWith(
                                                    color: const Color(0xFF1A1D1E),
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            // Center Icon with Dashed Line
                                            Expanded(
                                              child: Stack(
                                                alignment: Alignment.center,
                                                children: [
                                                  CustomPaint(
                                                    size: const Size(double.infinity, 1),
                                                    painter: DashedLinePainter(color: Colors.grey.shade300),
                                                  ),
                                                  Container(
                                                    padding: const EdgeInsets.all(12),
                                                    decoration: BoxDecoration(
                                                      color: theme.colorScheme.primary,
                                                      shape: BoxShape.circle,
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: theme.colorScheme.primary.withOpacity(0.3),
                                                          blurRadius: 10,
                                                          offset: const Offset(0, 4),
                                                        ),
                                                      ],
                                                    ),
                                                    child: const Icon(Icons.home_outlined, color: Colors.white, size: 24),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Column(
                                              crossAxisAlignment: CrossAxisAlignment.end,
                                              children: [
                                            // Real "Pending" Count (Expiring < 90 Days)
                                            Text(
                                              pending.toString(),
                                              style: const TextStyle(
                                                fontSize: 24,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF1A1D1E),
                                              ),
                                            ),
                                            Text(
                                              "Pending",
                                              style: theme.textTheme.bodyMedium?.copyWith(
                                                color: const Color(0xFF1A1D1E),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 24),
                                    const Divider(height: 1, color: Color(0xFFEEEEEE)),
                                    const SizedBox(height: 16),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              "Upcoming",
                                              style: TextStyle(color: Colors.grey[500], fontSize: 12, fontWeight: FontWeight.w600),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              upcomingMonth,
                                              style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E)),
                                            ),
                                          ],
                                        ),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              "Overdue",
                                              style: TextStyle(color: Colors.grey[500], fontSize: 12, fontWeight: FontWeight.w600),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              overdue.toString(),
                                              style: TextStyle(fontWeight: FontWeight.bold, color: overdue > 0 ? Colors.red : const Color(0xFF1A1D1E)),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              // Blue Footer
                              Container(
                                padding: const EdgeInsets.symmetric(vertical: 20),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary,
                                  borderRadius: const BorderRadius.only(
                                    bottomLeft: Radius.circular(24),
                                    bottomRight: Radius.circular(24),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                  children: [
                                    _buildFooterStat("Total Leases", totalLeases.toString()),
                                    Container(width: 1, height: 30, color: Colors.white.withOpacity(0.2)),
                                    _buildFooterStat("Occupancy", "$occupancy%"),
                                    Container(width: 1, height: 30, color: Colors.white.withOpacity(0.2)),
                                    _buildFooterStat("Vacant", "${totalProperties - totalLeases}"),
                                  ],
                                ),
                              ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                    const SizedBox(height: 16),
                    
                    SectionHeader(
                      title: 'Maintenance Tickets', 
                      isSmall: true,
                      onSeeAll: tickets.length > 2 ? () {
                         Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SeeAllJobsScreen(
                              title: 'Maintenance Tickets',
                              items: tickets.map((t) {
                                final data = t.data() as Map<String, dynamic>;
                                data['id'] ??= t.id;
                                data['ticketId'] ??= t.id;
                                return data;
                              }).toList(),
                              subtitleField: 'status',
                              footerStatsBuilder: (data) {
                                final tid = (data['id'] ?? '').toString();
                                final safeTid = tid.length >= 8 ? tid.substring(0, 8).toUpperCase() : tid.toUpperCase();
                                return [
                                  {'label': 'Assigned To', 'value': data['assignedTo'] ?? 'Unassigned'},
                                  {'label': 'Type', 'value': data['category'] ?? 'General'},
                                  {'label': 'Ticket #', 'value': safeTid},
                                ];
                              },
                              itemRouteBuilder: (data) => LandlordTicketDetailScreen(ticketData: data),
                            ),
                          ),
                        );
                      } : null,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: tickets.isEmpty
                          ? Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: const Center(
                                child: Text("No recent maintenance activity."),
                              ),
                            )
                          : Column(
                              children: tickets.take(2).map((ticket) {
                                final data = ticket.data() as Map<String, dynamic>;
                                data['id'] = ticket.id;
                                data['ticketId'] = ticket.id;
                                  final rawId = (data['id'] ?? ticket.id).toString();
                                  final ticketId = rawId.length >= 8 ? rawId.substring(0, 8).toUpperCase() : rawId.toUpperCase();
                                  final category = data['category'] ?? 'General';
                                  final status = data['status'] ?? 'Open';
                                  
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 16.0),
                                    child: JobTile(
                                      title: data['title'] ?? 'Maintenance Request',
                                      subtitle: status,
                                      icon: Icons.construction_outlined,
                                      jobData: data,
                                      footerStats: [
                                        {'label': 'Assigned To', 'value': data['assignedTo'] ?? 'Unassigned'},
                                        {'label': 'Type', 'value': category},
                                        {'label': 'Ticket #', 'value': ticketId},
                                      ],
                                      onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => LandlordTicketDetailScreen(ticketData: data),
                                        ),
                                      );
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                    ),
                    
                    const SizedBox(height: 120),
                  ],
                ),
              );
              }); // End FutureBuilder
            },
          );
        },
      ),
    );
  }
  
  /// A widget that builds the list of properties AND a final "Add New" card.


  /// Builds the stat card widget for the top carousel.
  Widget _buildStatCard({ required BuildContext context, required String label, required String value, required IconData icon,}) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, color: theme.colorScheme.primary, size: 40),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: theme.textTheme.displayLarge?.copyWith(fontSize: 36),
                ),
                Text(
                  label,
                  style: theme.textTheme.titleLarge,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the list tile for the "Recent Activity" section.
  Widget _buildActivityTile({ required BuildContext context, required IconData icon, required String title, required String subtitle, VoidCallback? onTap }) {
    final theme = Theme.of(context);
    final iconColor = theme.colorScheme.primary;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: iconColor.withOpacity(0.1),
          child: Icon(icon, color: iconColor),
        ),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }


  Widget _buildFooterStat(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class DashedLinePainter extends CustomPainter {
  final Color color;
  DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    double dashWidth = 5, dashSpace = 5, startX = 0;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    while (startX < size.width) {
      canvas.drawLine(Offset(startX, 0), Offset(startX + dashWidth, 0), paint);
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}