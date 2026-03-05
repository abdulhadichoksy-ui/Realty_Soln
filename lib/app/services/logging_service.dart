
import 'package:cloud_firestore/cloud_firestore.dart';

class LoggingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Log an activity for administrative tracking.
  Future<void> logActivity({
    required String action,
    required String details,
    required String category, // e.g., 'Maintenance', 'Rent', 'User'
    required String performedBy, // userId or 'System'
    String? relatedEntityId, // e.g., ticketId, propertyId
    Map<String, dynamic>? metadata,
  }) async {
    try {
      await _firestore.collection('activity_logs').add({
        'action': action,
        'details': details,
        'category': category,
        'performedBy': performedBy,
        'relatedEntityId': relatedEntityId,
        'metadata': metadata,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print("Error logging activity: $e");
      // Fail silently so we don't block the main flow
    }
  }

  /// Get a stream of all activity logs, ordered by newest first.
  Stream<QuerySnapshot> getActivityLogs() {
    return _firestore
        .collection('activity_logs')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }
}
