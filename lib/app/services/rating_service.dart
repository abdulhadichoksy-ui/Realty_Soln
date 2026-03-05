import 'package:cloud_firestore/cloud_firestore.dart';
import '../../data/models/rating_model.dart';

class RatingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Collection Reference
  CollectionReference get _ratingsCollection => _firestore.collection('ratings');
  CollectionReference get _usersCollection => _firestore.collection('users');

  /// Submit a new rating
  Future<void> submitRating(RatingModel rating) async {
    try {
      // 1. Save the rating document
      await _ratingsCollection.add(rating.toMap());

      // 2. Update the average rating for the target user
      await _updateUserAverageRating(rating.toUserId);
      
      // 3. If it's a ticket-related rating, we might want to flag the ticket as rated
      // This logic can also be handled in the UI/Controller, but good to keep in mind.
      if (rating.ticketId != null) {
         await _firestore.collection('maintenance_tickets').doc(rating.ticketId).update({
           'isRated': true,
         });
      }
      
    } catch (e) {
      print('Error submitting rating: $e');
      rethrow;
    }
  }

  /// Check if a ticket has already been rated by the tenant
  Future<bool> hasRatedTicket(String ticketId) async {
    try {
      final snapshot = await _ratingsCollection
          .where('ticketId', isEqualTo: ticketId)
          .limit(1)
          .get();
      return snapshot.docs.isNotEmpty;
    } catch (e) {
      print('Error checking ticket rating: $e');
      return false;
    }
  }

  /// Check if a user has already rated another user (generic)
  Future<bool> hasRatedUser({required String fromUserId, required String toUserId}) async {
    try {
      final snapshot = await _ratingsCollection
          .where('fromUserId', isEqualTo: fromUserId)
          .where('toUserId', isEqualTo: toUserId)
          .limit(1)
          .get();
      return snapshot.docs.isNotEmpty;
    } catch (e) {
      print('Error checking user rating: $e');
      return false;
    }
  }

  /// Update the aggregated rating for a user
  Future<void> _updateUserAverageRating(String userId) async {
    try {
      final snapshot = await _ratingsCollection.where('toUserId', isEqualTo: userId).get();
      
      if (snapshot.docs.isEmpty) {
        await _usersCollection.doc(userId).update({
          'rating': 0.0,
          'ratingCount': 0,
        });
        return;
      }

      double totalRating = 0;
      int count = snapshot.docs.length;

      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        totalRating += (data['rating'] ?? 0.0) as num;
      }

      double average = totalRating / count;

      await _usersCollection.doc(userId).update({
        'rating': average,
        'ratingCount': count,
      });
    } catch (e) {
      print('Error updating user average rating: $e');
    }
  }
}
