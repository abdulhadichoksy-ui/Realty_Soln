import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ManageTagsScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const ManageTagsScreen({super.key, required this.userData});

  @override
  State<ManageTagsScreen> createState() => _ManageTagsScreenState();
}

class _ManageTagsScreenState extends State<ManageTagsScreen> {
  final List<String> availableTags = [
    'Plumber',
    'Electrician',
    'HVAC Technician',
    'Handyman',
    'General',
    'Cleaner',
    'Security Specialist',
    'Painter',
    'Pest Control'
  ];

  late List<String> currentTags;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _initializeTags();
  }

  @override
  void didUpdateWidget(ManageTagsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userData != oldWidget.userData) {
      _initializeTags();
    }
  }

  void _initializeTags() {
    final Set<String> tagSet = {};
    
    // Add tags from 'tags' field
    final rawTags = widget.userData['tags'];
    if (rawTags is List) {
      tagSet.addAll(rawTags.map((e) => e.toString()));
    } else if (rawTags is String) {
      tagSet.add(rawTags);
    }
    
    // Add tags from 'specialization' field (fallback for admin-created accounts)
    final rawSpec = widget.userData['specialization'];
    if (rawSpec is List) {
      tagSet.addAll(rawSpec.map((e) => e.toString()));
    } else if (rawSpec is String) {
      tagSet.add(rawSpec);
    }
    
    setState(() {
      currentTags = tagSet.toList();
    });
  }

  Future<void> _saveTags() async {
    setState(() => _isSaving = true);
    try {
      final uid = widget.userData['uid'] ?? widget.userData['id'];
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'tags': currentTags,
      });
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Service tags updated successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update tags: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Manage Service Tags', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87)),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_isSaving)
            const Center(child: Padding(padding: EdgeInsets.only(right: 16), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))))
          else
            TextButton(
              onPressed: _saveTags,
              child: const Text('SAVE', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Select your specializations",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E)),
            ),
            const SizedBox(height: 8),
            Text(
              "Choose the services you provide to receive relevant maintenance requests.",
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
            const SizedBox(height: 32),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: availableTags.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final tag = availableTags[index];
                final isSelected = currentTags.contains(tag);
                return _buildTagTile(tag, isSelected);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTagTile(String tag, bool isSelected) {
    return GestureDetector(
      onTap: () {
        setState(() {
          if (isSelected) {
            currentTags.remove(tag);
          } else {
            currentTags.add(tag);
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF60A5FA).withOpacity(0.1) : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF60A5FA) : Colors.transparent,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Icon(
              _getTagIcon(tag),
              color: isSelected ? const Color(0xFF60A5FA) : Colors.grey[600],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                tag,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF1A1D1E),
                ),
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle_rounded, color: Color(0xFF60A5FA))
            else
              Icon(Icons.add_circle_outline_rounded, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }

  IconData _getTagIcon(String tag) {
    switch (tag) {
      case 'Plumber': return Icons.plumbing_rounded;
      case 'Electrician': return Icons.electrical_services_rounded;
      case 'HVAC Technician': return Icons.ac_unit_rounded;
      case 'Handyman': return Icons.handyman_rounded;
      case 'Cleaner': return Icons.cleaning_services_rounded;
      case 'Security Specialist': return Icons.security_rounded;
      case 'Painter': return Icons.format_paint_rounded;
      case 'Pest Control': return Icons.bug_report_rounded;
      default: return Icons.category_rounded;
    }
  }
}
