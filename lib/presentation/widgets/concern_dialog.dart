
import 'package:flutter/material.dart';
import 'package:realty_soln/app/services/firestore_service.dart';

class ConcernDialog extends StatefulWidget {
  final String title;
  final String entityId; // ticketId, noticeId, etc.
  final String entityType; // 'Maintenance Ticket', 'Rent Renewal'
  final String defaultDescription;

  const ConcernDialog({
    super.key,
    required this.title,
    required this.entityId,
    required this.entityType,
    this.defaultDescription = '',
  });

  @override
  State<ConcernDialog> createState() => _ConcernDialogState();
}

class _ConcernDialogState extends State<ConcernDialog> {
  final TextEditingController _controller = TextEditingController();
  final FirestoreService _firestoreService = FirestoreService();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _controller.text = widget.defaultDescription;
  }

  Future<void> _submitConcern() async {
    if (_controller.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please describe your concern.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _firestoreService.raiseConcern(
        entityId: widget.entityId,
        entityType: widget.entityType,
        description: _controller.text.trim(),
      );

      if (mounted) {
        Navigator.pop(context, true); // Return true on success
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Concern raised and reported to Admin.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error raising concern: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text("Please describe your concern. This will be escalated to the Admin."),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Enter details here...',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _submitConcern,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange,
            foregroundColor: Colors.white,
          ),
          child: _isLoading 
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
            : const Text('Raise Concern'),
        ),
      ],
    );
  }
}
