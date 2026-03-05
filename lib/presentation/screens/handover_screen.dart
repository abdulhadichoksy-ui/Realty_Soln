import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:io';
import 'package:flutter_animate/flutter_animate.dart';

class HandoverScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  final String propertyId;
  final String handoverType; // 'move-in' or 'move-out'

  const HandoverScreen({
    super.key,
    required this.userData,
    required this.propertyId,
    required this.handoverType,
  });

  @override
  State<HandoverScreen> createState() => _HandoverScreenState();
}

class _HandoverScreenState extends State<HandoverScreen> {
  final ImagePicker _picker = ImagePicker();
  final Map<String, List<File>> _areaPhotos = {};
  final TextEditingController _notesController = TextEditingController();
  bool _isSubmitting = false;

  final List<String> _areas = [
    'Living Room',
    'Kitchen',
    'Bathroom',
    'Bedroom 1',
    'Bedroom 2',
    'Balcony',
    'Overall',
  ];

  @override
  void initState() {
    super.initState();
    for (final area in _areas) {
      _areaPhotos[area] = [];
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickImages(String area) async {
    final List<XFile> images = await _picker.pickMultiImage();
    if (images.isNotEmpty) {
      setState(() {
        _areaPhotos[area]?.addAll(images.map((xFile) => File(xFile.path)));
      });
    }
  }

  Future<void> _takePhoto(String area) async {
    final XFile? photo = await _picker.pickImage(source: ImageSource.camera);
    if (photo != null) {
      setState(() {
        _areaPhotos[area]?.add(File(photo.path));
      });
    }
  }

  Future<Map<String, List<String>>> _uploadPhotos() async {
    final Map<String, List<String>> uploadedUrls = {};

    for (final area in _areas) {
      final photos = _areaPhotos[area] ?? [];
      final List<String> urls = [];

      for (int i = 0; i < photos.length; i++) {
        final fileName = '${widget.handoverType}_${area}_${DateTime.now().millisecondsSinceEpoch}_$i.jpg';
        final ref = FirebaseStorage.instance
            .ref()
            .child('handovers')
            .child(widget.propertyId)
            .child(fileName);

        await ref.putFile(photos[i]);
        final url = await ref.getDownloadURL();
        urls.add(url);
      }

      if (urls.isNotEmpty) {
        uploadedUrls[area] = urls;
      }
    }

    return uploadedUrls;
  }

  Future<void> _submitHandover() async {
    // Validate that at least some photos are uploaded
    final totalPhotos = _areaPhotos.values.fold<int>(0, (sum, list) => sum + list.length);
    if (totalPhotos == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload at least one photo'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Upload photos
      final uploadedUrls = await _uploadPhotos();

      // Save handover record to Firestore
      await FirebaseFirestore.instance.collection('handovers').add({
        'propertyId': widget.propertyId,
        'tenantId': widget.userData['uid'],
        'handoverType': widget.handoverType,
        'photos': uploadedUrls,
        'notes': _notesController.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      // Show success message
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.check_circle_rounded, color: Colors.green, size: 60),
          title: const Text('Handover Completed'),
          content: Text(
            widget.handoverType == 'move-in'
                ? 'Move-in documentation has been submitted successfully.'
                : 'Move-out documentation has been submitted successfully.',
          ),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(context); // Close dialog
                Navigator.pop(context); // Close handover screen
              },
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.handoverType == 'move-in' ? 'Move-In Handover' : 'Move-Out Handover'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Info Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withOpacity(0.3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Document the property condition by taking photos of each area. This will be used for comparison.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 300.ms),

            const SizedBox(height: 32),

            // Areas with photo upload
            ..._areas.map((area) => _buildAreaSection(area, theme)).toList(),

            const SizedBox(height: 32),

            // Notes
            Text(
              'Additional Notes',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'Any additional observations or comments...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: theme.colorScheme.surfaceVariant,
              ),
            ),

            const SizedBox(height: 32),

            // Submit Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _submitHandover,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Icon(Icons.check_circle_rounded),
                label: Text(_isSubmitting ? 'Submitting...' : 'Submit Handover'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }

  Widget _buildAreaSection(String area, ThemeData theme) {
    final photos = _areaPhotos[area] ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.photo_camera_rounded, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Text(
              area,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const Spacer(),
            Text(
              '${photos.length} photos',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodySmall?.color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            ...photos.map((file) => Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    file,
                    width: 100,
                    height: 100,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  right: 4,
                  top: 4,
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _areaPhotos[area]?.remove(file);
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),
                ),
              ],
            )),

            // Add from Gallery
            InkWell(
              onTap: () => _pickImages(area),
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.colorScheme.outline.withOpacity(0.5),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.photo_library_rounded,
                      size: 28,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Gallery',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),

            // Add from Camera
            InkWell(
              onTap: () => _takePhoto(area),
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.colorScheme.outline.withOpacity(0.5),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.camera_alt_rounded,
                      size: 28,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Camera',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 24),
      ],
    ).animate().fadeIn(duration: 300.ms, delay: (_areas.indexOf(area) * 50).ms);
  }
}
