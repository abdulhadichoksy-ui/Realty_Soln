import 'package:cloud_firestore/cloud_firestore.dart';

class PaymentTransactionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Create a payment transaction record in Firestore
  Future<String> createTransaction({
    required String ticketId,
    required String vendorId,
    required String landlordId,
    required double amount,
    required String description,
    required String status,
    String type = 'maintenance_payment',
    String? paymentIntentId,
  }) async {
    try {
      final transactionRef = await _firestore.collection('transactions').add({
        'ticketId': ticketId,
        'vendorId': vendorId,
        'landlordId': landlordId,
        'amount': amount,
        'description': description,
        'status': status,
        'paymentIntentId': paymentIntentId,
        'type': type, // Use the passed type
        'createdAt': FieldValue.serverTimestamp(),
        'processedAt': status == 'completed' ? FieldValue.serverTimestamp() : null,
      });

      // Update maintenance ticket status if payment is completed
      if (status == 'completed') {
        await _firestore.collection('maintenance_tickets').doc(ticketId).update({
          'paymentTransactionId': transactionRef.id,
          'isPaid': true,
        });
      }

      return transactionRef.id;
    } catch (e) {
      print('Error creating transaction: $e');
      rethrow;
    }
  }

  /// Get all transactions for a vendor
  Stream<QuerySnapshot> getVendorTransactions(String vendorId) {
    return _firestore
        .collection('transactions')
        .where('vendorId', isEqualTo: vendorId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Get all transactions for a landlord
  Stream<QuerySnapshot> getLandlordTransactions(String landlordId) {
    return _firestore
        .collection('transactions')
        .where('landlordId', isEqualTo: landlordId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Get transaction by ticket ID
  Future<DocumentSnapshot?> getTransactionByTicket(String ticketId) async {
    try {
      final querySnapshot = await _firestore
          .collection('transactions')
          .where('ticketId', isEqualTo: ticketId)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        return querySnapshot.docs.first;
      }
      return null;
    } catch (e) {
      print('Error getting transaction: $e');
      return null;
    }
  }
}
