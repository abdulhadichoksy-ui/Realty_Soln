import 'package:cloud_firestore/cloud_firestore.dart';
import 'logging_service.dart';

class RentRenewalService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LoggingService _loggingService = LoggingService();

  /// DEPRECATED: Removed automated RERA calculation.
  /// Admins now manually calculate rent increases using government resources.

  /// Get the current renewal fee settings from Firestore
  Future<Map<String, dynamic>> getRenewalSettings() async {
    try {
      final doc = await _firestore.collection('settings').doc('renewal').get();
      if (doc.exists) {
        return doc.data()!;
      }
    } catch (e) {
      print('Error fetching renewal settings: $e');
    }
    // Fallback defaults
    return {'defaultFee': 1000.0, 'vatRate': 0.05};
  }

  /// Update the global renewal settings
  Future<void> updateRenewalSettings({
    required double defaultFee,
    required double vatRate,
  }) async {
    try {
      await _firestore.collection('settings').doc('renewal').set({
        'defaultFee': defaultFee,
        'vatRate': vatRate,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error updating renewal settings: $e');
      rethrow;
    }
  }

  /// Request a rent increase review (Landlord side)
  Future<String> requestRenewal({
    required String propertyId,
    required String tenantId,
    required String landlordId,
    required double currentRent,
    String? propertyName,
    String? landlordName,
    String? landlordEmail,
  }) async {
    try {
      final requestRef = await _firestore.collection('renewalNotices').add({
        'propertyId': propertyId,
        'tenantId': tenantId,
        'landlordId': landlordId,
        'currentRent': currentRent,
        'propertyName': propertyName,
        'landlordName': landlordName,
        'landlordEmail': landlordEmail,
        'status': 'landlord_requested', 
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Notify Admin
      await _firestore.collection('notifications').add({
        'role': 'admin',
        'title': 'New Rent Increase Request',
        'message': 'Landlord ${landlordName ?? landlordId} has requested a rent increase review for $propertyName (Current: AED $currentRent)',
        'type': 'rent_increase_request',
        'relatedId': requestRef.id,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await _loggingService.logActivity(
        action: 'Rent Increase Review Requested',
        details: 'Landlord $landlordId requested rent increase review for property $propertyId (Current: AED $currentRent). Awaiting admin calculation.',
        category: 'Rent',
        performedBy: landlordId,
        relatedEntityId: propertyId,
      );

      return requestRef.id;
    } catch (e) {
      print("Error requesting renewal: $e");
      rethrow;
    }
  }

  /// Admin reviews landlord request and sets new rent amount
  Future<void> adminApproveRentIncrease({
    required String noticeId,
    required double adminCalculatedRent,
    required String adminId,
    String? adminNotes,
  }) async {
    try {
      final noticeDoc = await _firestore.collection('renewalNotices').doc(noticeId).get();
      final noticeData = noticeDoc.data()!;
      final landlordId = noticeData['landlordId'];
      final currentRent = noticeData['currentRent'];

      await _firestore.collection('renewalNotices').doc(noticeId).update({
        'adminCalculatedRent': adminCalculatedRent,
        'adminNotes': adminNotes,
        'adminApprovedBy': adminId,
        'adminApprovedAt': FieldValue.serverTimestamp(),
        'status': 'admin_approved',
      });

      // Notify Landlord
      await _firestore.collection('notifications').add({
        'userId': landlordId,
        'title': 'Rent Increase Reviewed',
        'message': 'Admin has reviewed your rent increase request for ${noticeData['propertyName'] ?? "your property"}. New rent: AED $adminCalculatedRent (Current: AED $currentRent)',
        'type': 'rent_increase_admin_response',
        'relatedId': noticeId,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await _loggingService.logActivity(
        action: 'Rent Increase Calculated by Admin',
        details: 'Admin $adminId set new rent to AED $adminCalculatedRent for property ${noticeData['propertyId']} (Current: AED $currentRent). Awaiting landlord approval.',
        category: 'Rent',
        performedBy: adminId,
        relatedEntityId: noticeData['propertyId'],
      );
    } catch (e) {
      print("Error in admin rent approval: $e");
      rethrow;
    }
  }

  /// Landlord finalizes decision on admin-approved rent amount
  Future<void> landlordFinalizeRentIncrease({
    required String noticeId,
    required String landlordId,
    required bool approve,
  }) async {
    try {
      final noticeDoc = await _firestore.collection('renewalNotices').doc(noticeId).get();
      final noticeData = noticeDoc.data()!;
      final adminCalculatedRent = noticeData['adminCalculatedRent'];

      if (approve) {
        await _firestore.collection('renewalNotices').doc(noticeId).update({
          'status': 'landlord_approved',
          'landlordFinalizedAt': FieldValue.serverTimestamp(),
        });

        await _firestore.collection('notifications').add({
          'role': 'admin',
          'title': 'Landlord Approved Rent Increase',
          'message': 'Landlord approved new rent of AED $adminCalculatedRent for ${noticeData['propertyName']}. Please set renewal fee.',
          'type': 'rent_increase_landlord_approved',
          'relatedId': noticeId,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });

        await _loggingService.logActivity(
          action: 'Landlord Approved Rent Increase',
          details: 'Landlord $landlordId approved admin-calculated rent of AED $adminCalculatedRent for property ${noticeData['propertyId']}.',
          category: 'Rent',
          performedBy: landlordId,
          relatedEntityId: noticeData['propertyId'],
        );
      } else {
        await _firestore.collection('renewalNotices').doc(noticeId).update({
          'status': 'landlord_cancelled',
          'landlordFinalizedAt': FieldValue.serverTimestamp(),
        });

        await _firestore.collection('notifications').add({
          'role': 'admin',
          'title': 'Rent Increase Cancelled',
          'message': 'Landlord cancelled the rent increase for ${noticeData['propertyName']}.',
          'type': 'rent_increase_cancelled',
          'relatedId': noticeId,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });

        await _loggingService.logActivity(
          action: 'Landlord Cancelled Rent Increase',
          details: 'Landlord $landlordId cancelled the rent increase for property ${noticeData['propertyId']}.',
          category: 'Rent',
          performedBy: landlordId,
          relatedEntityId: noticeData['propertyId'],
        );
      }
    } catch (e) {
      print("Error in landlord finalization: $e");
      rethrow;
    }
  }

  Future<void> setFeeAndSendToTenant({
    required String noticeId,
    required double renewalFee,
    required double vatAmount,
    required String adminId,
  }) async {
    try {
      final totalFee = renewalFee + vatAmount;
      final noticeDoc = await _firestore.collection('renewalNotices').doc(noticeId).get();
      final noticeData = noticeDoc.data()!;
      final newRent = noticeData['adminCalculatedRent'];

      await _firestore.collection('renewalNotices').doc(noticeId).update({
        'renewalFee': renewalFee,
        'vatAmount': vatAmount,
        'totalFee': totalFee,
        'status': 'pending',
        'feeSetBy': adminId,
        'feeSetAt': FieldValue.serverTimestamp(),
        'expiresAt': Timestamp.fromDate(
          DateTime.now().add(const Duration(days: 30)),
        ),
      });

      final tenantId = noticeData['tenantId'];
      if (tenantId != null && tenantId.isNotEmpty) {
        await _firestore.collection('notifications').add({
          'userId': tenantId,
          'title': 'Rent Renewal Notice',
          'message': 'A renewal notice has been issued for your property. New rent: AED $newRent. Renewal fee: AED ${totalFee.toStringAsFixed(0)} (including VAT).',
          'type': 'renewal_notice',
          'relatedId': noticeId,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      await _loggingService.logActivity(
        action: 'Renewal Notice Sent to Tenant',
        details: 'Admin sent renewal notice for property ${noticeData['propertyId']}. New rent: AED $newRent, Fee: AED $totalFee.',
        category: 'Rent',
        performedBy: adminId,
        relatedEntityId: noticeData['propertyId'],
      );
    } catch (e) {
      print("Error sending to tenant: $e");
      rethrow;
    }
  }

  Stream<QuerySnapshot> getPendingRenewalRequests() {
    return _firestore
        .collection('renewalNotices')
        .where('status', isEqualTo: 'landlord_requested')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Stream<QuerySnapshot> getLandlordApprovedRequests() {
    return _firestore
        .collection('renewalNotices')
        .where('status', isEqualTo: 'landlord_approved')
        .orderBy('landlordFinalizedAt', descending: true)
        .snapshots();
  }

  Stream<QuerySnapshot> getAdminApprovedRequestsForLandlord(String landlordId) {
    return _firestore
        .collection('renewalNotices')
        .where('landlordId', isEqualTo: landlordId)
        .where('status', isEqualTo: 'admin_approved')
        .orderBy('adminApprovedAt', descending: true)
        .snapshots();
  }

  Future<String?> getUserEmail(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      return doc.data()?['email'] as String?;
    } catch (e) {
      print("Error fetching user email: $e");
      return null;
    }
  }

  Stream<QuerySnapshot> getPropertiesForRenewal([String? landlordId]) {
    final ninetyDaysFromNow = DateTime.now().add(const Duration(days: 90));
    
    Query query = _firestore
        .collection('properties')
        .where('status', whereIn: ['occupied', 'Occupied']);
        // .where('leaseEndDate', isLessThanOrEqualTo: Timestamp.fromDate(ninetyDaysFromNow)); // Disabled for testing

    if (landlordId != null) {
      query = query.where('landlordId', isEqualTo: landlordId);
    }
    
    return query.orderBy('leaseEndDate').snapshots().handleError((error) {
      print("ERROR in getPropertiesForRenewal: $error");
    });
  }

  Stream<QuerySnapshot> getRenewalNotices(String landlordId) {
    return _firestore
        .collection('renewalNotices')
        .where('landlordId', isEqualTo: landlordId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Stream<QuerySnapshot> getNoticeForProperty(String propertyId) {
    return _firestore
        .collection('renewalNotices')
        .where('propertyId', isEqualTo: propertyId)
        .limit(1)
        .snapshots();
  }
}
