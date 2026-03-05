import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:realty_soln/app/services/payment_service.dart';
import 'package:realty_soln/app/services/rating_service.dart';
import 'package:realty_soln/data/models/rating_model.dart';
import 'package:realty_soln/presentation/widgets/rating_dialog.dart';
import 'package:realty_soln/app/services/payment_transaction_service.dart';
import 'package:realty_soln/presentation/screens/main_dashboard_shell.dart';
import 'package:realty_soln/presentation/widgets/upcoming_schedule_card.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:realty_soln/presentation/screens/appointment_detail_screen.dart';
import 'package:realty_soln/presentation/screens/rent_payment_screen.dart';

import 'package:realty_soln/presentation/widgets/profile_header.dart';
import 'package:realty_soln/presentation/screens/report_issue_screen.dart';
import 'package:realty_soln/presentation/screens/documents_screen.dart';
import 'package:realty_soln/presentation/screens/pending_tickets_screen.dart';
import 'package:realty_soln/presentation/screens/tenant_ticket_detail_screen.dart';
import 'package:realty_soln/presentation/widgets/concern_dialog.dart';
import 'package:realty_soln/presentation/screens/raise_concern_screen.dart';
import 'package:realty_soln/presentation/widgets/solanki_ad_card.dart';
import 'package:realty_soln/presentation/widgets/section_header.dart';
import 'package:realty_soln/presentation/widgets/job_tile.dart';
import 'package:realty_soln/presentation/screens/see_all_jobs_screen.dart';

class TenantDashboard extends StatelessWidget {
  final Map<String, dynamic> userData;
  final Map<String, dynamic> propertyData;
  final String propertyId;
  final HistoryCallback onReportIssue;

