import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

class BidService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Submit a bid for a maintenance ticket with a single price (AED)
  Future<String> submitBid({
    required String ticketId,
    required String vendorId,
    required String vendorName,
    required double amount,
    required int estimatedDurationDays,
    String? notes,
  }) async {
    try {
      final bidRef = _firestore
          .collection('maintenance_tickets')
          .doc(ticketId)
          .collection('bids')
          .doc(); // Let Firestore generate ID or use a UUID
      
      final String bidId = bidRef.id;

      await bidRef.set({
        'bidId': bidId,
        'ticketId': ticketId,
        'vendorId': vendorId,
        'vendorName': vendorName,
        'amount': amount,
        'minAmount': amount, // Backward compatibility
        'maxAmount': amount, // Backward compatibility
        'originalAmount': amount,
        'originalMinAmount': amount,
        'originalMaxAmount': amount,
        'estimatedDurationDays': estimatedDurationDays,
        'notes': notes ?? '',
        'status': 'pending', // pending, approved, rejected, rebidding
        'currency': 'AED',
        'priceUpdated': false,
        'priceUpdateReason': null,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return bidId;
    } catch (e) {
      print('Error submitting bid: $e');
      rethrow;
    }
  }

  /// Update bid price when vendor reaches location (triggers re-bidding)
  Future<void> updateBidPriceAtLocation({
    required String bidId,
    required String ticketId,
    required double newAmount,
    required String updateReason,
    String? aiDescription,
    DateTime? proposedTime,
    List<dynamic>? mediaFiles, // List<File> or similar
  }) async {
    try {
      final batch = _firestore.batch();
      final List<String> updatedMediaUrls = [];

      // 1. Upload media if provided
      if (mediaFiles != null && mediaFiles.isNotEmpty) {
        final storage = FirebaseStorage.instance;
        for (final file in mediaFiles) {
          if (file is! File) continue;
          final fileName = 'rebid_${DateTime.now().millisecondsSinceEpoch}_${file.path.split('/').last}';
          final ref = storage.ref('maintenance_tickets/$ticketId/rebids/$fileName');
          
          final fileExtension = file.path.split('.').last.toLowerCase();
          String contentType = 'application/octet-stream';
          if (fileExtension == 'mp4' || fileExtension == 'mov' || fileExtension == 'avi') {
            contentType = 'video/$fileExtension';
          } else if (fileExtension == 'jpg' || fileExtension == 'jpeg') {
            contentType = 'image/jpeg';
          } else if (fileExtension == 'png') {
            contentType = 'image/png';
          }

          await ref.putFile(file, SettableMetadata(contentType: contentType));
          final url = await ref.getDownloadURL();
          updatedMediaUrls.add(url);
        }
      }

      // Get the bid to check original amount
      final bidDoc = await _firestore.collection('maintenance_tickets').doc(ticketId).collection('bids').doc(bidId).get();
      if (!bidDoc.exists) {
        throw Exception('Bid not found');
      }

      final bidData = bidDoc.data()!;
      final originalAmount = bidData['amount'] ?? bidData['minAmount'] ?? 0.0;

      // Update bid with new price, reason, AI desc, and media
      final bidRef = _firestore.collection('maintenance_tickets').doc(ticketId).collection('bids').doc(bidId);
      batch.update(bidRef, {
        'amount': newAmount,
        'minAmount': newAmount, 
        'maxAmount': newAmount,
        'priceUpdated': true,
        'priceUpdateReason': updateReason,
        'aiDescription': aiDescription,
        'proposedTime': proposedTime != null ? Timestamp.fromDate(proposedTime!) : null,
        'updatedMediaUrls': updatedMediaUrls,
        'status': 'rebidding',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Update ticket status to reflect re-bidding
      final newStatus = newAmount < 500.0 ? 'Pending Tenant Approval' : 'Pending Landlord Approval';
      final requiresTenantApproval = newAmount < 500.0;

      final ticketRef = _firestore.collection('maintenance_tickets').doc(ticketId);
      batch.update(ticketRef, {
        'status': 'rebidding',
        'rebidStatus': newStatus,
        'requiresReApproval': true,
        'requiresTenantApproval': requiresTenantApproval,
        'hasActionableBid': true, // Fix for visibility
        'lowestBidAmount': newAmount, // Fix for visibility
        'lowestBidMaxAmount': newAmount, // Fix for visibility
        'priceUpdateReason': updateReason,
        'aiDescription': aiDescription,
        'proposedTime': proposedTime != null ? Timestamp.fromDate(proposedTime!) : null,
        'originalPrice': originalAmount,
        'newPrice': newAmount,
        'updatedMediaUrls': updatedMediaUrls,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();
      
    } catch (e) {
      print('Error updating bid price: $e');
      rethrow;
    }
  }

  /// Approve re-bid after price update
  Future<void> approveRebid({
    required String bidId,
    required String ticketId,
    required String vendorId,
    required String approvedBy, // 'tenant' or 'landlord'
  }) async {
    try {
      final batch = _firestore.batch();

      // Update bid status to approved
      final bidRef = _firestore
          .collection('maintenance_tickets')
          .doc(ticketId)
          .collection('bids')
          .doc(bidId);
      batch.update(bidRef, {
        'status': 'approved',
        'approvedAt': FieldValue.serverTimestamp(),
        'approvedBy': approvedBy,
      });

      // Update ticket status to In Progress
      final ticketRef = _firestore.collection('maintenance_tickets').doc(ticketId);
      batch.update(ticketRef, {
        'status': 'In Progress',
        'assignedVendorId': vendorId,
        'requiresReApproval': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();
    } catch (e) {
      print('Error approving re-bid: $e');
      rethrow;
    }
  }

  /// Reject re-bid after price update
  Future<void> rejectRebid({
    required String bidId,
    required String ticketId,
    required String rejectedBy, // 'tenant' or 'landlord'
  }) async {
    try {
      final batch = _firestore.batch();

      // Update bid status to rejected
      final bidRef = _firestore
          .collection('maintenance_tickets')
          .doc(ticketId)
          .collection('bids')
          .doc(bidId);
      batch.update(bidRef, {
        'status': 'rejected',
        'rejectedAt': FieldValue.serverTimestamp(),
        'rejectedBy': rejectedBy,
      });

      // Update ticket status back to New (open for new bids)
      final ticketRef = _firestore.collection('maintenance_tickets').doc(ticketId);
      batch.update(ticketRef, {
        'status': 'New',
        'assignedVendorId': null,
        'requiresReApproval': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();
    } catch (e) {
      print('Error rejecting re-bid: $e');
      rethrow;
    }
  }

  /// Get all bids for a specific ticket
  Stream<QuerySnapshot> getBidsForTicket(String ticketId) {
    return _firestore
        .collection('maintenance_tickets')
        .doc(ticketId)
        .collection('bids')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Get all bids submitted by a vendor
  Stream<QuerySnapshot> getBidsForVendor(String vendorId) {
    // This query is harder with subcollections without a collectionGroup query
    // If needed, we can use collectionGroup('bids').where('vendorId', == vendorId)
    return _firestore
        .collectionGroup('bids')
        .where('vendorId', isEqualTo: vendorId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Approve a bid and update ticket status
  Future<void> approveBid({
    required String bidId,
    required String ticketId,
    required String vendorId,
  }) async {
    try {
      final batch = _firestore.batch();

      // Update bid status to approved
      final bidRef = _firestore
          .collection('maintenance_tickets')
          .doc(ticketId)
          .collection('bids')
          .doc(bidId);
      
      batch.update(bidRef, {
        'status': 'approved',
        'approvedAt': FieldValue.serverTimestamp(),
      });

      // Reject all other bids for this ticket
      final otherBids = await _firestore
          .collection('maintenance_tickets')
          .doc(ticketId)
          .collection('bids')
          .where('status', isEqualTo: 'pending')
          .get();

      for (final bidDoc in otherBids.docs) {
        if (bidDoc.id != bidId) {
          batch.update(bidDoc.reference, {'status': 'rejected'});
        }
      }

      // Update ticket status and assign vendor
      final ticketRef = _firestore.collection('maintenance_tickets').doc(ticketId);
      batch.update(ticketRef, {
        'status': 'In Progress',
        'assignedVendorId': vendorId,
        'assignedBidId': bidId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();
    } catch (e) {
      print('Error approving bid: $e');
      rethrow;
    }
  }

  /// Get open tickets (available for bidding)
  Stream<QuerySnapshot> getOpenTickets() {
    return _firestore
        .collection('maintenance_tickets')
        .where('status', isEqualTo: 'New')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }
}
