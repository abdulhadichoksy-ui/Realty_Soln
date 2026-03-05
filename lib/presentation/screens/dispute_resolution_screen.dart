import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';

class DisputeResolutionScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const DisputeResolutionScreen({super.key, required this.userData});

  @override
  State<DisputeResolutionScreen> createState() => _DisputeResolutionScreenState();
}

class _DisputeResolutionScreenState extends State<DisputeResolutionScreen> {
  final TextEditingController _resolutionNotesController = TextEditingController();

  @override
  void dispose() {
    _resolutionNotesController.dispose();
    super.dispose();
  }

  Future<void> _resolveDispute(String ticketId, Map<String, dynamic> ticketData) async {
    final notes = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Resolve Dispute'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Add resolution notes:'),
            const SizedBox(height: 16),
            TextField(
              controller: _resolutionNotesController,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Explain the resolution...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context, _resolutionNotesController.text);
            },
            child: const Text('Resolve'),
          ),
        ],
      ),
    );

    if (notes == null || notes.isEmpty) return;

    try {
      await FirebaseFirestore.instance.collection('concerns').doc(ticketId).update({
        'status': 'Resolved',
        'resolutionNotes': notes,
        'resolvedBy': widget.userData['uid'],
        'resolvedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dispute resolved successfully'),
          backgroundColor: Colors.green,
        ),
      );

      _resolutionNotesController.clear();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB), // Light background for contrast
      appBar: AppBar(
        title: const Text('Dispute Resolution', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: StreamBuilder<QuerySnapshot>(
        // Query concerns collection
        stream: FirebaseFirestore.instance
            .collection('concerns')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return _buildEmptyState(theme, 'No Active Concerns', 'No concerns raised by users');
          }

          // Filter open concerns
          final disputes = snapshot.data!.docs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return data['status'] == 'Open';
          }).toList();

          if (disputes.isEmpty) {
             return _buildEmptyState(theme, 'No Active Disputes', 'All disputes have been resolved');
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16.0),
            itemCount: disputes.length,
            separatorBuilder: (ctx, i) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              final doc = disputes[index];
              final data = doc.data() as Map<String, dynamic>;
              final ticketId = doc.id;

              return _buildDisputeCard(
                context: context,
                ticketId: ticketId,
                ticketData: data,
              ).animate().fadeIn(duration: 300.ms, delay: (index * 50).ms).slideY(begin: 0.1, end: 0, duration: 300.ms);
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, String title, String subtitle) {
     return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            size: 80,
            color: Colors.grey.withOpacity(0.3),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisputeCard({
    required BuildContext context,
    required String ticketId,
    required Map<String, dynamic> ticketData,
  }) {
    final theme = Theme.of(context);
    final createdAt = ticketData['createdAt'] != null 
        ? (ticketData['createdAt'] as Timestamp).toDate() 
        : DateTime.now();
    final formattedDate = DateFormat('MMM dd, yyyy • hh:mm a').format(createdAt);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
            spreadRadius: 1,
          ),
        ],
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.report_problem_rounded,
                  color: Colors.orange,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ticketData['entityType'] ?? 'General Concern',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formattedDate,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                 padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                 decoration: BoxDecoration(
                   color: Colors.red.shade50,
                   borderRadius: BorderRadius.circular(8),
                   border: Border.all(color: Colors.red.shade100),
                 ),
                 child: Text(
                   'OPEN',
                   style: TextStyle(
                     fontSize: 10,
                     fontWeight: FontWeight.bold,
                     color: Colors.red.shade700,
                     letterSpacing: 0.5,
                   ),
                 ),
               ),
            ],
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1, thickness: 1, color: Color(0xFFEEEEEE)),
          ),

          // Content
          const Text(
            "ISSUE DESCRIPTION",
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            ticketData['description'] ?? 'No description provided.',
            style: const TextStyle(
              fontSize: 15,
              height: 1.5,
              color: Color(0xFF2C2C2C),
            ),
          ),
          
          const SizedBox(height: 20),

          // Info Row
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: Colors.grey.shade300,
                  child: const Icon(Icons.person, size: 16, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Raised By", style: TextStyle(fontSize: 10, color: Colors.grey)),
                      Text(
                         ticketData['raisedBy'] ?? 'Unknown User',
                         style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                         overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Could add Reference ID here if needed
                Flexible(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text("Ref ID", style: TextStyle(fontSize: 10, color: Colors.grey)),
                      Text(
                         ticketData['entityId'] ?? '---',
                         style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                         overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Footer Action
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => _resolveDispute(ticketId, ticketData),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black, // Modern black button
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 18),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                'Resolve Dispute',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