  const TenantDashboard({
    super.key,
    required this.userData,
    required this.onReportIssue,
    required this.propertyData,
    required this.propertyId,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          children: [
            // 1. Header
            ProfileHeader(
              userName: userData['fullName'] ?? 'Tenant',
              showSearchBar: false,
              showFilters: false,
            ),
            
            
            const SizedBox.shrink(),
            
            const SizedBox.shrink(),
            
            // Content with horizontal padding
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),

                const SizedBox(height: 24),

                // 2. Summary Card
                _buildSummaryCard(context),
                const SizedBox(height: 24),

                const SizedBox(height: 24),

                // 3. Categories
                _buildCategories(context),
                const SizedBox(height: 32),

                // Ad Card
                const SolankiAdCard(),
                const SizedBox(height: 24),

                // Actionable Tickets (Bids Received)
                _buildActionableTicketsSection(context),
                
                // 4. Upcoming Schedule
                Text("Upcoming Schedule", style: theme.textTheme.titleLarge),
                const SizedBox(height: 16),
                _ScheduleCarousel(
                  tenantId: userData['uid'],
                  propertyId: propertyId,
                ),
                const SizedBox(height: 32),

                // 5. Payment Status
                Text("Payment Status", style: theme.textTheme.titleLarge),
                const SizedBox(height: 16),
                _PaymentStatusGrid(
                  userData: userData,
                  propertyId: propertyId,
                  propertyData: propertyData,
                ),
                
                const SizedBox(height: 100),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}



  Widget _buildActionableTicketsSection(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirestoreService().getActionableTicketsForTenant(userData['uid'], propertyId: propertyId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const SizedBox.shrink(); 
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const SizedBox.shrink();
        }

        final tickets = snapshot.data!.docs;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: "Review Offers",
              isSmall: true,
              onSeeAll: tickets.length > 3 ? () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SeeAllJobsScreen(
                      title: "Review Offers",
                      items: tickets.map((t) {
                        final data = t.data() as Map<String, dynamic>;
                        data['id'] ??= t.id;
                        data['ticketId'] ??= t.id;
                        return data;
                      }).toList(),
                      subtitleField: 'status',
                      subtitleOverride: 'ACTION',
                      subtitleColor: Colors.red,
                      footerStatsBuilder: (data) {
                        final tid = (data['id'] ?? '').toString();
                        final safeTid = tid.length >= 8 ? tid.substring(0, 8).toUpperCase() : tid.toUpperCase();
                        return [
                          {'label': 'Type', 'value': data['category'] ?? 'General'},
                          {'label': 'Ticket #', 'value': safeTid},
                          {'label': 'Status', 'value': 'Review'},
                        ];
                      },
                      itemRouteBuilder: (data) => TenantTicketDetailScreen(ticketData: data),
                    ),
                  ),
                );
              } : null,
            ),
            ...tickets.take(3).map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              data['ticketId'] = doc.id;
              
              return Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: JobTile(
                  title: data['title'] ?? 'Ticket',
                  subtitle: 'ACTION',
                  subtitleColor: Colors.red,
                  icon: Icons.gavel_rounded,
                  jobData: data,
                  footerStats: [
                    {'label': 'Best Bid', 'value': "AED ${data['lowestBidMaxAmount'] ?? 0}"},
                    {'label': 'Action', 'value': 'Review'},
                    {'label': 'Ticket #', 'value': doc.id.length >= 8 ? doc.id.substring(0, 8).toUpperCase() : doc.id.toUpperCase()},
                  ],
                  onTap: () {
                     Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => TenantTicketDetailScreen(ticketData: data),
                      ),
                    );
                  },
                ),
              );
            }),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }

  Widget _buildCategories(BuildContext context) {
    final categories = [
      {
        'icon': Icons.home_work_outlined, 
        'label': 'Rent', 
        'screen': RentPaymentScreen(
          userData: userData,
          propertyData: propertyData,
          propertyId: propertyId,
        )
      },
      {
        'icon': Icons.build_outlined, 
        'label': 'Fix', 
        'screen': ReportIssueScreen(
          userData: userData,
          selectedPropertyId: propertyId,
          selectedLandlordId: propertyData['landlordId'],
        )
      },
      {
        'icon': Icons.description_outlined, 
        'label': 'Docs', 
        'screen': DocumentsScreen(
          userData: userData, 
          firestoreService: FirestoreService(),
          selectedLandlordId: propertyData['landlordId'],
        )
      },
      {'icon': Icons.history, 'label': 'Status', 'screen': const PendingTicketsScreen()},
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: categories.map((cat) {
        return GestureDetector(
          onTap: () {
            if (cat['onTap'] != null) {
              (cat['onTap'] as VoidCallback)();
            } else if (cat['screen'] != null) {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => cat['screen'] as Widget),
              );
            }
          },
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFFE5E7EB), // Darker grey
                  shape: BoxShape.circle,
                ),
                child: Icon(cat['icon'] as IconData, size: 28),
              ),
              const SizedBox(height: 8),
              Text(
                cat['label'] as String? ?? 'Unknown',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSummaryCard(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('maintenance_tickets')
          .where('tenantId', isEqualTo: userData['uid'])
          .where('propertyId', isEqualTo: propertyId)
          .where('status', isNotEqualTo: 'Closed') // dynamic active tickets
          .snapshots(),
      builder: (context, snapshot) {
        final count = snapshot.hasData ? snapshot.data!.docs.length : 0;
        
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF0091EA), // Bright Blue
            borderRadius: BorderRadius.circular(32),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "MY",
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        "Total",
                        style: TextStyle(
                          color: Colors.black.withOpacity(0.6),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  
                  // Center Icon
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.2), // Darker info bubble
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.confirmation_number_outlined, color: Colors.white, size: 24),
                  ),
                  
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                       Text(
                        count.toString(),
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        "Tickets",
                        style: TextStyle(
                          color: Colors.black.withOpacity(0.6),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                     Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PendingTicketsScreen()),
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
                  child: const Text(
                    "View Status",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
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
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _ScheduleCarousel extends StatelessWidget {
  final String tenantId;
  final String propertyId;
  
  const _ScheduleCarousel({
    required this.tenantId,
    required this.propertyId,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('maintenance_tickets')
          .where('tenantId', isEqualTo: tenantId)
          .where('propertyId', isEqualTo: propertyId)
          .where('status', isEqualTo: 'In Progress')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const SizedBox.shrink(); // Fail gracefully
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(32),
            ),
            child: const Center(child: Text("No upcoming appointments")),
          );
        }
        final tickets = snapshot.data!.docs;
        
        // Sort by createdAt descending to show the latest appointment/ticket
        tickets.sort((a, b) {
          final aData = a.data() as Map<String, dynamic>;
          final bData = b.data() as Map<String, dynamic>;
          final aTime = aData['createdAt'] as Timestamp?;
          final bTime = bData['createdAt'] as Timestamp?;
          if (aTime == null && bTime == null) return 0;
          if (aTime == null) return 1;
          if (bTime == null) return -1;
          return bTime.compareTo(aTime);
        });

        final doc = tickets.first;
        final data = doc.data() as Map<String, dynamic>;
        
        // Ensure ticketId is available
        final ticketId = data['ticketId']?.toString() ?? doc.id;
        final shortId = ticketId.length >= 8 ? ticketId.substring(0, 8) : ticketId;

        return GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => AppointmentDetailScreen(ticketData: data)),
            );
          },
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6), // Grey outer layer
              borderRadius: BorderRadius.circular(32),
            ),
            child: Column(
              children: [
                // Title in grey section
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                  child: Text(
                    data['title'] ?? 'Appointment',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1A1D1E),
                      fontSize: 16,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                
                // Inner Card (White + Blue Footer)
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(32),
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
                                SizedBox(
                                  width: 80,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        data['status']?.toString().toUpperCase() ?? 'IN PR...',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF1A1D1E),
                                          fontSize: 18,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        data['category'] ?? 'General',
                                        style: const TextStyle(
                                          color: Color(0xFF1A1D1E),
                                          fontWeight: FontWeight.w500,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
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
                                          color: Theme.of(context).colorScheme.primary,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
                                              blurRadius: 10,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: const Icon(Icons.build_circle_outlined, color: Colors.white, size: 24),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1A1D1E),
                                      ),
                                    ),
                                    const Text(
                                      "Updated",
                                      style: TextStyle(
                                        color: Color(0xFF1A1D1E),
                                        fontWeight: FontWeight.w500,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),
                            // Bottom Details Row
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "Created",
                                      style: TextStyle(color: Colors.grey[400], fontSize: 12, fontWeight: FontWeight.w500),
                                    ),
                                    const SizedBox(height: 4),
                                      Text(
                                        data['scheduledDate'] != null 
                                          ? DateFormat('dd MMM yyyy - hh:mm a').format((data['scheduledDate'] as Timestamp).toDate())
                                          : _getAvailabilityDisplay(data),
                                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E), fontSize: 13),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      "Priority",
                                      style: TextStyle(color: Colors.grey[400], fontSize: 12, fontWeight: FontWeight.w500),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      data['priority'] ?? 'Medium',
                                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E), fontSize: 14),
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
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(24),
                            bottomRight: Radius.circular(24),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _buildFooterStat("Assigned", "Vendor"),
                            Container(width: 1, height: 30, color: Colors.white.withOpacity(0.2)),
                            _buildFooterStat("Type", data['category'] ?? 'General'),
                            Container(width: 1, height: 30, color: Colors.white.withOpacity(0.2)),
                            _buildFooterStat("Ticket #", shortId),
                          ],
                        ),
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
  }

  Widget _buildFooterStat(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.8),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
  String _getAvailabilityDisplay(Map<String, dynamic> data) {
    if (data['availabilityStart'] != null && data['availabilityEnd'] != null) {
       final start = (data['availabilityStart'] as Timestamp).toDate();
       final end = (data['availabilityEnd'] as Timestamp).toDate();
       
       if (start.year == end.year && start.month == end.month && start.day == end.day) {
          return "${DateFormat('dd MMM').format(start)}: ${DateFormat('h:mm a').format(start)} - ${DateFormat('h:mm a').format(end)}";
       } else {
          return "${DateFormat('dd MMM, h:mm a').format(start)} - ${DateFormat('dd MMM, h:mm a').format(end)}";
       }
    }

    if (data['availabilityTime'] != null) {
        return DateFormat('dd MMM yyyy - hh:mm a').format((data['availabilityTime'] as Timestamp).toDate());
    }

    return "Date Pending";
  }
}

