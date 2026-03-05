import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Rejects all pending bids for a ticket except the specified bidId.
  Future<void> _rejectOtherBids(String ticketId, String acceptedBidId) async {
    try {
      final bidsQuery = await _firestore
          .collection('maintenance_tickets')
          .doc(ticketId)
          .collection('bids')
          .where('status', whereIn: ['pending', 'Pending Approval'])
          .get();

      final batch = _firestore.batch();
      bool hasUpdates = false;

      for (var doc in bidsQuery.docs) {
        if (doc.id != acceptedBidId) {
          batch.update(doc.reference, {
            'status': 'Rejected',
            'updatedAt': Timestamp.now(),
          });
          hasUpdates = true;
        }
      }

      if (hasUpdates) {
        await batch.commit();
      }
    } catch (e) {
      print("Error rejecting other bids: $e");
    }
  }

  // --- STREAMS ---

  Stream<QuerySnapshot> getPendingTicketsForTenant(String tenantId) {
    return _firestore
        .collection('maintenance_tickets')
        .where('tenantId', isEqualTo: tenantId)
        .where('status', isNotEqualTo: 'Closed')
        .snapshots();
  }

  Stream<QuerySnapshot> getBidsForTicket(String ticketId) {
    return _firestore
        .collection('maintenance_tickets')
        .doc(ticketId)
        .collection('bids')
        .snapshots();
  }

  Stream<QuerySnapshot> getPropertiesForLandlord(String landlordId) {
    return _firestore
        .collection('properties')
        .where('landlordId', isEqualTo: landlordId)
        .snapshots();
  }

  Stream<QuerySnapshot> getTicketsForLandlord(String landlordId) {
    return _firestore
        .collection('maintenance_tickets')
        .where('landlordId', isEqualTo: landlordId)
        .snapshots();
  }

  Stream<QuerySnapshot> getActionableTicketsForTenant(String tenantId, {String? propertyId}) {
    var query = _firestore
        .collection('maintenance_tickets')
        .where('tenantId', isEqualTo: tenantId)
        .where('lowestBidMaxAmount', isGreaterThan: 0)
        .where('lowestBidMaxAmount', isLessThan: 500);
    
    if (propertyId != null) {
      query = query.where('propertyId', isEqualTo: propertyId);
    }
    
    return query.snapshots();
  }

  Stream<DocumentSnapshot> getRentPaymentStatus(String tenantId, String propertyId, String monthKey) {
    return _firestore
        .collection('rent_payments')
        .doc('${tenantId}_${propertyId}_$monthKey')
        .snapshots();
  }

  Stream<QuerySnapshot> getNewTicketsForVendors(String? vendorType, {List<String>? vendorTags}) {
    if (vendorType == null) {
      print('WARNING: getNewTicketsForVendors called with null vendorType');
      return _firestore.collection('maintenance_tickets').where('status', isEqualTo: '__NONE__').snapshots();
    }

    print('DEBUG: getNewTicketsForVendors for type: $vendorType, tags: $vendorTags');
    
    // Check for both 'New' and 'new' statuses to be safe
    var query = _firestore
        .collection('maintenance_tickets')
        .where('status', whereIn: ['New', 'new', 'Open', 'open']);

    final type = vendorType.toLowerCase();

    if (type == 'in-house' || type == 'inhouse') {
      // In-house vendors see all new tickets
    } else {
      // Third-party vendors see tickets matching their specialization
      if (vendorTags != null && vendorTags.isNotEmpty) {
        // Tag Normalization Mapping
        const Map<String, String> tagMap = {
          'Plumbing': 'Plumber',
          'Electrical': 'Electrician',
          'AC': 'HVAC Technician',
          'Air Conditioning': 'HVAC Technician',
          'HVAC': 'HVAC Technician',
          'Painting': 'Painter',
          'Cleaning': 'Cleaner',
          'Security': 'Security Specialist'
        };

        // Create a expanded list of tags to search for (original + normalized)
        final List<String> expandedTags = [...vendorTags];
        for (final tag in vendorTags) {
          // If vendor has 'Plumber', add 'Plumbing' to the search to catch those tickets
          tagMap.forEach((key, value) {
            if (value == tag && !expandedTags.contains(key)) {
              expandedTags.add(key);
            }
          });
        }

        // We include 'General' and null/missing tag cases if they have any tags at all
        query = query.where('vendorTag', whereIn: expandedTags);
      } else {
        // If they are third-party but have no tags, they see nothing
        return _firestore.collection('maintenance_tickets').where('status', isEqualTo: '__NONE__').snapshots();
      }
    }
    
    return query.snapshots();
  }

  Stream<QuerySnapshot> getAssignedJobsForVendor(String vendorId) {
    return _firestore
        .collection('maintenance_tickets')
        .where('assignedTo', isEqualTo: vendorId)
        .where('status', whereIn: ['Assigned', 'In Progress'])
        .snapshots();
  }

  Stream<QuerySnapshot> getBidsForVendor(String vendorId) {
    return _firestoreGroupQuery('bids')
        .where('vendorId', isEqualTo: vendorId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // Helper for Group Query
  Query _firestoreGroupQuery(String collectionId) {
    return _firestore.collectionGroup(collectionId);
  }

  // --- FUTURES ---

  Future<void> recordRentPayment({
    required String tenantId,
    required String propertyId,
    required double amount,
    required String monthKey,
  }) async {
    await _firestore.collection('rent_payments').doc('${tenantId}_${propertyId}_$monthKey').set({
      'tenantId': tenantId,
      'propertyId': propertyId,
      'amount': amount,
      'monthKey': monthKey,
      'status': 'Paid',
      'paidAt': FieldValue.serverTimestamp(),
    });
  }

  Future<List<String>> uploadPropertyImages(List<dynamic> images) async {
    List<String> urls = [];
    for (var image in images) {
      String path = 'properties/${DateTime.now().millisecondsSinceEpoch}_${image.hashCode}.jpg';
      Reference ref = _storage.ref().child(path);
      
      UploadTask uploadTask;
      if (image is File) {
        uploadTask = ref.putFile(image);
      } else {
        // Handle XFile or other types if necessary
        uploadTask = ref.putData(await image.readAsBytes());
      }
      
      final snapshot = await uploadTask;
      final url = await snapshot.ref.getDownloadURL();
      urls.add(url);
    }
    return urls;
  }

  Future<Map<String, dynamic>?> getUserByEmail(String email) async {
    final query = await _firestore
        .collection('users')
        .where('email', isEqualTo: email)
        .limit(1)
        .get();
    
    if (query.docs.isEmpty) return null;
    final data = query.docs.first.data();
    data['uid'] = query.docs.first.id;
    return data;
  }

  Future<void> updateProperty({
    required String propertyId,
    required Map<String, dynamic> propertyData,
  }) async {
    await _firestore.collection('properties').doc(propertyId).update(propertyData);
  }

  Future<String> createProperty({
    required String landlordId,
    required Map<String, dynamic> propertyData,
  }) async {
    final docRef = await _firestore.collection('properties').add({
      ...propertyData,
      'landlordId': landlordId,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return docRef.id;
  }

  Future<void> deleteTicket(String ticketId) async {
    await _firestore.collection('maintenance_tickets').doc(ticketId).delete();
  }

  Future<void> raiseConcern({
    required String entityId,
    required String entityType,
    required String description,
  }) async {
    await _firestore.collection('concerns').add({
      'entityId': entityId,
      'entityType': entityType,
      'description': description,
      'status': 'Open',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<Map<String, dynamic>> getLandlordStats(String uid) async {
    // Basic aggregation for landlord
    final properties = await _firestore
        .collection('properties')
        .where('landlordId', isEqualTo: uid)
        .get();
    
    final openTickets = await _firestore
        .collection('maintenance_tickets')
        .where('landlordId', isEqualTo: uid)
        .where('status', isNotEqualTo: 'Closed')
        .get();

    return {
      'properties': properties.docs.length,
      'tenants': 0, // Placeholder
      'revenue': 0.0, // Placeholder
      'openTickets': openTickets.docs.length,
    };
  }

  Future<Map<String, int>> getVendorStats(String uid) async {
    final inProgress = await _firestore
        .collection('maintenance_tickets')
        .where('assignedTo', isEqualTo: uid)
        .where('status', isEqualTo: 'In Progress')
        .get();
    
    final completed = await _firestore
        .collection('maintenance_tickets')
        .where('assignedTo', isEqualTo: uid)
        .where('status', isEqualTo: 'Resolved')
        .get();

    return {
      'inProgress': inProgress.docs.length,
      'completed': completed.docs.length,
    };
  }

  /// Upload a document to Firebase Storage and save metadata to Firestore
  Future<void> uploadDocument({
    required File file,
    required String fileName,
    String? tenantId,
    String? landlordId,
    String? vendorId,
    String? category,
  }) async {
    try {
      // Upload file to Firebase Storage
      final String path = 'documents/${DateTime.now().millisecondsSinceEpoch}_$fileName';
      final Reference ref = _storage.ref().child(path);
      final UploadTask uploadTask = ref.putFile(file);
      final TaskSnapshot snapshot = await uploadTask;
      final String downloadUrl = await snapshot.ref.getDownloadURL();

      // Save document metadata to Firestore
      await _firestore.collection('documents').add({
        'name': fileName,
        'fileUrl': downloadUrl,
        'tenantId': tenantId ?? '',
        'landlordId': landlordId ?? '',
        'vendorId': vendorId ?? '',
        'category': category ?? 'Other',
        'uploadDate': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error uploading document: $e');
      rethrow;
    }
  }

  /// Assign a tenant to a property
  Future<void> assignTenantToProperty({
    required String propertyId,
    required String tenantId,
  }) async {
    try {
      // Update property with tenant ID
      await _firestore.collection('properties').doc(propertyId).update({
        'tenantId': tenantId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Update user document with property ID
      await _firestore.collection('users').doc(tenantId).update({
        'propertyId': propertyId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error assigning tenant to property: $e');
      rethrow;
    }
  }

  /// Search for users by name or email
  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    try {
      if (query.isEmpty) {
        // Return first 50 users if query is empty
        final snapshot = await _firestore
            .collection('users')
            .limit(50)
            .get();
        
        return snapshot.docs.map((doc) {
          final data = doc.data();
          data['uid'] = doc.id;
          return data;
        }).toList();
      }

      // Search by name or email (case-insensitive)
      final queryLower = query.toLowerCase();
      final snapshot = await _firestore
          .collection('users')
          .get();

      return snapshot.docs.where((doc) {
        final data = doc.data();
        final name = (data['fullName'] ?? '').toString().toLowerCase();
        final email = (data['email'] ?? '').toString().toLowerCase();
        return name.contains(queryLower) || email.contains(queryLower);
      }).map((doc) {
        final data = doc.data();
        data['uid'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      print('Error searching users: $e');
      return [];
    }
  }

  /// Get documents for a specific user based on their role
  Stream<QuerySnapshot> getDocumentsForUser(String userId, String userRole) {
    // Determine which field to query based on role
    if (userRole.toLowerCase() == 'landlord') {
      return _firestore
          .collection('documents')
          .where('landlordId', isEqualTo: userId)
          .orderBy('uploadDate', descending: true)
          .snapshots();
    } else if (userRole.toLowerCase() == 'vendor') {
      return _firestore
          .collection('documents')
          .where('vendorId', isEqualTo: userId)
          .orderBy('uploadDate', descending: true)
          .snapshots();
    } else {
      // Default to tenant
      return _firestore
          .collection('documents')
          .where('tenantId', isEqualTo: userId)
          .orderBy('uploadDate', descending: true)
          .snapshots();
    }
  }

  /// Update the report text of an existing condition audit
  Future<void> updateConditionAuditReport({
    required String auditId,
    required String newReportText,
  }) async {
    try {
      await _firestore.collection('condition_audits').doc(auditId).update({
        'reportText': newReportText,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error updating condition audit report: $e');
      rethrow;
    }
  }

  /// Save a new condition audit (handover/takeover)
  Future<void> saveConditionAudit({
    required String propertyId,
    required String type,
    required String reportText,
    required String videoUrl,
    required String performedBy,
  }) async {
    try {
      await _firestore.collection('condition_audits').add({
        'propertyId': propertyId,
        'type': type, // 'handover' or 'takeover'
        'reportText': reportText,
        'videoUrl': videoUrl,
        'performedBy': performedBy,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error saving condition audit: $e');
      rethrow;
    }
  }

  /// Place a bid on a maintenance ticket
  Future<void> placeBid({
    required String ticketId,
    required String vendorId,
    required double amount,
    required String notes,
    required String ticketTitle,
    required String ticketCategory,
  }) async {
    try {
      await _firestore
          .collection('maintenance_tickets')
          .doc(ticketId)
          .collection('bids')
          .add({
        'vendorId': vendorId,
        'amount': amount,
        'notes': notes,
        'ticketTitle': ticketTitle,
        'ticketCategory': ticketCategory,
        'status': 'Pending Approval',
        'createdAt': Timestamp.now(),  // Use Timestamp.now() for immediate local sorting
        'updatedAt': Timestamp.now(),
      });
    } catch (e) {
      print('Error placing bid: $e');
      rethrow;
    }
  }

  /// Get the latest condition audit for a property by type
  Future<Map<String, dynamic>?> getLatestConditionAudit(String propertyId, String type) async {
    try {
      final snapshot = await _firestore
          .collection('condition_audits')
          .where('propertyId', isEqualTo: propertyId)
          .where('type', isEqualTo: type)
          .orderBy('createdAt', descending: true)
          .limit(1)
          .get();

      if (snapshot.docs.isEmpty) return null;
      
      final data = snapshot.docs.first.data();
      data['auditId'] = snapshot.docs.first.id;
      return data;
    } catch (e) {
      print('Error getting latest condition audit: $e');
      return null;
    }
  }

  /// Accept a bid (landlord accepting a vendor's bid)
  Future<void> acceptBid({
    required String ticketId,
    required String bidId,
    required String vendorId,
    double? amount,
  }) async {
    try {
      final batch = _firestore.batch();

      // Update the bid status to accepted
      final bidRef = _firestore
          .collection('maintenance_tickets')
          .doc(ticketId)
          .collection('bids')
          .doc(bidId);
      batch.update(bidRef, {
        'status': 'Accepted',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Update the ticket to assign it to the vendor
      final ticketRef = _firestore.collection('maintenance_tickets').doc(ticketId);
      batch.update(ticketRef, {
        'status': 'Assigned',
        'assignedTo': vendorId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();

      // Reject other bids
      await _rejectOtherBids(ticketId, bidId);
    } catch (e) {
      print('Error accepting bid: $e');
      rethrow;
    }
  }

  /// Accept a bid by tenant (for low-value tickets)
  Future<void> acceptBidByTenant({
    required String ticketId,
    required String bidId,
    required String vendorId,
    double? amount,
  }) async {
    try {
      final batch = _firestore.batch();

      // Update the bid status to accepted
      final bidRef = _firestore
          .collection('maintenance_tickets')
          .doc(ticketId)
          .collection('bids')
          .doc(bidId);
      batch.update(bidRef, {
        'status': 'Accepted',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Update the ticket to assign it to the vendor
      final ticketRef = _firestore.collection('maintenance_tickets').doc(ticketId);
      batch.update(ticketRef, {
        'status': 'Assigned',
        'assignedTo': vendorId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();

      // Reject other bids
      await _rejectOtherBids(ticketId, bidId);
    } catch (e) {
      print('Error accepting bid by tenant: $e');
      rethrow;
    }
  }

  /// Submit a job completion request (vendor marking job as complete)
  Future<void> submitJobCompletionRequest({
    required String ticketId,
    String? completionNotes,
    String? notes,
    List<File>? workImages,
  }) async {
    try {
      final finalNotes = notes ?? completionNotes ?? '';
      await _firestore.collection('maintenance_tickets').doc(ticketId).update({
        'status': 'Pending Approval',
        'completionNotes': finalNotes,
        if (workImages != null) 'workImages': workImages,
        'completionRequestedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error submitting job completion request: $e');
      rethrow;
    }
  }

  /// Reject a ticket by in-house vendor
  Future<void> rejectTicketByInhouse({
    required String ticketId,
    required String reason,
    String? vendorId,
  }) async {
    try {
      await _firestore.collection('maintenance_tickets').doc(ticketId).update({
        'status': 'New',
        'assignedTo': null,
        'rejectionReason': reason,
        'rejectedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error rejecting ticket by in-house vendor: $e');
      rethrow;
    }
  }

  /// Check if a tenant is already linked to a property
  Future<bool> isTenantLinked(String tenantId) async {
    try {
      final userDoc = await _firestore.collection('users').doc(tenantId).get();
      if (!userDoc.exists) return false;
      
      final data = userDoc.data();
      final propertyId = data?['propertyId'];
      
      return propertyId != null && propertyId.toString().isNotEmpty;
    } catch (e) {
      print('Error checking if tenant is linked: $e');
      return false;
    }
  }

  /// Accept a rent renewal offer
  Future<void> acceptRenewalOffer(String renewalId, String tenantId) async {
    try {
      await _firestore.collection('rent_renewals').doc(renewalId).update({
        'status': 'Accepted',
        'acceptedBy': tenantId,
        'acceptedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error accepting renewal offer: $e');
      rethrow;
    }
  }

  /// Create a new maintenance ticket
  Future<String> createMaintenanceTicket({
    required String tenantId,
    required String propertyId,
    required String landlordId,
    required String title,
    required String description,
    required String category,
    String priority = 'Medium',
    List<File>? mediaFiles,
    List<String>? mediaUrls,
    String? vendorTag,
    Timestamp? availabilityTime,
    DateTime? availabilityStart,
    DateTime? availabilityEnd,
    bool isOffHours = false,
  }) async {
    try {
      // If mediaFiles are provided, we would need to upload them first
      // For now, we'll just use mediaUrls if provided
      final List<String> urls = mediaUrls ?? [];
      
      final Map<String, dynamic> ticketData = {
        'tenantId': tenantId,
        'propertyId': propertyId,
        'landlordId': landlordId,
        'title': title,
        'description': description,
        'category': category,
        'priority': priority,
        'status': 'New',
        'mediaUrls': urls,
        'vendorTag': vendorTag,
        'isOffHours': isOffHours,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      
      if (availabilityTime != null) {
        ticketData['availabilityTime'] = availabilityTime;
      }
      
      if (availabilityStart != null) {
        ticketData['availabilityStart'] = Timestamp.fromDate(availabilityStart);
      }
      
      if (availabilityEnd != null) {
        ticketData['availabilityEnd'] = Timestamp.fromDate(availabilityEnd);
      }
      
      final docRef = await _firestore.collection('maintenance_tickets').add(ticketData);
      return docRef.id;
    } catch (e) {
      print('Error creating maintenance ticket: $e');
      rethrow;
    }
  }

  /// Get properties for a specific tenant
  Stream<QuerySnapshot> getPropertiesForTenant(String tenantId) {
    return _firestore
        .collection('properties')
        .where('tenantId', isEqualTo: tenantId)
        .snapshots();
  }

  /// Delete a property
  Future<void> deleteProperty({required String propertyId}) async {
    try {
      await _firestore.collection('properties').doc(propertyId).delete();
    } catch (e) {
      print('Error deleting property: $e');
      rethrow;
    }
  }

  /// Upload a tenancy contract to Firebase Storage
  Future<String> uploadTenancyContract(File file) async {
    try {
      String path = 'contracts/${DateTime.now().millisecondsSinceEpoch}_contract.pdf';
      Reference ref = _storage.ref().child(path);
      UploadTask uploadTask = ref.putFile(file);
      final snapshot = await uploadTask;
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      print('Error uploading tenancy contract: $e');
      rethrow;
    }
  }

  /// Request to link a tenant to a property (Landlord Action)
  Future<void> requestTenantLink({
    required String propertyId,
    required String landlordId,
    required String tenantId,
    required String contractUrl,
  }) async {
    try {
      await _firestore.collection('properties').doc(propertyId).update({
        'pendingTenantId': tenantId,
        'tenancyContractUrl': contractUrl,
        'tenancyStatus': 'pending',
        'tenancyRequestedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error requesting tenant link: $e');
      rethrow;
    }
  }

  /// Approve a tenant link request (Admin Action)
  Future<void> approveTenantLink({
    required String propertyId,
    required String tenantId,
  }) async {
    try {
      final batch = _firestore.batch();
      
      // Calculate Lease Dates
      final now = DateTime.now();
      final leaseStartDate = now;
      final leaseEndDate = DateTime(now.year + 1, now.month, now.day);
      final renewalReminderDate = leaseEndDate.subtract(const Duration(days: 90));

      // Update Property
      final propertyRef = _firestore.collection('properties').doc(propertyId);
      batch.update(propertyRef, {
        'tenantId': tenantId,
        'status': 'occupied',
        'tenancyStatus': 'approved',
        'tenancyApprovedAt': FieldValue.serverTimestamp(),
        'leaseStartDate': Timestamp.fromDate(leaseStartDate),
        'leaseEndDate': Timestamp.fromDate(leaseEndDate),
        'renewalReminderDate': Timestamp.fromDate(renewalReminderDate),
        'pendingTenantId': FieldValue.delete(),
      });

      // Update Tenant User
      final userRef = _firestore.collection('users').doc(tenantId);
      batch.update(userRef, {
        'propertyId': propertyId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();
    } catch (e) {
      print('Error approving tenant link: $e');
      rethrow;
    }
  }

  /// Reject a tenant link request (Admin Action)
  Future<void> rejectTenantLink({required String propertyId}) async {
    try {
      await _firestore.collection('properties').doc(propertyId).update({
        'tenancyStatus': 'rejected',
        'pendingTenantId': FieldValue.delete(),
        'tenancyContractUrl': FieldValue.delete(),
        'tenancyRejectedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error rejecting tenant link: $e');
      rethrow;
    }
  }

  /// Get properties with pending tenancy requests
  Stream<QuerySnapshot> getPendingTenancyRequests() {
    return _firestore
        .collection('properties')
        .where('tenancyStatus', isEqualTo: 'pending')
        .snapshots();
  }
}

