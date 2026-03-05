import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:realty_soln/presentation/widgets/profile_header.dart';
import 'package:realty_soln/presentation/widgets/section_header.dart';
import 'package:realty_soln/presentation/screens/job_detail_screen.dart';
import 'package:realty_soln/presentation/screens/job_completion_screen.dart';
import 'package:realty_soln/presentation/screens/bid_detail_screen.dart';
import 'package:realty_soln/presentation/widgets/job_tile.dart';
import 'package:realty_soln/presentation/screens/see_all_jobs_screen.dart';

class VendorDashboard extends StatefulWidget {
  final Map<String, dynamic> userData;
  const VendorDashboard({super.key, required this.userData});

  @override
  State<VendorDashboard> createState() => _VendorDashboardState();
}

class _VendorDashboardState extends State<VendorDashboard> {
  // --- Add FirestoreService instance ---
  final FirestoreService _firestoreService = FirestoreService();
  final PageController _pageController = PageController();
  int _currentPage = 0;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    // Resolve vendor type once for the timer
    String effectiveVendorType = widget.userData['vendorType'] ?? 'In-house';
    final List<dynamic>? tags = widget.userData['tags'] is List ? widget.userData['tags'] : null;
    if (widget.userData['vendorType'] == null && tags != null) {
      if (tags.contains('third-party')) effectiveVendorType = 'Third-party';
      else if (tags.contains('inhouse')) effectiveVendorType = 'In-house';
    }

