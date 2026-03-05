import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:realty_soln/app/services/bid_service.dart';
import 'package:realty_soln/app/services/payment_service.dart';
import 'package:realty_soln/app/services/payment_transaction_service.dart';
import 'package:realty_soln/presentation/widgets/video_player_screen.dart';

import 'package:intl/intl.dart';
import 'package:realty_soln/presentation/widgets/concern_dialog.dart';
import 'package:realty_soln/presentation/screens/raise_concern_screen.dart';

class LandlordTicketDetailScreen extends StatefulWidget {
  final Map<String, dynamic> ticketData;

  const LandlordTicketDetailScreen({super.key, required this.ticketData});

  @override
  State<LandlordTicketDetailScreen> createState() => _LandlordTicketDetailScreenState();
}

class _LandlordTicketDetailScreenState extends State<LandlordTicketDetailScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final BidService _bidService = BidService();
  final PaymentService _paymentService = PaymentService();
  final PaymentTransactionService _transactionService = PaymentTransactionService();

  Future<void> _acceptBid(Map<String, dynamic> bidData) async {
    // Handle price ranges
    final double minAmount = (bidData['minAmount'] ?? bidData['amount'] ?? 0).toDouble();
    final double maxAmount = (bidData['maxAmount'] ?? bidData['amount'] ?? minAmount).toDouble();
    final bool requiresTenantApproval = maxAmount < 500.0;
    
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Accept Bid"),
        content: Text(
          requiresTenantApproval 
            ? "This bid (AED $minAmount - $maxAmount) is under 500 AED. Approving it will send it to the tenant for final confirmation. Proceed?"
            : "Accept bid of AED $minAmount - $maxAmount from this vendor?"
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Accept"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        // If it's a direct landlord payment (>= 500 AED)
        if (!requiresTenantApproval) {
          // 1. Initialize and Present Stripe Payment Sheet
          await _paymentService.initPaymentSheet(
            amount: maxAmount,
            currency: 'AED',
          );

          await _paymentService.presentPaymentSheet();

          // 2. If payment successful, record transaction
          await _transactionService.createTransaction(
            ticketId: widget.ticketData['ticketId'],
            vendorId: bidData['vendorId'],
            landlordId: widget.ticketData['landlordId'] ?? '',
            amount: maxAmount,
            description: 'Major repair bid payment for: ${widget.ticketData['title']}',
            status: 'completed',
          );
        }

        // 3. Update Firestore (Send to tenant or Accept)
        await _firestoreService.acceptBid(
          ticketId: widget.ticketData['ticketId'],
          bidId: bidData['bidId'],
          vendorId: bidData['vendorId'],
          amount: maxAmount,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(requiresTenantApproval 
                  ? 'Bid sent to tenant for approval.' 
                  : 'Payment Successful! Bid accepted & job started.'), 
              backgroundColor: Colors.green
            ),
          );
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          String errorMessage = e.toString();
          if (e.toString().contains('canceled')) {
            errorMessage = 'Payment was canceled.';
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $errorMessage'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Future<void> _approveRebid(Map<String, dynamic> bidData) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Approve Updated Price"),
        content: const Text("Do you want to approve the vendor's updated price and continue with the job?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text("Approve"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _bidService.approveRebid(
          bidId: bidData['bidId'],
          ticketId: widget.ticketData['ticketId'],
          vendorId: bidData['vendorId'],
          approvedBy: 'landlord',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Updated price approved!'), backgroundColor: Colors.green),
          );
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Future<void> _rejectRebid(Map<String, dynamic> bidData) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Reject Updated Price"),
        content: const Text("Reject the updated price? The ticket will be reopened for new bids."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text("Reject"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _bidService.rejectRebid(
          bidId: bidData['bidId'],
          ticketId: widget.ticketData['ticketId'],
          rejectedBy: 'landlord',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Price update rejected. Ticket reopened.'), backgroundColor: Colors.orange),
          );
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = widget.ticketData;
    final List<dynamic> mediaUrls = data['mediaUrls'] ?? [];
    final String ticketId = data['ticketId'] ?? 'UNKNOWN';
    final String shortId = ticketId.length > 8 ? ticketId.substring(0, 8).toUpperCase() : ticketId.toUpperCase();
    
    // Parse dates
    final createdAt = data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now();
    final updatedAt = data['updatedAt'] != null ? (data['updatedAt'] as Timestamp).toDate() : DateTime.now();
    final availabilityTimestamp = data['availabilityTime'] as Timestamp?;
    final availabilityDate = availabilityTimestamp?.toDate();

    return Scaffold(
      backgroundColor: Colors.white, // White background to contrast with Grey Card
      appBar: AppBar(
        title: const Text("Ticket Details"),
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
                    child: StreamBuilder<QuerySnapshot>(
                      stream: _firestoreService.getBidsForTicket(data['ticketId']),
                      builder: (context, snapshot) {
                        final bidsCount = snapshot.hasData ? snapshot.data!.docs.length : 0;
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _buildFooterStat("Bids", "$bidsCount", isWhite: true),
                            Container(width: 1, height: 40, color: Colors.white.withOpacity(0.2)),
                            _buildFooterStat("Photos", "${mediaUrls.length}", isWhite: true),
                            Container(width: 1, height: 40, color: Colors.white.withOpacity(0.2)),
                            _buildFooterStat("Type", "Maint.", isWhite: true),
                          ],
                        );
                      }
                    ),
                  ),
                ],
              ),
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
                             showDialog(
                               context: context,
                               builder: (context) => Dialog(
                                 child: Image.network(url),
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

            // Bids Section
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Received Bids",
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 16),
            StreamBuilder<QuerySnapshot>(
              stream: _firestoreService.getBidsForTicket(data['ticketId']),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Center(child: Text("No bids received yet.")),
                  );
                }

                final bids = snapshot.data!.docs;
                return Column(
                  children: bids.map((bid) {
                    final bidData = bid.data() as Map<String, dynamic>;
                    
                    // Handle both old (amount) and new (minAmount/maxAmount) bid formats
                    final double minAmount = (bidData['minAmount'] ?? bidData['amount'] ?? 0).toDouble();
                    final double maxAmount = (bidData['maxAmount'] ?? bidData['amount'] ?? minAmount).toDouble();
                    
                    final isAccepted = bidData['status'] == 'Accepted';
                    final isRebidding = bidData['status'] == 'rebidding';
                    final bool priceUpdated = bidData['priceUpdated'] == true;
                    
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: isRebidding ? Border.all(color: Colors.orange, width: 2) : null,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            ListTile(
                              contentPadding: const EdgeInsets.all(16),
                              leading: CircleAvatar(
                                backgroundColor: isRebidding 
                                    ? Colors.orange.shade100 
                                    : Colors.grey.shade100,
                                child: Icon(
                                  isRebidding ? Icons.price_change : Icons.person,
                                  color: isRebidding ? Colors.orange : Colors.black87,
                                ),
                              ),
                              title: Row(
                                children: [
                                  Text(
                                    minAmount == maxAmount
                                        ? "AED ${minAmount.toStringAsFixed(0)}"
                                        : "AED ${minAmount.toStringAsFixed(0)} - ${maxAmount.toStringAsFixed(0)}",
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                                  ),
                                  if (priceUpdated) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.shade100,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        "UPDATED",
                                        style: TextStyle(
                                          color: Colors.orange.shade900,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Text(bidData['notes'] ?? 'No notes'),
                              ),
                              trailing: isAccepted
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: Colors.green.shade100,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        "Accepted",
                                        style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.bold, fontSize: 12),
                                      ),
                                    )
                                  : null,
                            ),
                            
                            // Show price update details if rebidding
                            if (isRebidding && priceUpdated) ...[
                              const Divider(height: 1),
                              Container(
                                padding: const EdgeInsets.all(16),
                                color: Colors.orange.shade50,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.info_outline, size: 16, color: Colors.orange.shade700),
                                        const SizedBox(width: 8),
                                        Text(
                                          "Price Updated at Location",
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.orange.shade900,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                "Original Price",
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.grey.shade600,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                "AED ${(bidData['originalMinAmount'] ?? 0).toStringAsFixed(0)} - ${(bidData['originalMaxAmount'] ?? 0).toStringAsFixed(0)}",
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.grey.shade700,
                                                  decoration: TextDecoration.lineThrough,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(Icons.arrow_forward, color: Colors.grey.shade400, size: 20),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                "New Price",
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.orange.shade700,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                "AED ${minAmount.toStringAsFixed(0)} - ${maxAmount.toStringAsFixed(0)}",
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.orange.shade900,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    
                                    if (bidData['aiDescription'] != null && ((bidData['aiDescription'] as String?) ?? '').isNotEmpty) ...[

                                      const SizedBox(height: 16),
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Colors.blue.shade50,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: Colors.blue.shade100),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Icon(Icons.auto_awesome, size: 14, color: Colors.blue.shade700),
                                                const SizedBox(width: 6),
                                                Text(
                                                  "AI Assessment of Change:",
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.blue.shade900,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              bidData['aiDescription'],
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: Colors.blue.shade800,
                                                height: 1.4,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],

                                    if (bidData['proposedTime'] != null) ...[
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          const Icon(Icons.access_time_rounded, color: Colors.orange, size: 16),
                                          const SizedBox(width: 8),
                                          Text(
                                            "Proposed Return: ${DateFormat('MMM dd, hh:mm a').format((bidData['proposedTime'] as Timestamp).toDate())}",
                                            style: TextStyle(
                                              color: Colors.orange.shade900,
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],

                                    if (bidData['priceUpdateReason'] != null) ...[
                                      const SizedBox(height: 12),
                                      Text(
                                        "Vendor's Updated Notes:",
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.orange.shade900,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        bidData['priceUpdateReason'],
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: Colors.grey.shade800,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],

                                   // New Media Section (Updated Video/Photos from Vendor)
                                   if (bidData['updatedMediaUrls'] != null && (bidData['updatedMediaUrls'] as List).isNotEmpty) ...[
                                     const SizedBox(height: 16),
                                     Text(
                                       "Evidence from Location:",
                                       style: TextStyle(
                                         fontSize: 12,
                                         color: Colors.orange.shade900,
                                         fontWeight: FontWeight.bold,
                                       ),
                                     ),
                                     const SizedBox(height: 8),
                                     SizedBox(
                                       height: 100,
                                       child: ListView.builder(
                                         scrollDirection: Axis.horizontal,
                                         itemCount: (bidData['updatedMediaUrls'] as List).length,
                                         itemBuilder: (ctx, i) {
                                           final url = (bidData['updatedMediaUrls'][i] as String?) ?? '';
                                           final isVideo = url.toLowerCase().contains('.mp4') || url.toLowerCase().contains('.mov');
                                           return GestureDetector(
                                             onTap: () {
                                               if (isVideo) {
                                                 Navigator.push(context, MaterialPageRoute(builder: (_) => VideoPlayerScreen(videoUrl: url)));
                                               } else {
                                                 showDialog(context: context, builder: (_) => Dialog(child: Image.network(url)));
                                               }
                                             },
                                             child: Container(
                                               margin: const EdgeInsets.only(right: 8),
                                               width: 100,
                                               decoration: BoxDecoration(
                                                 borderRadius: BorderRadius.circular(12),
                                                 color: Colors.black12,
                                               ),
                                               child: ClipRRect(
                                                 borderRadius: BorderRadius.circular(12),
                                                 child: isVideo 
                                                     ? const Icon(Icons.play_circle_fill, color: Colors.orange)
                                                     : Image.network(url, fit: BoxFit.cover),
                                               ),
                                             ),
                                           );
                                         },
                                       ),
                                     ),
                                   ],
                                 ],
                               ),
                             ),
                              // Approve/Reject buttons for rebidding
                              Container(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => RaiseConcernScreen(
                                              title: "Raise Concern on Bid",
                                              entityId: bidData['bidId'],
                                              entityType: "Maintenance Bid",
                                              defaultDescription: "",
                                            ),
                                          ),
                                        );
                                      },
                                      style: TextButton.styleFrom(foregroundColor: Colors.orange),
                                      child: const Text("Concern"),
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton.icon(
                                      onPressed: () => _rejectRebid(bidData),
                                      icon: const Icon(Icons.close, size: 18),
                                      label: const Text("Reject"),
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.red,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      onPressed: () => _approveRebid(bidData),
                                      icon: const Icon(Icons.check, size: 18),
                                      label: const Text("Approve"),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.green,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ] else if (!isAccepted) ...[
                              // Regular actions for non-rebidding bids
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => RaiseConcernScreen(
                                              title: "Raise Concern on Bid",
                                              entityId: bidData['bidId'],
                                              entityType: "Maintenance Bid",
                                              defaultDescription: "", // Empty by default
                                            ),
                                          ),
                                        );
                                      },
                                      style: TextButton.styleFrom(foregroundColor: Colors.orange),
                                      child: const Text("Concern"),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton(
                                      onPressed: () => _acceptBid(bidData),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.black,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                      ),
                                      child: const Text("Accept"),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            
            const SizedBox(height: 40),
            
            // Close Button
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                elevation: 0,
              ),
              child: const Text("Close Details", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 20),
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
          style: TextStyle(color: Colors.grey.shade400, fontSize: 12, fontWeight: FontWeight.w500),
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
