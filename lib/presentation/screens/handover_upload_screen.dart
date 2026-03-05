import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:realty_soln/app/services/handover_analysis_service.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:video_player/video_player.dart';

class HandoverUploadScreen extends StatefulWidget {
  final String propertyId;
  final String propertyName;
  final String landlordId;
  final bool isHandover;
  final Map<String, dynamic>? initialAuditData;

  const HandoverUploadScreen({
    super.key,
    required this.propertyId,
    required this.propertyName,
    required this.landlordId,
    required this.isHandover,
    this.initialAuditData,
  });

  @override
  State<HandoverUploadScreen> createState() => _HandoverUploadScreenState();
}

class _HandoverUploadScreenState extends State<HandoverUploadScreen> {
  final HandoverAnalysisService _analysisService = HandoverAnalysisService();
  final FirestoreService _firestoreService = FirestoreService();
  final ImagePicker _picker = ImagePicker();
  
  File? _videoFile;
  VideoPlayerController? _videoController;
  bool _isUploading = false;
  String? _analysisResult;
  String _status = 'Select a video to begin';
  bool _isViewMode = false;
  bool _isEditing = false;
  late TextEditingController _reportController;

  @override
  void initState() {
    super.initState();
    _reportController = TextEditingController();
    if (widget.initialAuditData != null) {
      _isViewMode = true;
      _analysisResult = widget.initialAuditData!['reportText'];
      _reportController.text = _analysisResult ?? '';
      final date = (widget.initialAuditData!['createdAt'] as Timestamp).toDate();
      _status = 'Report submitted on ${date.day}/${date.month}/${date.year}';
      
      final videoUrl = widget.initialAuditData!['videoUrl'];
      debugPrint('🎥 Initializing video preview for URL: $videoUrl');
      
      if (videoUrl != null && videoUrl != 'no_url' && videoUrl != 'pending_full_implementation') {
        try {
          _videoController = VideoPlayerController.networkUrl(Uri.parse(videoUrl))
            ..initialize().then((_) {
              debugPrint('✅ Video initialized successfully');
              _videoController!.setLooping(false);
              if (_isViewMode) _videoController!.play();
              setState(() {});
            }).catchError((error) {
              debugPrint('❌ Video initialization failed: $error');
            });
        } catch (e) {
          debugPrint('❌ Video controller setup failed: $e');
        }
      } else {
        debugPrint('⚠️ No valid video URL found for preview');
      }
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _reportController.dispose();
    super.dispose();
  }

  Future<void> _saveEditedReport() async {
    final auditId = widget.initialAuditData?['auditId'];
    if (auditId == null) return;

    setState(() {
      _isUploading = true;
      _status = 'Saving changes...';
    });

    try {
      await _firestoreService.updateConditionAuditReport(
        auditId: auditId,
        newReportText: _reportController.text,
      );
      
      setState(() {
        _analysisResult = _reportController.text;
        _isEditing = false;
        _isUploading = false;
        _status = 'Changes saved successfully!';
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report updated successfully'), backgroundColor: Colors.green),
      );
    } catch (e) {
      setState(() {
        _isUploading = false;
        _status = 'Error: $e';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _pickVideo(ImageSource source) async {
    final XFile? video = await _picker.pickVideo(source: source);
    if (video != null) {
      setState(() {
        _videoFile = File(video.path);
        _analysisResult = null;
        _status = 'Video selected. Ready to upload.';
      });
      
      _videoController?.dispose();
      _videoController = VideoPlayerController.file(_videoFile!)
        ..initialize().then((_) {
          setState(() {});
        });
    }
  }

  Future<void> _uploadAndAnalyze() async {
    if (_videoFile == null) return;

    setState(() {
      _isUploading = true;
      _status = 'Uploading and analyzing video... This may take a minute.';
    });

    try {
      debugPrint('🎬 Starting upload and analysis process...');
      
      // 1. Analyze video and get report text and video URL
      final result = await _analysisService.analyzePropertyVideo(
        _videoFile!, 
        widget.isHandover,
      );

      final String reportText = result['reportText'] ?? 'No report generated';
      final String videoUrl = result['videoUrl'] ?? 'no_url';

      debugPrint('📝 AI Report generated. Saving to Firestore...');
      
      // 2. Save to Firestore with real URL
      await _firestoreService.saveConditionAudit(
        propertyId: widget.propertyId,
        type: widget.isHandover ? 'handover' : 'takeover',
        reportText: reportText,
        videoUrl: videoUrl,
        performedBy: widget.landlordId,
      );

      debugPrint('✅ Audit saved successfully!');

      // initialize network controller for the newly saved video
      if (videoUrl != 'no_url' && videoUrl != 'pending_full_implementation') {
        _videoController?.dispose();
        _videoController = VideoPlayerController.networkUrl(Uri.parse(videoUrl))
          ..initialize().then((_) {
            _videoController!.setLooping(false);
            _videoController!.play();
            setState(() {});
          });
      }

      setState(() {
        _analysisResult = reportText;
        _reportController.text = reportText;
        _isUploading = false;
        _status = 'Analysis complete and report saved!';
      });

    } catch (e) {
      debugPrint('❌ Submission Error: $e');
      setState(() {
        _isUploading = false;
        _status = 'Error: $e';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final typeText = widget.isHandover ? 'Handover' : 'Takeover';

    return Scaffold(
      appBar: AppBar(
        title: Text('$typeText Audit'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.propertyName,
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _status,
              style: TextStyle(color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),

            // Video Preview
            if (_videoController != null)
              GestureDetector(
                onTap: () {
                  if (_videoController!.value.isInitialized) {
                    setState(() {
                      _videoController!.value.isPlaying
                          ? _videoController!.pause()
                          : _videoController!.play();
                    });
                  }
                },
                child: AspectRatio(
                  aspectRatio: _videoController!.value.isInitialized 
                      ? _videoController!.value.aspectRatio 
                      : 16/9,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (_videoController!.value.isInitialized)
                          VideoPlayer(_videoController!)
                        else
                          Container(
                            color: Colors.black12,
                            child: const Center(child: CircularProgressIndicator()),
                          ),
                        if (_videoController!.value.isInitialized && !_videoController!.value.isPlaying)
                          Container(
                            color: Colors.black26,
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 80,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              )
            else
              Container(
                height: 200,
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: const Icon(Icons.videocam_outlined, size: 64, color: Colors.grey),
              ),
            

            const SizedBox(height: 24),
            

            if (!_isUploading && _analysisResult == null && !_isViewMode) ...[
              ElevatedButton.icon(
                onPressed: () => _pickVideo(ImageSource.camera),
                icon: const Icon(Icons.camera_alt),
                label: const Text('Record Video'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _pickVideo(ImageSource.gallery),
                icon: const Icon(Icons.photo_library),
                label: const Text('Choose from Gallery'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],

            if (_videoFile != null && !_isUploading && _analysisResult == null && !_isViewMode) ...[
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _uploadAndAnalyze,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Upload & Analyze with AI', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],

            if (_isUploading) ...[
              const SizedBox(height: 32),
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 16),
              const Text('This may take up to a minute...', textAlign: TextAlign.center),
            ],

            if (_analysisResult != null) ...[
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'AI Condition Report',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  if (_isViewMode && !_isEditing)
                    TextButton.icon(
                      onPressed: () => setState(() => _isEditing = true),
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text('Edit'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (_isEditing) ...[
                TextField(
                  controller: _reportController,
                  maxLines: null,
                  decoration: InputDecoration(
                    hintText: 'Edit report...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: Colors.blue.withOpacity(0.05),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _isEditing = false;
                            _reportController.text = _analysisResult ?? '';
                          });
                        },
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _saveEditedReport,
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
                        child: const Text('Save Changes'),
                      ),
                    ),
                  ],
                ),
              ] else
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue.withOpacity(0.2)),
                  ),
                  child: Text(_analysisResult!),
                ),
              const SizedBox(height: 24),
              if (!_isEditing)
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Done'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
