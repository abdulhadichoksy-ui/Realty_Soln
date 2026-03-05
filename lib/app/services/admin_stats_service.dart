import 'package:cloud_firestore/cloud_firestore.dart';

class AdminStatsService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get total number of users by role
  Future<Map<String, int>> getUserCountsByRole() async {
    try {
      final usersSnapshot = await _firestore.collection('users').get();
      
      final Map<String, int> counts = {
        'total': usersSnapshot.docs.length,
        'tenant': 0,
        'landlord': 0,
        'vendor': 0,
        'admin': 0,
      };

      for (final doc in usersSnapshot.docs) {
        final role = doc.data()['role'] as String?;
        if (role != null && counts.containsKey(role)) {
          counts[role] = (counts[role] ?? 0) + 1;
        }
      }

      return counts;
    } catch (e) {
      print('Error getting user counts: $e');
      return {'total': 0, 'tenant': 0, 'landlord': 0, 'vendor': 0, 'admin': 0};
    }
  }

  /// Get count of active maintenance tickets
  Future<Map<String, int>> getTicketStats() async {
    try {
      final ticketsSnapshot = await _firestore.collection('maintenance_tickets').get();
      
      final Map<String, int> stats = {
        'total': ticketsSnapshot.docs.length,
        'open': 0,
        'in-progress': 0,
        'completed': 0,
      };

      for (final doc in ticketsSnapshot.docs) {
        final status = (doc.data()['status'] as String?)?.toLowerCase();
        if (status != null && stats.containsKey(status)) {
          stats[status] = (stats[status] ?? 0) + 1;
        }
      }

      return stats;
    } catch (e) {
      print('Error getting ticket stats: $e');
      return {'total': 0, 'open': 0, 'in-progress': 0, 'completed': 0};
    }
  }

  /// Get total revenue from payment transactions
  Future<double> getTotalRevenue() async {
    try {
      final transactionsSnapshot = await _firestore
          .collection('transactions')
          .where('status', isEqualTo: 'completed')
          .get();
      
      double total = 0.0;
      for (final doc in transactionsSnapshot.docs) {
        final amount = doc.data()['amount'];
        if (amount != null) {
          total += (amount is int) ? amount.toDouble() : amount as double;
        }
      }

      return total;
    } catch (e) {
      print('Error getting total revenue: $e');
      return 0.0;
    }
  }

  /// Get revenue for current month
  Future<double> getMonthlyRevenue() async {
    try {
      final now = DateTime.now();
      final startOfMonth = DateTime(now.year, now.month, 1);
      
      final transactionsSnapshot = await _firestore
          .collection('transactions')
          .where('status', isEqualTo: 'completed')
          .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth))
          .get();
      
      double total = 0.0;
      for (final doc in transactionsSnapshot.docs) {
        final amount = doc.data()['amount'];
        if (amount != null) {
          total += (amount is int) ? amount.toDouble() : amount as double;
        }
      }

      return total;
    } catch (e) {
      print('Error getting monthly revenue: $e');
      return 0.0;
    }
  }

  /// Get count of properties in the system
  Future<int> getTotalProperties() async {
    try {
      final propertiesSnapshot = await _firestore.collection('properties').get();
      return propertiesSnapshot.docs.length;
    } catch (e) {
      print('Error getting property count: $e');
      return 0;
    }
  }

  /// Get recent platform activity
  Stream<QuerySnapshot> getRecentActivity({int limit = 10}) {
    // Combine recent tickets as activity feed
    return _firestore
        .collection('maintenance_tickets')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  /// Get count of pending renewal requests
  Future<int> getPendingRenewalCount() async {
    try {
      final snapshot = await _firestore
          .collection('renewalNotices')
          .where('status', isEqualTo: 'requested')
          .get();
      return snapshot.docs.length;
    } catch (e) {
      print('Error getting renewal request count: $e');
      return 0;
    }
  }

  /// Get platform summary for reports
  Future<Map<String, dynamic>> getPlatformSummary() async {
    final userCounts = await getUserCountsByRole();
    final ticketStats = await getTicketStats();
    final totalRevenue = await getTotalRevenue();
    final monthlyRevenue = await getMonthlyRevenue();
    final propertyCount = await getTotalProperties();
    final renewalRequests = await getPendingRenewalCount();

    return {
      'users': userCounts,
      'tickets': ticketStats,
      'revenue': {
        'total': totalRevenue,
        'monthly': monthlyRevenue,
      },
      'properties': propertyCount,
      'renewalRequests': renewalRequests,
      'generatedAt': DateTime.now().toIso8601String(),
    };
  }
}
