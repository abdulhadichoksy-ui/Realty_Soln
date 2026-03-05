import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:url_launcher/url_launcher.dart';
import 'package:realty_soln/presentation/widgets/video_player_screen.dart';

import 'package:intl/intl.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:realty_soln/presentation/screens/place_bid_screen.dart';
import 'package:realty_soln/presentation/screens/full_screen_image_screen.dart';

class JobDetailScreen extends StatefulWidget {
  final Map<String, dynamic> ticketData;
  final Map<String, dynamic>? userData; // <-- NEW

  const JobDetailScreen({super.key, required this.ticketData, this.userData});

  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  List<File> _completionImages = [];
  bool _isSubmitting = false;

  @override
  void dispose() {
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>?> _fetchPropertyDetails() async {
    final propertyId = widget.ticketData['propertyId'];
    if (propertyId == null) return null;
    
    try {
      if (propertyId == null) {
        print("DEBUG: _fetchPropertyDetails - propertyId is null for ticket ${widget.ticketData['ticketId']}");
        return null;
      }
      print("DEBUG: Fetching property: $propertyId");
      final doc = await FirebaseFirestore.instance.collection('properties').doc(propertyId).get();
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

  Future<void> _pickCompletionImages() async {
    final List<XFile> images = await _picker.pickMultiImage();
    if (images.isNotEmpty) {
      setState(() {
        _completionImages.addAll(images.map((xFile) => File(xFile.path)));
      });
    }
  }

  Future<void> _submitCompletionRequest() async {
    if (_completionImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please upload at least one photo of your work.'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      await _firestoreService.submitJobCompletionRequest(
        ticketId: widget.ticketData['ticketId'],
        workImages: _completionImages,
        notes: _notesController.text.trim(), // Reusing notes controller for completion notes
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Completion request sent successfully!'), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error submitting request: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _placeBid() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception("User not logged in");
      }

      final amount = double.parse(_amountController.text);

      await _firestoreService.placeBid(
        ticketId: widget.ticketData['ticketId'],
        vendorId: user.uid,
        amount: amount,
        notes: _notesController.text.trim(),
        ticketTitle: widget.ticketData['title'],
        ticketCategory: widget.ticketData['category'],
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bid placed successfully!'), backgroundColor: Colors.green),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error placing bid: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _navigateToPlaceBid() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PlaceBidScreen(ticketData: widget.ticketData),
      ),
    ).then((success) {
      if (success == true) {
        if (mounted) {
          Navigator.pop(context, true);
        }
      }
    });
  }

  Future<void> _rejectJob() async {
    final reasonController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reject & Escalate'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Are you sure you want to reject this job? it will be escalated to third-party vendors.'),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason for rejection',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reject & Escalate', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (result == true) {
      setState(() => _isSubmitting = true);
      try {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) throw Exception("User not logged in");

        await _firestoreService.rejectTicketByInhouse(
          ticketId: widget.ticketData['ticketId'],
          vendorId: user.uid,
          reason: reasonController.text.trim(),
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Job rejected and escalated.'), backgroundColor: Colors.orange),
          );
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = widget.ticketData;
    final List<dynamic> mediaUrls = data['mediaUrls'] ?? [];
    final bool isAssignedToMe = data['status'] == 'In Progress'; 
    final String ticketId = data['ticketId'] ?? 'UNKNOWN';
    final String shortId = ticketId.length > 8 ? ticketId.substring(0, 8).toUpperCase() : ticketId.toUpperCase();
    
    // Parse dates
    final createdAt = data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now();
    final availabilityTimestamp = data['availabilityTime'] as Timestamp?;
    final availabilityDate = availabilityTimestamp?.toDate();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("Job Details"),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold),
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(10.0),
        child: Column(
          children: [
            // Boarding Pass Card
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6), // Grey Card Background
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
                  // Top Section
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      children: [
                        // Header: Brand & ID
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "RealtySoln", 
                              style: TextStyle(
                                color: theme.colorScheme.primary, // Blue
                                fontSize: 20, 
                                fontWeight: FontWeight.bold,
                                fontStyle: FontStyle.italic,
                              )
                            ),
                            Text(
                              "ID $shortId", 
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontWeight: FontWeight.w500,
                              )
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                        
                        // Route / Status Section
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Left: Category
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  data['category'] ?? 'General',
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
                            
                            // Center: Icon with Dashed Lines
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 10.0),
                                child: Row(
                                  children: [
                                    Expanded(child: _buildDashedLine()),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary, // Blue
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: theme.colorScheme.primary.withOpacity(0.3),
                                            blurRadius: 8,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(Icons.construction, color: Colors.white, size: 20),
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
                                  data['status'] ?? 'Open',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1A1D1E),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Status",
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
                        
                        // Info Row
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildInfoColumn("Created", "${createdAt.day}/${createdAt.month}", CrossAxisAlignment.start),
                            _buildInfoColumn("Time", "${createdAt.hour}:${createdAt.minute.toString().padLeft(2, '0')}", CrossAxisAlignment.center),
                            _buildInfoColumn("Priority", data['priority'] ?? 'Medium', CrossAxisAlignment.end),
                          ],
                        ),
                        
                        if (_hasAvailability(data)) ...[
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.blue.withOpacity(0.3)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.calendar_today_rounded, size: 18, color: Colors.blue),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        "Tenant Availability",
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.blue,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        _getAvailabilityDisplay(data),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        
                        const SizedBox(height: 32),


                        
                        // Description Section (Plain text, left aligned)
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
                                data['description'] ?? 'No description provided.',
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

                        if (data['status'] == 'rebidding') ...[
                          const SizedBox(height: 32),
                          _buildRebidSection(theme, data),
                        ],
                      ],
                    ),
                  ),
                  
                  // Footer Section (Blue)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary, // Blue Footer
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(32),
                        bottomRight: Radius.circular(32),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildFooterStat("Bids", "N/A", isWhite: true), // Vendors don't see bid count usually
                        Container(width: 1, height: 40, color: Colors.white.withOpacity(0.2)),
                        _buildFooterStat("Photos", "${mediaUrls.length}", isWhite: true),
                        Container(width: 1, height: 40, color: Colors.white.withOpacity(0.2)),
                        _buildFooterStat("Type", "Maint.", isWhite: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 32),
            
                        // Location Boarding Pass Card (Seperate)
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
                            LatLng initialPosition = const LatLng(25.2048, 55.2708); // Default Dubai
                            if (prop['locationCoordinates'] != null && prop['locationCoordinates'].toString().contains(',')) {
                              try {
                                final parts = prop['locationCoordinates'].toString().split(',');
                                final lat = double.parse(parts[0].trim());
                                final lng = double.parse(parts[1].trim());
                                initialPosition = LatLng(lat, lng);
                              } catch (e) {
                                print("Error parsing coordinates: $e");
                              }
                            }

                            // Construct address with more fields
                            // 'name' is used in AddPropertyScreen, 'buildingName' might be legacy.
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
                                    // Map Preview Section (Clickable)
                                    GestureDetector(
                                      onTap: () async {
                                        final fullAddress = address.isEmpty ? '${initialPosition.latitude},${initialPosition.longitude}' : address;
                                        final query = Uri.encodeComponent(fullAddress);
                                        final googleUrl = Uri.parse("https://www.google.com/maps/search/?api=1&query=$query");
                                        if (await canLaunchUrl(googleUrl)) {
                                          await launchUrl(googleUrl, mode: LaunchMode.externalApplication);
                                        } else {
                                           if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open maps.')));
                                           }
                                        }
                                      },
                                      child: Container(
                                        height: 150,
                                        width: double.infinity,
                                        decoration: const BoxDecoration(
                                          // color: Color(0xFFE0E0E0), 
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
                                              // Actual Google Map (Static Mode)
                                              AbsorbPointer(
                                                child: GoogleMap(
                                                  key: ValueKey("map_${initialPosition.latitude}_${initialPosition.longitude}"), // Force rebuild if coords change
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
                                              // Overlay
                                              Container(
                                                decoration: BoxDecoration(
                                                  color: Colors.black.withOpacity(0.1),
                                                ),
                                                child: Center(
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                                                        Icon(Icons.map_rounded, color: Colors.blue, size: 20),
                                                        SizedBox(width: 8),
                                                        Text("Tap to View Map", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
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
                                    
                                    // Footer with Address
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
                                              const Icon(Icons.location_on, color: Colors.white, size: 18),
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
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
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
                                 builder: (context) => VideoPlayerScreen(videoUrl: url),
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
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              isVideo 
                                  ? Container(
                                      width: 120,
                                      height: 120,
                                      color: Colors.black87,
                                      child: const Center(
                                        child: Icon(Icons.videocam, color: Colors.white38, size: 40),
                                      ),
                                    )
                                  : Image.network(
                                      url,
                                      height: 120,
                                      width: 120,
                                      fit: BoxFit.cover,
                                    ),
                              if (isVideo)
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.5),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 32),
            ],
            
            // Action Section
            if (isAssignedToMe) ...[
              const Divider(),
              const SizedBox(height: 16),
              Text("Complete Job", style: theme.textTheme.headlineSmall),
              const SizedBox(height: 16),
              Text("Upload photos of your completed work:", style: theme.textTheme.bodyMedium),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ..._completionImages.map((file) => Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(file, width: 100, height: 100, fit: BoxFit.cover),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _completionImages.remove(file);
                            });
                          },
                          child: Container(
                            color: Colors.black54,
                            child: const Icon(Icons.close, color: Colors.white, size: 20),
                          ),
                        ),
                      ),
                    ],
                  )),
                  InkWell(
                    onTap: _pickCompletionImages,
                    child: Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade400),
                      ),
                      child: const Icon(Icons.add_a_photo, size: 32, color: Colors.grey),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: "Completion Notes",
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isSubmitting ? null : _submitCompletionRequest,
                  icon: _isSubmitting 
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check_circle),
                  label: Text(_isSubmitting ? "Submitting..." : "Request to Complete"),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: Colors.green,
                  ),
                ),
              ),
            ] else ...[
              // Action Buttons for Vendors
              if (widget.userData?['role'] == 'Vendor') ...[
                Row(
                  children: [
                    if (widget.userData?['vendorType'] == 'In-house' && widget.ticketData['targetVendorType'] == 'In-house')
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isSubmitting ? null : _rejectJob,
                          icon: const Icon(Icons.close, color: Colors.red),
                          label: const Text("Reject", style: TextStyle(color: Colors.red)),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            side: const BorderSide(color: Colors.red),
                          ),
                        ),
                      ),
                    if (widget.userData?['vendorType'] == 'In-house' && widget.ticketData['targetVendorType'] == 'In-house')
                      const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: _navigateToPlaceBid,
                        icon: const Icon(Icons.gavel),
                        label: const Text("Place Bid"),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                // Fallback or non-vendor view
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _navigateToPlaceBid,
                    icon: const Icon(Icons.gavel),
                    label: const Text("Place Bid"),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoColumn(String label, String value, CrossAxisAlignment alignment) {
    return Column(
      crossAxisAlignment: alignment,
      children: [
        Text(
          label,
          style: TextStyle(color: Colors.grey.shade500, fontSize: 12, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E), fontSize: 16),
        ),
      ],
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
            color: isWhite ? Colors.white.withOpacity(0.8) : Colors.black.withOpacity(0.5),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: isWhite ? Colors.white : Colors.black,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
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
                decoration: BoxDecoration(color: Colors.grey.shade300),
              ),
            );
          }),
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
        );
      },
    );
  }

  bool _hasAvailability(Map<String, dynamic> data) {
    return data['availabilityStart'] != null || data['availabilityTime'] != null;
  }

  String _getAvailabilityDisplay(Map<String, dynamic> data) {
    if (data['availabilityStart'] != null && data['availabilityEnd'] != null) {
       final start = (data['availabilityStart'] as Timestamp).toDate();
       final end = (data['availabilityEnd'] as Timestamp).toDate();
       
       if (start.year == end.year && start.month == end.month && start.day == end.day) {
          return "${DateFormat('MMM d').format(start)}: ${DateFormat('h:mm a').format(start)} - ${DateFormat('h:mm a').format(end)}";
       } else {
          return "${DateFormat('MMM d, h:mm a').format(start)} - ${DateFormat('MMM d, h:mm a').format(end)}";
       }
    }

    if (data['availabilityTime'] != null) {
        return DateFormat('MMM d, h:mm a').format((data['availabilityTime'] as Timestamp).toDate());
    }

    return "Unknown";
  }
}
