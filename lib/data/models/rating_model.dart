import 'package:cloud_firestore/cloud_firestore.dart';

enum RatingType {
  vendor, // Tenant rates Vendor
  tenant, // Landlord rates Tenant
  landlord, // Tenant rates Landlord
}

class RatingModel {
  final String id;
  final String fromUserId;
  final String toUserId;
  final double rating;
  final String? review;
  final DateTime timestamp;
  final String? ticketId;
  final RatingType type;

  RatingModel({
    required this.id,
    required this.fromUserId,
    required this.toUserId,
    required this.rating,
    this.review,
    required this.timestamp,
    this.ticketId,
    required this.type,
  });

  factory RatingModel.fromMap(Map<String, dynamic> map, String id) {
    return RatingModel(
      id: id,
      fromUserId: map['fromUserId'] ?? '',
      toUserId: map['toUserId'] ?? '',
      rating: (map['rating'] ?? 0.0).toDouble(),
      review: map['review'],
      timestamp: (map['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      ticketId: map['ticketId'],
      type: RatingType.values.firstWhere(
        (e) => e.toString().split('.').last == (map['type'] ?? 'vendor'),
        orElse: () => RatingType.vendor,
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'fromUserId': fromUserId,
      'toUserId': toUserId,
      'rating': rating,
      'review': review,
      'timestamp': Timestamp.fromDate(timestamp),
      'ticketId': ticketId,
      'type': type.toString().split('.').last,
    };
  }
}
