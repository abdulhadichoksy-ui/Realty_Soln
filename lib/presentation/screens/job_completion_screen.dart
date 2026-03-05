import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/app/services/payment_service.dart';
import 'package:realty_soln/app/services/payment_transaction_service.dart';
import 'package:realty_soln/app/services/bid_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:realty_soln/presentation/widgets/video_player_screen.dart';
import 'package:realty_soln/presentation/screens/update_bid_price_screen.dart';
import 'package:realty_soln/presentation/screens/full_screen_image_screen.dart';

class JobCompletionScreen extends StatefulWidget {
  final Map<String, dynamic> ticketData;
  final Map<String, dynamic> userData;

  const JobCompletionScreen({
    super.key,
    required this.ticketData,
    required this.userData,
  });

  @override
  State<JobCompletionScreen> createState() => _JobCompletionScreenState();
}

class _JobCompletionScreenState extends State<JobCompletionScreen> {
  final PaymentTransactionService _transactionService = PaymentTransactionService();
  final PaymentService _paymentService = PaymentService();
  final BidService _bidService = BidService();
  final TextEditingController _notesController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final List<File> _completionImages = [];
  bool _isSubmitting = false;
  bool _priceUpdated = false;
  double _acceptedBidAmount = 0.0;

  @override
  void initState() {
    super.initState();
    _fetchAcceptedBidAmount();
  }

  Future<void> _fetchAcceptedBidAmount() async {
    // 1. Try taking from ticket data first (agreedPrice)
    if (widget.ticketData['agreedPrice'] != null) {
      if (mounted) {
        setState(() {
          _acceptedBidAmount = (widget.ticketData['agreedPrice'] as num).toDouble();
        });
      }
      return;
    }

    // 2. Fallback: Fetch from the "Accepted" bid document
    try {
      final bidSnapshot = await FirebaseFirestore.instance
          .collection('maintenance_tickets')
          .doc(widget.ticketData['ticketId'])
          .collection('bids')
          .where('vendorId', isEqualTo: widget.userData['uid'])
          .where('status', isEqualTo: 'Accepted')
          .limit(1)
          .get();

      if (bidSnapshot.docs.isNotEmpty) {
        final bidData = bidSnapshot.docs.first.data();
        final amount = (bidData['maxAmount'] ?? bidData['amount'] ?? 0.0).toDouble();
        if (mounted) {
          setState(() {
            _acceptedBidAmount = amount;
          });
        }
      }
    } catch (e) {
      print("Error fetching accepted bid amount: $e");
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>?> _fetchPropertyDetails() async {
    final propertyId = widget.ticketData['propertyId'];
    if (propertyId == null) return null;
    try {
      final doc = await FirebaseFirestore.instance.collection('properties').doc(propertyId).get();
      return doc.data();
    } catch (e) {
      print("Error fetching property: $e");
      return null;
    }
  }

  Future<void> _launchMaps(String coordinates) async {
    // coordinates string format "25.123, 55.456"
    final coords = coordinates.replaceAll(' ', '');
    final googleMapsUrl = Uri.parse("https://www.google.com/maps/search/?api=1&query=$coords");

    if (await canLaunchUrl(googleMapsUrl)) {
      await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not launch maps')),
        );
      }
    }
  }

  Future<void> _pickImages() async {
    final List<XFile> images = await _picker.pickMultiImage();
    if (images.isNotEmpty) {
      setState(() {
        _completionImages.addAll(images.map((xFile) => File(xFile.path)));
      });
    }
  }

  Future<void> _pickCamera() async {
    final XFile? photo = await _picker.pickImage(source: ImageSource.camera);
    if (photo != null) {
      setState(() {
        _completionImages.add(File(photo.path));
      });
   }
  }

  Future<List<String>> _uploadImages() async {
    final List<String> imageUrls = [];
    
    for (final image in _completionImages) {
      final fileName = 'completion_${DateTime.now().millisecondsSinceEpoch}_${imageUrls.length}.jpg';
      final ref = FirebaseStorage.instance
          .ref()
          .child('job_completions')
          .child(widget.ticketData['ticketId'])
          .child(fileName);
      
      await ref.putFile(image);
      final url = await ref.getDownloadURL();
      imageUrls.add(url);
    }
    
    return imageUrls;
  }