class _PaymentStatusGrid extends StatelessWidget {
  final Map<String, dynamic> userData;
  final String propertyId;
  final Map<String, dynamic> propertyData;
  
  const _PaymentStatusGrid({
    required this.userData,
    required this.propertyId,
    required this.propertyData,
  });

  @override
  Widget build(BuildContext context) {
    print("DEBUG: Checking renewal notices for tenantId: ${userData['uid']} and propertyId: $propertyId");
    // Show BOTH renewal notices AND monthly payments
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('renewalNotices')
          .where('tenantId', isEqualTo: userData['uid'])
          .where('propertyId', isEqualTo: propertyId)
          .where('status', isEqualTo: 'pending')
          .limit(1)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          print("DEBUG: Error checking notices: ${snapshot.error}");
        }
        
        if (snapshot.hasData) {
           print("DEBUG: Found ${snapshot.data!.docs.length} notices");
        }

        final bool hasRenewalNotice = snapshot.hasData && snapshot.data!.docs.isNotEmpty;
        Map<String, dynamic>? notice;
        
        if (hasRenewalNotice) {
          notice = snapshot.data!.docs.first.data() as Map<String, dynamic>;
          notice['id'] = snapshot.data!.docs.first.id;
        }
        
        return Column(
          children: [
            // Show renewal notice if exists
            if (hasRenewalNotice && notice != null) ...[
              _buildRenewalCard(context, notice),
              const SizedBox(height: 16),
            ],
            
            // Always show monthly payment card
            _buildStandardPaymentCard(context),
          ],
        );
      },
    );
  }

  Widget _buildStandardPaymentCard(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    
    return StreamBuilder<DocumentSnapshot>(
      stream: FirestoreService().getRentPaymentStatus(userData['uid'], propertyId, monthKey),
      builder: (context, paymentSnapshot) {
        final isPaid = paymentSnapshot.hasData && paymentSnapshot.data!.exists;

        return Builder(
          builder: (context) {
            // Default/Loading values
            String amountDisplay = "...";
            String dateDisplay = "...";
            String propertyName = "Loading...";
            String unitNumber = "";
            bool hasActiveLease = false;
            
            final data = propertyData;
            final annualRent = (data['rentAmount'] as num?)?.toDouble() ?? 0.0;
            final monthlyRent = annualRent / 12; 
            
            if (monthlyRent > 0) {
               amountDisplay = NumberFormat('#,##0').format(monthlyRent);
               hasActiveLease = true;
            } else {
               amountDisplay = "0";
            }
            
            // Dynamic Due Date Logic:
            // If rent is NOT paid for current month, Due Date is 1st of THIS month.
            // If rent IS paid, Due Date is 1st of NEXT month.
            final now = DateTime.now();
            DateTime calculatedDueDate;
            if (isPaid) {
                calculatedDueDate = DateTime(now.year, now.month + 1, 1);
            } else {
                calculatedDueDate = DateTime(now.year, now.month, 1);
            }
            dateDisplay = DateFormat('MMM d, yyyy').format(calculatedDueDate);
            
            propertyName = data['name'] ?? "Unknown Property";
            unitNumber = data['unitNumber'] ?? "";

            return Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6), // Standard Grey Outer Layer
                borderRadius: BorderRadius.circular(32),
              ),
              child: Column(
                children: [
                  // Grey Section Title
                  Padding(
                    padding: const EdgeInsets.only(top: 20, bottom: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          isPaid ? "Payment Completed" : "Upcoming Payment",
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF1A1D1E),
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Inner Card (White + Blue/Green Footer)
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(32),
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
                        // White Section Content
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
                                        "Monthly",
                                        style: theme.textTheme.bodyMedium?.copyWith(
                                          color: const Color(0xFF1A1D1E),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  
                                  // Center Icon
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
                                            color: isPaid ? Colors.green : theme.colorScheme.primary,
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: (isPaid ? Colors.green : theme.colorScheme.primary).withOpacity(0.3),
                                                blurRadius: 10,
                                                offset: const Offset(0, 4),
                                              ),
                                            ],
                                          ),
                                          child: Icon(
                                            isPaid ? Icons.check_rounded : Icons.payment_rounded, 
                                            color: Colors.white, 
                                            size: 24
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  
                                  // Right Side (Amount)
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        amountDisplay,
                                        style: TextStyle(
                                          fontSize: hasActiveLease ? 24 : 18,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFF1A1D1E),
                                        ),
                                      ),
                                      if (hasActiveLease)
                                        Text(
                                          "AED",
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
                              const SizedBox(height: 24),
                              
                              // Property Details
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        "Property",
                                        style: TextStyle(color: Colors.grey[400], fontSize: 12, fontWeight: FontWeight.w500),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        propertyName,
                                        style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E), fontSize: 14),
                                      ),
                                    ],
                                  ),
                                  if (unitNumber.isNotEmpty)
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          "Unit",
                                          style: TextStyle(color: Colors.grey[400], fontSize: 12, fontWeight: FontWeight.w500),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          unitNumber,
                                          style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E), fontSize: 14),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                              
                              const SizedBox(height: 24),
                              
                              // Pay Button (or Paid Status)
                              SizedBox(
                                width: double.infinity,
                                child: isPaid 
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(vertical: 16),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: Colors.green.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(color: Colors.green.withOpacity(0.3)),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: const [
                                          Icon(Icons.check_circle, color: Colors.green, size: 20),
                                          SizedBox(width: 8),
                                          Text(
                                            "Payment Received",
                                            style: TextStyle(
                                              color: Colors.green,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : ElevatedButton(
                                      onPressed: () {
                                         Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => RentPaymentScreen(
                                              userData: userData,
                                              propertyData: propertyData,
                                              propertyId: propertyId,
                                            ),
                                          ),
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.black, 
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(vertical: 16),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        elevation: 0,
                                      ),
                                      child: const Text(
                                        "Pay Now",
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                              ),
                            ],
                          ),
                        ),
                        
                        // Footer (Blue or Green)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          decoration: BoxDecoration(
                            color: isPaid ? Colors.green : theme.colorScheme.primary,
                            borderRadius: const BorderRadius.only(
                              bottomLeft: Radius.circular(24),
                              bottomRight: Radius.circular(24),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _buildFooterStat("Status", isPaid ? "Paid" : "Pending"),
                              Container(width: 1, height: 30, color: Colors.white.withOpacity(0.2)),
                              _buildFooterStat("Due Date", dateDisplay),
                              Container(width: 1, height: 30, color: Colors.white.withOpacity(0.2)),
                              _buildFooterStat("Method", isPaid ? "Card" : "Online"),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }
        );
      }
    );
  }

  Widget _buildRenewalCard(BuildContext context, Map<String, dynamic> notice) {
    final theme = Theme.of(context);
    final increasedAmount = (notice['newRent'] as num) - (notice['currentRent'] as num);
    final increasedPercent = ((increasedAmount / (notice['currentRent'] as num)) * 100).toStringAsFixed(1);
    
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6), // Standard Grey Outer Layer
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        children: [
          // Grey Section Title
          Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.orange[800], size: 20),
                const SizedBox(width: 8),
                Text(
                  "Action Required",
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1A1D1E),
                  ),
                ),
              ],
            ),
          ),
          
          // Inner Card (White + Blue Footer)
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(32),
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
                // White Section Content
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
                                "Renewal",
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF1A1D1E),
                                ),
                              ),
                              Text(
                                "Proposal",
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: const Color(0xFF1A1D1E),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          
                          // Center Icon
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
                                  child: const Icon(Icons.autorenew_rounded, color: Colors.white, size: 24),
                                ),
                              ],
                            ),
                          ),
                          
                          // Right Side (New Rent)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                NumberFormat.compact().format(notice['newRent']),
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1A1D1E),
                                ),
                              ),
                              Text(
                                "AED / Year",
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: const Color(0xFF1A1D1E),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      
                      // Message & Fee Info
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.blue.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.blue.withOpacity(0.1)),
                        ),
                        child: Column(
                          children: [
                            Text(
                              "Your landlord has proposed a new rent amount for the upcoming year.",
                              style: TextStyle(color: Colors.grey[700], fontSize: 13),
                              textAlign: TextAlign.center,
                            ),
                            if (notice['totalFee'] != null) ...[
                              const SizedBox(height: 12),
                              const Divider(),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "Renewal Fee",
                                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                                  ),
                                  Text(
                                    "AED ${NumberFormat('#,##0').format(notice['renewalFee'] ?? 1000)}",
                                    style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "VAT (5%)",
                                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                                  ),
                                  Text(
                                    "AED ${NumberFormat('#,##0').format(notice['vatAmount'] ?? 50)}",
                                    style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    "Total Renewal Cost",
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                  Text(
                                    "AED ${NumberFormat('#,##0').format(notice['totalFee'])}",
                                    style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.primary, fontSize: 15),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                              child: OutlinedButton(
                              onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => RaiseConcernScreen(
                                        title: "Raise Concern on Renewal",
                                        entityId: notice['id'],
                                        entityType: "Rent Renewal",
                                      ),
                                    ),
                                  );
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.orange,
                                side: const BorderSide(color: Colors.orange),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                              child: const Text("Raise Concern"),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                final double totalFee = (notice['totalFee'] as num?)?.toDouble() ?? 0.0;
                                
                                try {
                                  // 1. Initialize and Present Stripe Payment Sheet
                                  if (totalFee > 0) {
                                    final paymentService = PaymentService();
                                    final transactionService = PaymentTransactionService();

                                    await paymentService.initPaymentSheet(
                                      amount: totalFee,
                                      currency: 'AED',
                                    );

                                    await paymentService.presentPaymentSheet();

                                    // 2. Record transaction
                                    await transactionService.createTransaction(
                                      ticketId: notice['id'],
                                      vendorId: 'ren-admin', // Admin fee
                                      landlordId: notice['landlordId'] ?? '',
                                      amount: totalFee,
                                      description: 'Renewal Fee for Property: ${propertyData['name']}',
                                      status: 'completed',
                                      type: 'renewal_payment',
                                    );
                                  }

                                  // 3. Accept Renewal Offer
                                  await FirestoreService().acceptRenewalOffer(
                                    notice['id'], 
                                    userData['uid']
                                  );
                                  
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Payment Successful! Lease renewal accepted.'),
                                        backgroundColor: Colors.green,
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    String errorMessage = 'Error: $e';
                                    Color backgroundColor = Colors.red;

                                    if (e.toString().contains('canceled')) {
                                      errorMessage = 'Payment canceled';
                                      backgroundColor = Colors.grey.shade700;
                                    }

                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(errorMessage),
                                        backgroundColor: backgroundColor,
                                      ),
                                    );
                                  }
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                elevation: 0,
                              ),
                              child: const Text("Accept"),
                            ),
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
                      _buildFooterStat("Increase", "+${NumberFormat.compact().format(increasedAmount)}"),
                      Container(width: 1, height: 30, color: Colors.white.withOpacity(0.2)),
                      _buildFooterStat("Percent", "+$increasedPercent%"),
                      Container(width: 1, height: 30, color: Colors.white.withOpacity(0.2)),
                      _buildFooterStat("Expires", DateFormat('dd MMM').format((notice['expiresAt'] as Timestamp).toDate())),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooterStat(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.8),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

// Dashed Line Painter
class DashedLinePainter extends CustomPainter {
  final Color color;
  
  DashedLinePainter({required this.color});
  
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    
    const dashWidth = 5;
    const dashSpace = 3;
    double startX = 0;
    
    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX, 0),
        Offset(startX + dashWidth, 0),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }
  
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}