    // Refresh the dashboard every minute to update the "10-minute window" for new tickets
    if (effectiveVendorType == 'Third-party') {
      _refreshTimer = Timer.periodic(const Duration(seconds: 30), (timer) { // More frequent refresh for debug
        if (mounted) setState(() {});
      });
    }
  }

  // Base template for stats
  final List<Map<String, dynamic>> _statItems = [
    {'label': 'New Jobs', 'value': '...', 'icon': Icons.new_releases_outlined},
    {'label': 'In Progress', 'value': '5', 'icon': Icons.construction_outlined},
    {'label': 'Completed', 'value': '32', 'icon': Icons.check_circle_outline_rounded},
    {'label': 'Rating', 'value': '5.0', 'icon': Icons.star_rate_rounded},
  ];

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Widget build(BuildContext context) {
    // Resolve vendorType from tags if the field is missing (legacy/bug support)
    // Default back to 'In-house' to avoid breaking legacy users, but show a warning if ambiguous.
    String effectiveVendorType = widget.userData['vendorType'] ?? 'In-house';
    final List<dynamic>? tags = widget.userData['tags'] is List ? widget.userData['tags'] : null;
    final bool isUntyped = widget.userData['vendorType'] == null && tags == null;

    if (widget.userData['vendorType'] == null && tags != null) {
      if (tags.contains('third-party')) effectiveVendorType = 'Third-party';
      else if (tags.contains('inhouse')) effectiveVendorType = 'In-house';
    }

    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProfileHeader(
            userName: widget.userData['fullName'] ?? 'Vendor',
            showSearchBar: false,
            showFilters: false,
          ),
          
          // Single unified stream for user profile to stay in sync
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('users').doc(widget.userData['uid']).snapshots(),
            builder: (context, userSnapshot) {
              if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
                return const Center(child: CircularProgressIndicator());
              }
              
              final currentProfile = userSnapshot.data!.data() as Map<String, dynamic>;
              
              // Resolve vendorType correctly
              String effectiveVendorType = currentProfile['vendorType'] ?? 'In-house';
              final List<dynamic>? tags = currentProfile['tags'] is List ? currentProfile['tags'] : null;
              if (currentProfile['vendorType'] == null && tags != null) {
                if (tags.contains('third-party')) effectiveVendorType = 'Third-party';
                else if (tags.contains('inhouse')) effectiveVendorType = 'In-house';
              }

              // Unified Tag logic
              final Set<String> tagSet = _buildUnifiedTagSet(currentProfile);

              return StreamBuilder<QuerySnapshot>(
                stream: _firestoreService.getNewTicketsForVendors(
                  effectiveVendorType,
                  vendorTags: tagSet.toList(),
                ),
                builder: (context, newTicketsSnapshot) {
                  final newTickets = newTicketsSnapshot.data?.docs ?? [];
                  
                  // Wrap everything in a FutureBuilder to filter tickets once for the whole dashboard
                  return FutureBuilder<List<QueryDocumentSnapshot>>(
                    future: _filterTicketsWithoutVendorBids(newTickets, widget.userData['uid']),
                    builder: (context, filteredSnapshot) {
                      final filteredTickets = filteredSnapshot.data ?? [];
                      final newTicketCount = filteredTickets.length;

                      return FutureBuilder<Map<String, int>>(
                        future: _firestoreService.getVendorStats(widget.userData['uid']),
                        builder: (context, statsSnapshot) {
                          final stats = statsSnapshot.data ?? {'inProgress': 0, 'completed': 0};
                          
                          // Construct stats list
                          final List<Map<String, dynamic>> displayStats = [
                            {'label': 'New Jobs', 'value': newTicketCount.toString(), 'icon': Icons.new_releases_outlined},
                            {'label': 'In Progress', 'value': stats['inProgress'].toString(), 'icon': Icons.construction_outlined},
                            {'label': 'Completed', 'value': stats['completed'].toString(), 'icon': Icons.check_circle_outline_rounded},
                          ];
                          
                          final double r = (currentProfile['rating'] ?? 0.0).toDouble();
                          final String ratingVal = r.toStringAsFixed(1);
                          
                          // Add Rating to stats
                          final statsWithRating = [
                            ...displayStats,
                            {'label': 'Rating', 'value': ratingVal, 'icon': Icons.star_rate_rounded}
                          ];
                          
                          return Column(
                            key: ValueKey('stats_${filteredTickets.length}'), // Force update when count changes
                            children: [
                              SizedBox(
                                height: 200,
                                child: PageView.builder(
                                  physics: const BouncingScrollPhysics(),
                                  controller: _pageController,
                                  itemCount: statsWithRating.length,
                                  onPageChanged: (int page) {
                                    setState(() {
                                      _currentPage = page;
                                    });
                                  },
                                  itemBuilder: (context, index) {
                                    final item = statsWithRating[index];
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                                      child: _buildStatCard(
                                        context: context,
                                        label: (item['label'] as String?) ?? 'Unknown',
                                        value: (item['value'] as String?) ?? '0',
                                        icon: (item['icon'] as IconData?) ?? Icons.info_outline,
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(statsWithRating.length, (index) {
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
                            ],
                          );
                        },
                      );
                    },
                  );
                },
              );
            },
          ),
          
          // My Active Jobs Section
          StreamBuilder<QuerySnapshot>(
            stream: _firestoreService.getAssignedJobsForVendor(widget.userData['uid']),
            builder: (context, activeSnapshot) {
              final activeJobs = activeSnapshot.data?.docs ?? [];
              final displayJobs = activeJobs.take(3).toList();
              
              return Column(
                children: [
                   SectionHeader(
                    title: 'My Active Jobs', 
                    isSmall: true,
                    onSeeAll: activeJobs.length > 3 ? () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SeeAllJobsScreen(
                            title: 'My Active Jobs',
                            items: activeJobs.map((j) {
                              final d = j.data() as Map<String, dynamic>;
                              d['ticketId'] ??= j.id;
                              return d;
                            }).toList(),
                            subtitleField: 'status',
                            showCompleteButton: true,
                            itemRouteBuilder: (data) => JobCompletionScreen(
                              ticketData: data,
                              userData: widget.userData,
                            ),
                          ),
                        ),
                      );
                    } : null,
                  ),
                  if (activeSnapshot.connectionState == ConnectionState.waiting)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10.0),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (activeSnapshot.hasError)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: Text("Error: ${activeSnapshot.error}"),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: displayJobs.isEmpty
                          ? const Card(child: ListTile(title: Text("No active jobs.")))
                          : Column(
                              children: displayJobs.map((job) {
                                final data = job.data() as Map<String, dynamic>;
                                data['ticketId'] ??= job.id;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12.0),
                                  child: JobTile(
                                    title: data['title'] ?? 'Active Job',
                                    subtitle: 'In Progress',
                                    icon: _getIconForCategory(data['category']),
                                    showCompleteButton: true,
                                    jobData: data,
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => JobCompletionScreen(
                                            ticketData: data,
                                            userData: widget.userData,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                    ),
                ],
              );
            },
          ),
          
          // My Submitted Bids Section
          StreamBuilder<QuerySnapshot>(
            stream: _firestoreService.getBidsForVendor(widget.userData['uid']),
            builder: (context, snapshot) {
              final allBids = snapshot.data?.docs ?? [];
              // Filter out successful bids - they should only be in "Active Jobs"
              final bids = allBids.where((doc) {
                final status = (doc.data() as Map<String, dynamic>)['status']?.toString().toLowerCase();
                return status != 'accepted' && status != 'approved';
              }).toList();
              
              final displayBids = bids.take(3).toList();

              return Column(
                children: [
                  SectionHeader(
                    title: 'My Submitted Bids', 
                    isSmall: true,
                    onSeeAll: bids.length > 3 ? () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SeeAllJobsScreen(
                            title: 'My Submitted Bids',
                            items: bids.map((b) {
                              final d = b.data() as Map<String, dynamic>;
                              // Parent doc is the ticket
                              d['bidId'] ??= b.id;
                              d['ticketId'] ??= b.reference.parent.parent?.id; 
                              return d;
                            }).toList(),
                            subtitleField: 'status',
                            icon: Icons.gavel_rounded,
                            footerStatsBuilder: (data) => [
                              {'label': 'Category', 'value': data['ticketCategory'] ?? 'N/A'},
                              {'label': 'Bid Amount', 'value': 'AED ${data['amount'] ?? data['maxAmount'] ?? 0}'},
                              {'label': 'Status', 'value': data['status'] ?? 'Pending'},
                            ],
                            itemRouteBuilder: (data) => BidDetailScreen(
                              bidData: data,
                              userData: widget.userData,
                            ),
                          ),
                        ),
                      );
                    } : null,
                  ),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10.0),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (snapshot.hasError)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: Text("Note: Bids will appear here once you place one."),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: displayBids.isEmpty
                          ? const Card(child: ListTile(title: Text("You haven't placed any bids yet.")))
                          : Column(
                              children: displayBids.map((bid) {
                                final data = bid.data() as Map<String, dynamic>;
                                data['bidId'] ??= bid.id;
                                data['ticketId'] ??= bid.reference.parent.parent?.id;
                                final status = data['status'] ?? 'Pending';

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12.0),
                                  child: JobTile(
                                    title: data['ticketTitle'] ?? 'Maintenance Job',
                                    subtitle: status,
                                    icon: Icons.gavel_rounded,
                                    jobData: {
                                      'category': data['ticketCategory'],
                                      'priority': 'Medium',
                                    },
                                    footerStats: [
                                      {'label': 'Category', 'value': data['ticketCategory'] ?? 'N/A'},
                                      {'label': 'Bid Amount', 'value': 'AED ${data['amount'] ?? data['maxAmount'] ?? 0}'},
                                      {'label': 'Status', 'value': status},
                                    ],
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => BidDetailScreen(
                                            bidData: data,
                                            userData: widget.userData,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                    ),
                ],
              );
            },
          ),
          
          // New Bids Section using a fresh profile stream to stay in sync
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('users').doc(widget.userData['uid']).snapshots(),
            builder: (context, userSnapshot) {
              if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
                return const SizedBox.shrink();
              }
              
              final currentProfile = userSnapshot.data!.data() as Map<String, dynamic>;
              String effectiveVendorType = currentProfile['vendorType'] ?? 'In-house';
              final Set<String> tagSet = _buildUnifiedTagSet(currentProfile);

              return StreamBuilder<QuerySnapshot>(
                stream: _firestoreService.getNewTicketsForVendors(
                  effectiveVendorType,
                  vendorTags: tagSet.toList(),
                ),
                builder: (context, snapshot) {
                  final newTickets = snapshot.data?.docs ?? [];
                  
                  return FutureBuilder<List<QueryDocumentSnapshot>>(
                    future: _filterTicketsWithoutVendorBids(newTickets, widget.userData['uid']),
                    builder: (context, filteredSnapshot) {
                      final filteredTickets = filteredSnapshot.data ?? [];
                      final displayTickets = filteredTickets.take(3).toList();
                      
                      return Column(
                        children: [
                          SectionHeader(
                            title: 'New Bids', 
                            isSmall: true,
                            onSeeAll: filteredTickets.length > 3 ? () {
                               Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SeeAllJobsScreen(
                                    title: 'New Bids',
                                    items: filteredTickets.map((t) {
                                      final d = t.data() as Map<String, dynamic>;
                                      d['ticketId'] ??= t.id;
                                      return d;
                                    }).toList(),
                                    subtitleField: 'status',
                                    itemRouteBuilder: (data) => JobDetailScreen(
                                      ticketData: data,
                                      userData: widget.userData,
                                    ),
                                  ),
                                ),
                              );
                            } : null,
                          ),
                          if (filteredSnapshot.connectionState == ConnectionState.waiting)
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10.0),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10.0),
                              child: filteredTickets.isEmpty
                                  ? const Card(child: ListTile(title: Text("No new jobs available for bidding.")))
                                  : Column(
                                      children: displayTickets.map((ticket) {
                                        final data = ticket.data() as Map<String, dynamic>;
                                        data['ticketId'] ??= ticket.id;
                                        return Padding(
                                          padding: const EdgeInsets.only(bottom: 12.0),
                                          child: JobTile(
                                            title: data['title'] ?? 'New Job',
                                            subtitle: 'New',
                                            icon: _getIconForCategory(data['category']),
                                            jobData: data,
                                            onTap: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => JobDetailScreen(
                                                    ticketData: data,
                                                    userData: widget.userData,
                                                  ),
                                                ),
                                              ).then((value) {
                                                if (value == true && mounted) {
                                                  setState(() {});
                                                }
                                              });
                                            },
                                          ),
                                        );
                                      }).toList(),
                                    ),
                            ),
                        ],
                      );
                    },
                  );
                },
              );
            },
          ),
          const SizedBox(height: 120),
        ],
      ),
    );
  }

  // --- Unified Tag Logic ---
  Set<String> _buildUnifiedTagSet(Map<String, dynamic> profile) {
    final Set<String> tagSet = {};
    void addTags(dynamic data) {
      if (data is List) {
        for (final e in data) {
          final t = e.toString().trim();
          if (t.isNotEmpty) {
            tagSet.add(t);
            tagSet.add(t.toLowerCase());
            tagSet.add(t.toUpperCase());
            if (t.length > 0) {
              tagSet.add(t[0].toUpperCase() + t.substring(1).toLowerCase());
            }
          }
        }
      } else if (data is String) {
        final t = data.trim();
        if (t.isNotEmpty) {
          tagSet.add(t);
          tagSet.add(t.toLowerCase());
          tagSet.add(t.toUpperCase());
          if (t.length > 0) {
            tagSet.add(t[0].toUpperCase() + t.substring(1).toLowerCase());
          }
        }
      }
    }
    
    addTags(profile['tags']);
    addTags(profile['specialization']);
    
    // Ensure 'General' is always an option if they have any tags
    if (tagSet.isNotEmpty && !tagSet.contains('General')) {
      tagSet.add('General');
    }
    
    return tagSet;
  }

  // --- Helper function to filter tickets where vendor hasn't bid yet ---
  Future<List<QueryDocumentSnapshot>> _filterTicketsWithoutVendorBids(
    List<QueryDocumentSnapshot> tickets,
    String vendorId,
  ) async {
    if (tickets.isEmpty) return [];
    
    final List<QueryDocumentSnapshot> filteredTickets = [];
    
    // FETCH ALL BIDS FOR THIS VENDOR ONCE TO OPTIMIZE
    final vendorBids = await FirebaseFirestore.instance
        .collectionGroup('bids')
        .where('vendorId', isEqualTo: vendorId)
        .get();
    
    final Set<String> alreadyBidTicketIds = vendorBids.docs
        .map((doc) => doc.reference.parent.parent?.id)
        .whereType<String>()
        .toSet();
    
    for (final ticket in tickets) {
      if (!alreadyBidTicketIds.contains(ticket.id)) {
        filteredTickets.add(ticket);
      }
    }
    
    return filteredTickets;
  }

  // --- Helper function to get an icon based on category ---
  IconData _getIconForCategory(String? category) {
    switch (category) {
      case 'Plumbing': return Icons.water_drop_outlined;
      case 'Electrical': return Icons.electrical_services_outlined;
      case 'AC': return Icons.ac_unit_outlined;
      case 'Painting': return Icons.format_paint_outlined;
      case 'Handyman': return Icons.handyman_outlined;
      default: return Icons.construction_outlined;
    }
  }

  // (The rest of the file, _buildStatCard and _buildJobTile, remains unchanged)
  Widget _buildStatCard({ required BuildContext context, required String label, required String value, required IconData icon,}) {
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
                    label.split(' ').first, // e.g., "New" or "In"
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
                        decoration: const BoxDecoration(
                          color: Color(0xFF006080), // Darker Blue for Icon Bg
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
                    label.split(' ').last, // e.g., "Jobs" or "Progress"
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
                  onPressed: () {},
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
                  onPressed: () {},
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
        return Flex(
          direction: Axis.horizontal,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            (constraints.constrainWidth() / 8).floor(),
            (index) => SizedBox(
              width: 4,
              height: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3)),
              ),
            ),
          ),
        );
      },
    );
  }
}