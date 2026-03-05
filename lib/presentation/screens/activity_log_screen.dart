import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:realty_soln/app/services/logging_service.dart';

class ActivityLogScreen extends StatelessWidget {
  const ActivityLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final LoggingService loggingService = LoggingService();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('System Activity Log', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: loggingService.getActivityLogs(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Error loading logs'));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return const Center(child: Text('No activity logs found.'));
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final timestamp = data['timestamp'] as Timestamp?;
              final dateTime = timestamp?.toDate() ?? DateTime.now();
              final formattedDate = DateFormat('MMM d, y • h:mm a').format(dateTime);
              
              final category = data['category'] ?? 'General';
              final action = data['action'] ?? 'Unknown Action';
              final details = data['details'] ?? '';
              final performedBy = data['performedBy'] ?? 'Unknown';

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildCategoryIcon(category),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(action, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          const SizedBox(height: 4),
                          Text(details, style: const TextStyle(fontSize: 14)),
                          const SizedBox(height: 4),
                          Text(
                            'By: $performedBy • $formattedDate',
                            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildCategoryIcon(String category) {
    IconData iconData;
    Color color;

    switch (category.toLowerCase()) {
      case 'maintenance':
        iconData = Icons.build_circle_outlined;
        color = Colors.orange;
        break;
      case 'rent':
        iconData = Icons.monetization_on_outlined;
        color = Colors.green;
        break;
      case 'property':
        iconData = Icons.home_work_outlined;
        color = Colors.blue;
        break;
      case 'user':
        iconData = Icons.person_outline;
        color = Colors.purple;
        break;
      case 'document':
        iconData = Icons.description_outlined;
        color = Colors.redAccent;
        break;
      default:
        iconData = Icons.info_outline;
        color = Colors.grey;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        shape: BoxShape.circle,
      ),
      child: Icon(iconData, color: color, size: 24),
    );
  }
}