  Future<void> _showUpdatePriceDialog() async {
    try {
      // Get the current bid for this ticket
      final ticketId = widget.ticketData['ticketId'];
      if (ticketId == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid ticket data (missing ID)'), backgroundColor: Colors.red),
        );
        return;
      }
      
      final vendorId = widget.userData['uid'];

      // Query for the vendor's bid on this ticket
      final bidQuery = await FirebaseFirestore.instance
          .collection('maintenance_tickets')
          .doc(ticketId)
          .collection('bids')
          .where('vendorId', isEqualTo: vendorId)
          .where('status', whereIn: ['Accepted', 'Pending Approval', 'rebidding'])
          .limit(1)
          .get();

      if (bidQuery.docs.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No active bid found for this job'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final bidData = bidQuery.docs.first.data();
      final bidId = bidData['bidId'];
      final minAmount = (bidData['minAmount'] ?? bidData['amount'] ?? 0).toDouble();
      final maxAmount = (bidData['maxAmount'] ?? bidData['amount'] ?? minAmount).toDouble();

      if (!mounted) return;

      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) => UpdateBidPriceScreen(
            ticketData: widget.ticketData,
            bidId: bidId,
            originalMinAmount: minAmount,
            originalMaxAmount: maxAmount,
          ),
        ),
      );

      if (result == true) {
        setState(() {
          _priceUpdated = true;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _submitCompletion() async {
    if (_completionImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload at least one photo of your work'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_priceUpdated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please wait for price update approval before completing the job'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // 1. Upload images first
      final imageUrls = await _uploadImages();

      // 2. Use the fetched amount
      double paymentAmount = _acceptedBidAmount > 0 ? _acceptedBidAmount : 500.0;

      // 3. Initialize and show Stripe Payment Sheet
      await _paymentService.initPaymentSheet(
        amount: paymentAmount,
        currency: 'AED',
      );

      await _paymentService.presentPaymentSheet();

      // 4. If payment is successful, record transaction
      await _transactionService.createTransaction(
        ticketId: widget.ticketData['ticketId'],
        vendorId: widget.userData['uid'],
        landlordId: widget.ticketData['landlordId'] ?? '',
        amount: paymentAmount,
        description: 'Job completion payment for: ${widget.ticketData['title']}',
        status: 'completed',
      );

      // 5. Update ticket with completion details
      await FirebaseFirestore.instance
          .collection('maintenance_tickets')
          .doc(widget.ticketData['ticketId'])
          .update({
        'completionPhotos': imageUrls,
        'completionNotes': _notesController.text.trim(),
        'status': 'Closed',
        'completedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Job Completed & Payment Processed! AED ${paymentAmount.toStringAsFixed(2)}'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 5),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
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
finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ticketData = widget.ticketData;

    final String ticketId = ticketData['ticketId'] ?? 'UNKNOWN';
    final String shortId = ticketId.length > 8 ? ticketId.substring(0, 8).toUpperCase() : ticketId.toUpperCase();
    final createdAt = ticketData['createdAt'] != null ? (ticketData['createdAt'] as Timestamp).toDate() : DateTime.now();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Complete Job'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold),
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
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
                                  ticketData['category'] ?? 'General',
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
                                padding: const EdgeInsets.symmetric(horizontal: 16.0),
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
                                  "In Progress",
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
                            _buildInfoColumn("Priority", ticketData['priority'] ?? 'Medium', CrossAxisAlignment.end),
                          ],
                        ),
                        
                        const SizedBox(height: 32),

                        // Property Location Section
                        FutureBuilder<Map<String, dynamic>?>(
                          future: _fetchPropertyDetails(),
                          builder: (context, snapshot) {
                            if (!snapshot.hasData) return const SizedBox.shrink();
                            
                            final prop = snapshot.data!;
                            final address = [
                              prop['unitNumber'] != null ? 'Unit ${prop['unitNumber']}' : '',
                              prop['floorNumber'] != null ? 'Floor ${prop['floorNumber']}' : '',
                              prop['streetName'],
                              prop['city']
                            ].where((s) => s != null && s.isNotEmpty).join(', ');
                            
                            final coordinates = prop['locationCoordinates'] as String?;

                            return Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade50,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: Colors.blue.withOpacity(0.2)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(Icons.location_on, color: Colors.blue, size: 20),
                                          const SizedBox(width: 8),
                                          const Text(
                                            "Job Location",
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.blue,
                                            ),
                                          ),
                                          if (coordinates != null) ...[
                                            const Spacer(),
                                            GestureDetector(
                                              onTap: () => _launchMaps(coordinates),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                                decoration: BoxDecoration(
                                                  color: Colors.blue,
                                                  borderRadius: BorderRadius.circular(20),
                                                ),
                                                child: const Row(
                                                  children: [
                                                    Icon(Icons.directions, color: Colors.white, size: 16),
                                                    SizedBox(width: 4),
                                                    Text(
                                                      "Navigate",
                                                      style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        address.isEmpty ? 'Loading address...' : address,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1A1D1E),
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 32),
                              ],
                            );
                          },
                        ),
                        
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
                                ticketData['description'] ?? 'No description provided.',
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
                        _buildFooterStat("Pay", "AED ${_acceptedBidAmount > 0 ? _acceptedBidAmount.toStringAsFixed(0) : '...'}", isWhite: true),
                        Container(width: 1, height: 40, color: Colors.white.withOpacity(0.2)),
                        _buildFooterStat("Photos", "${(ticketData['mediaUrls'] as List?)?.length ?? 0}", isWhite: true),
                        Container(width: 1, height: 40, color: Colors.white.withOpacity(0.2)),
                        _buildFooterStat("Type", "Maint.", isWhite: true),
                      ],
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 300.ms),

            const SizedBox(height: 24),

            // Original Media Section
            if ((ticketData['mediaUrls'] as List?)?.isNotEmpty ?? false) ...[ Text(
                'Original Issue Media',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 120,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: (ticketData['mediaUrls'] as List).length,
                  itemBuilder: (context, index) {
                    final url = ((ticketData['mediaUrls'] as List)[index] as String?) ?? '';
                    final isVideo = url.toLowerCase().contains('.mp4') || 
                                    url.toLowerCase().contains('.mov') || 
                                    url.toLowerCase().contains('.avi');

                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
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
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              isVideo 
                                  ? Container(
                                      width: 120,
                                      height: 120,
                                      color: Colors.black87,
                                      child: const Center(
                                        child: Icon(Icons.videocam, color: Colors.white38, size: 30),
                                      ),
                                    )
                                  : Image.network(
                                      url,
                                      height: 120,
                                      width: 120,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => 
                                          Container(width: 120, height: 120, color: Colors.grey, child: const Icon(Icons.broken_image)),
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
              const SizedBox(height: 24),
            ],

            // Completion Photos Section
            Text(
              'Completion Photos *',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Upload photos showing your completed work',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodySmall?.color,
              ),
            ),
            const SizedBox(height: 16),

            // Photo Grid
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                ..._completionImages.map((file) {
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(
                          file,
                          width: 100,
                          height: 100,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        right: 4,
                        top: 4,
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _completionImages.remove(file);
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ).animate().fadeIn(duration: 200.ms);
                }),
                
                // Add from Gallery
                InkWell(
                  onTap: _pickImages,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceVariant,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.colorScheme.outline.withOpacity(0.5),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.photo_library_rounded,
                          size: 32,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Gallery',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),

                // Add from Camera
                InkWell(
                  onTap: _pickCamera,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceVariant,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.colorScheme.outline.withOpacity(0.5),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.camera_alt_rounded,
                          size: 32,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Camera',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 32),

            // Completion Notes
            Text(
              'Completion Notes',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'Describe the work you completed...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: theme.colorScheme.surfaceVariant,
              ),
            ),

            const SizedBox(height: 32),

            // Price Update Warning (if price was updated)
            if (_priceUpdated) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.shade300),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Price update pending approval. You cannot complete this job until the new price is approved.',
                        style: TextStyle(
                          color: Colors.orange.shade900,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Update Price Button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _showUpdatePriceDialog,
                icon: const Icon(Icons.price_change_rounded),
                label: const Text('Update Price at Location'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  foregroundColor: Colors.orange,
                  side: BorderSide(color: Colors.orange.shade300),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Submit Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: (_isSubmitting || _priceUpdated) ? null : _submitCompletion,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Icon(Icons.check_circle_rounded),
                label: Text(_isSubmitting ? 'Processing...' : 'Complete Job & Get Paid'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  backgroundColor: _priceUpdated ? Colors.grey : Colors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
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
}
