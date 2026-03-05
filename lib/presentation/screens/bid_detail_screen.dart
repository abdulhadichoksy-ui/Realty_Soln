import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:realty_soln/presentation/widgets/video_player_screen.dart';
import 'package:realty_soln/presentation/screens/update_bid_price_screen.dart';
import 'package:realty_soln/presentation/screens/full_screen_image_screen.dart';

class BidDetailScreen extends StatefulWidget {
  final Map<String, dynamic> bidData;
  final Map<String, dynamic> userData;

  const BidDetailScreen({
    super.key,
    required this.bidData,
    required this.userData,
  });

  @override
  State<BidDetailScreen> createState() => _BidDetailScreenState();
}

class _BidDetailScreenState extends State<BidDetailScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  Map<String, dynamic>? _ticketData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTicketData();
  }

  Future<void> _loadTicketData() async {
    try {
      final ticketId = widget.bidData['ticketId'];
      if (ticketId == null) {
        setState(() => _isLoading = false);
        return;
      }
      final doc = await FirebaseFirestore.instance
          .collection('maintenance_tickets')
          .doc(ticketId)
          .get();
      
      if (doc.exists) {
        setState(() {
          _ticketData = doc.data();
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading ticket data: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<Map<String, dynamic>?> _fetchPropertyDetails() async {
    if (_ticketData == null) return null;
    final propertyId = _ticketData!['propertyId'];
    if (propertyId == null) return null;
    
    try {
      print("DEBUG: Fetching property: $propertyId");
      final doc = await FirebaseFirestore.instance
          .collection('properties')
          .doc(propertyId)
          .get();
      
      if (!doc.exists) {
        print("DEBUG: Property doc does not exist: $propertyId");
      } else {
        print("DEBUG: Property found: ${doc.data()}");
      }
      return doc.data();
    } catch (e) {
      print("Error fetching property: $e");
      return null;
    }
  }

  void _navigateToUpdateBidPrice() {
    if (_ticketData == null) return;
    
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => UpdateBidPriceScreen(
          ticketData: {..._ticketData!, 'ticketId': widget.bidData['ticketId']},
          bidId: widget.bidData['bidId'],
          originalMinAmount: (widget.bidData['minAmount'] ?? widget.bidData['amount'] ?? 0).toDouble(),
          originalMaxAmount: (widget.bidData['maxAmount'] ?? widget.bidData['amount'] ?? 0).toDouble(),
        ),
      ),
    ).then((success) {
      if (success == true) {
        _loadTicketData();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Bid Details')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_ticketData == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Bid Details')),
        body: const Center(child: Text('Ticket not found')),
      );
    }

    final List<dynamic> mediaUrls = _ticketData!['mediaUrls'] ?? [];
    final String ticketId = _ticketData!['ticketId'] ?? 'UNKNOWN';
    final String shortId = ticketId.length > 8 
        ? ticketId.substring(0, 8).toUpperCase() 
        : ticketId.toUpperCase();

    // Determine amount to display (prefer 'amount', fallback to min/max if old data)
    final displayAmount = widget.bidData['amount'] ?? widget.bidData['maxAmount'] ?? 0;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("Bid Details"),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(
          color: Colors.black,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(10.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ticket Card
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      children: [
                        // Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "RealtySoln",
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            Text(
                              "ID $shortId",
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                        
                        // Category and Status
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _ticketData!['category'] ?? 'General',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1A1D1E),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Category",
                                  style: TextStyle(
                                    color: Colors.grey.shade500,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  widget.bidData['status'] ?? 'Pending',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1A1D1E),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Bid Status",
                                  style: TextStyle(
                                    color: Colors.grey.shade500,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        
                        const SizedBox(height: 32),
                        
                        // Description
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Description",
                                style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _ticketData!['description'] ?? 'No description provided.',
                                textAlign: TextAlign.left,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF1A1D1E),
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Footer (Blue) with Bid Info
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(32),
                        bottomRight: Radius.circular(32),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildFooterStat(
                          "Bid Amount",
                          "AED $displayAmount",
                          isWhite: true,
                        ),
                        Container(
                          width: 1,
                          height: 40,
                          color: Colors.white.withOpacity(0.2),
                        ),
                        _buildFooterStat(
                          "Photos",
                          "${mediaUrls.length}",
                          isWhite: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 32),
            
            // Location Card
            FutureBuilder<Map<String, dynamic>?>(
              future: _fetchPropertyDetails(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24.0),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                final prop = snapshot.data ?? {};
                
                // Parse Coordinates
                LatLng initialPosition = const LatLng(25.2048, 55.2708);
                if (prop['locationCoordinates'] != null && 
                    prop['locationCoordinates'].toString().contains(',')) {
                  try {
                    final parts = prop['locationCoordinates'].toString().split(',');
                    final lat = double.parse(parts[0].trim());
                    final lng = double.parse(parts[1].trim());
                    initialPosition = LatLng(lat, lng);
                  } catch (e) {
                    print("Error parsing coordinates: $e");
                  }
                }

                final String address = [
                  prop['name'],
                  prop['buildingName'],
                  prop['unitNumber'] != null ? 'Unit ${prop['unitNumber']}' : '',
                  prop['floorNumber'] != null ? 'Floor ${prop['floorNumber']}' : '',
                  prop['streetName'],
                  prop['addressLine1'],
                  prop['city']
                ].where((s) => s != null && s.toString().trim().isNotEmpty).join(', ');

                final displayAddress = address.isNotEmpty
                    ? address
                    : 'Property details unavailable';

                return Container(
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
                      GestureDetector(
                        onTap: () async {
                          final fullAddress = address.isEmpty
                              ? '${initialPosition.latitude},${initialPosition.longitude}'
                              : address;
                          final query = Uri.encodeComponent(fullAddress);
                          final googleUrl = Uri.parse(
                              "https://www.google.com/maps/search/?api=1&query=$query");
                          if (await canLaunchUrl(googleUrl)) {
                            await launchUrl(googleUrl,
                                mode: LaunchMode.externalApplication);
                          }
                        },
                        child: Container(
                          height: 150,
                          width: double.infinity,
                          decoration: const BoxDecoration(
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(24),
                              topRight: Radius.circular(24),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(24),
                              topRight: Radius.circular(24),
                            ),
                            child: Stack(
                              children: [
                                AbsorbPointer(
                                  child: GoogleMap(
                                    key: ValueKey(
                                        "map_${initialPosition.latitude}_${initialPosition.longitude}"),
                                    initialCameraPosition: CameraPosition(
                                      target: initialPosition,
                                      zoom: 14,
                                    ),
                                    zoomControlsEnabled: false,
                                    scrollGesturesEnabled: false,
                                    zoomGesturesEnabled: false,
                                    rotateGesturesEnabled: false,
                                    tiltGesturesEnabled: false,
                                    myLocationButtonEnabled: false,
                                    mapToolbarEnabled: false,
                                    markers: {
                                      Marker(
                                        markerId: const MarkerId('jobLocation'),
                                        position: initialPosition,
                                      ),
                                    },
                                  ),
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.1),
                                  ),
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.9),
                                        borderRadius: BorderRadius.circular(20),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.1),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.map_rounded,
                                              color: Colors.blue, size: 20),
                                          SizedBox(width: 8),
                                          Text("Tap to View Map",
                                              style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(24),
                            bottomRight: Radius.circular(24),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.location_on,
                                    color: Colors.white, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  "JOB LOCATION",
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.7),
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              displayAddress,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            
            const SizedBox(height: 32),
            
            // Media Section
            if (mediaUrls.isNotEmpty) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Attached Media",
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 120,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: mediaUrls.length,
                  itemBuilder: (context, index) {
                    final url = (mediaUrls[index] as String?) ?? '';
                    final isVideo = url.toLowerCase().contains('.mp4') ||
                        url.toLowerCase().contains('.mov') ||
                        url.toLowerCase().contains('.avi');

                    return Padding(
                      padding: const EdgeInsets.only(right: 12.0),
                      child: GestureDetector(
                        onTap: () {
                          if (isVideo) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    VideoPlayerScreen(videoUrl: url),
                              ),
                            );
                          } else {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => FullScreenImageScreen(imageUrl: url),
                              ),
                            );
                          }
                        },
                        child: Container(
                          width: 120,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: Colors.grey.shade200,
                          ),
                          child: isVideo
                              ? const Icon(Icons.play_circle_fill,
                                  size: 48, color: Colors.blue)
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(url, fit: BoxFit.cover),
                                ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 32),
            ],
            
            // Re-bid Note Section
            if (widget.bidData['status'] == 'rebidding') ...[
               _buildRebidSection(theme, widget.bidData),
               const SizedBox(height: 32),
            ],

            // Update Price Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
              onPressed: _navigateToUpdateBidPrice,
                icon: const Icon(Icons.edit),
                label: const Text('Update Bid Price'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRebidSection(ThemeData theme, Map<String, dynamic> data) {
    final proposedTime = data['proposedTime'] != null ? (data['proposedTime'] as Timestamp).toDate() : null;
    final description = data['priceUpdateReason'];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.orange.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline_rounded, color: Colors.orange, size: 20),
              const SizedBox(width: 8),
              Text(
                "VENDOR RE-BID INFO",
                style: TextStyle(
                  color: Colors.orange.shade800,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          if (proposedTime != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.access_time_rounded, color: Colors.orange, size: 18),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Proposed Returning Time",
                        style: TextStyle(
                          color: Colors.orange.shade700,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        DateFormat('MMM dd, yyyy - hh:mm a').format(proposedTime),
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          if (description != null && description.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              "Vendor's Reason",
              style: TextStyle(
                color: Colors.blueGrey.shade600,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              description,
              style: const TextStyle(
                color: Color(0xFF1A1D1E),
                fontSize: 14,
                fontStyle: FontStyle.italic,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFooterStat(String label, String value, {bool isWhite = false}) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: isWhite ? Colors.white.withOpacity(0.7) : Colors.grey.shade600,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: isWhite ? Colors.white : const Color(0xFF1A1D1E),
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
