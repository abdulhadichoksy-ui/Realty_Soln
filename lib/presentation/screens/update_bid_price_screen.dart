import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:intl/intl.dart';
import 'package:realty_soln/app/services/bid_service.dart';
import 'package:realty_soln/app/services/ai_video_analysis_service.dart';

class UpdateBidPriceScreen extends StatefulWidget {
  final Map<String, dynamic> ticketData;
  final String bidId;
  final double originalMinAmount;
  final double originalMaxAmount;

  const UpdateBidPriceScreen({
    super.key,
    required this.ticketData,
    required this.bidId,
    required this.originalMinAmount,
    required this.originalMaxAmount,
  });

  @override
  State<UpdateBidPriceScreen> createState() => _UpdateBidPriceScreenState();
}

class _UpdateBidPriceScreenState extends State<UpdateBidPriceScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _vendorRemarksController = TextEditingController();
  final AIVideoAnalysisService _aiService = AIVideoAnalysisService();
  
  // Camera & Video
  CameraController? _cameraController;
  File? _recordedVideo;
  bool _isCameraInitialized = false;
  bool _isRecording = false;
  bool _isProcessing = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  // Animation
  late AnimationController _animationController;
  late Animation<double> _pulseAnimation;

  // AI results
  String _aiGeneratedDescription = '';
  DateTime? _selectedDateTime;

  @override
  void initState() {
    super.initState();
    _amountController.text = widget.originalMaxAmount.toStringAsFixed(0);
    _initializeCamera();
    
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _errorMessage = 'No camera found');
        return;
      }

      _cameraController = CameraController(
        cameras[0],
        ResolutionPreset.high,
        enableAudio: true,
      );

      await _cameraController!.initialize();
      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
          _errorMessage = null;
        });
      }
    } catch (e) {
      setState(() => _errorMessage = 'Camera initialization failed: $e');
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _vendorRemarksController.dispose();
    _cameraController?.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _toggleRecording() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    if (_isRecording) {
      try {
        final videoFile = await _cameraController!.stopVideoRecording();
        await _cameraController!.dispose();
        _cameraController = null;
        
        _animationController.stop();
        _animationController.reset();
        
        setState(() {
          _isRecording = false;
          _isCameraInitialized = false;
          _recordedVideo = File(videoFile.path);
        });
        _generateAIDescription();
      } catch (e) {
        debugPrint("Error stopping recording: $e");
      }
    } else {
      try {
        await _cameraController!.startVideoRecording();
        _animationController.repeat(reverse: true);
        setState(() {
          _isRecording = true;
        });
      } catch (e) {
        debugPrint("Error starting recording: $e");
      }
    }
  }

  Future<void> _generateAIDescription() async {
    if (_recordedVideo == null) return;
    
    setState(() {
      _isProcessing = true;
    });
    
    try {
      final analysis = await _aiService.analyzeVideo(_recordedVideo!);
      if (mounted) {
        setState(() {
          final description = analysis['description'] ?? 'Video recorded for re-bid evidence.';
          _aiGeneratedDescription = description;
          _descriptionController.text = description;
          _isProcessing = false;
        });
      }
    } catch (e) {
      debugPrint('AI analysis failed: $e');
      if (mounted) {
        setState(() {
          const description = "Work assessment recorded at location.";
          _aiGeneratedDescription = description;
          _descriptionController.text = description;
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _retakeVideo() async {
    setState(() {
      _recordedVideo = null;
      _aiGeneratedDescription = '';
      _descriptionController.clear();
      _vendorRemarksController.clear();
      _isCameraInitialized = false;
    });
    await _initializeCamera();
  }
  
  Future<void> _pickDateTime() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );

    if (pickedDate != null && mounted) {
      final TimeOfDay? pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_selectedDateTime ?? DateTime.now()),
      );

      if (pickedTime != null && mounted) {
        setState(() {
          _selectedDateTime = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
        });
      }
    }
  }

  Future<void> _submitPriceUpdate() async {
    if (!_formKey.currentState!.validate()) return;
    if (_recordedVideo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please record a video of the issue/work needed')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final bidService = BidService();
      final newAmount = double.parse(_amountController.text);

      await bidService.updateBidPriceAtLocation(
        bidId: widget.bidId,
        ticketId: widget.ticketData['ticketId'],
        newAmount: newAmount,
        updateReason: _vendorRemarksController.text.trim(),
        aiDescription: _descriptionController.text.trim(),
        proposedTime: _selectedDateTime,
        mediaFiles: [_recordedVideo!],
      );

      if (!mounted) return;

      Navigator.pop(context, true);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Price resubmitted successfully! Bidding has been restarted.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_recordedVideo != null) {
      return _buildReviewScreen();
    }
    return _buildCameraScreen();
  }

  Widget _buildCameraScreen() {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text('Resubmit Bid (Evidence)', style: TextStyle(color: Colors.black)),
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10.0),
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedBuilder(
                      animation: _pulseAnimation,
                      builder: (context, child) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 40),
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                                color: _isRecording 
                                    ? Colors.red.withOpacity(0.6) 
                                    : Colors.red.withOpacity(0.3), 
                                width: 2
                            ),
                            boxShadow: _isRecording ? [
                              BoxShadow(
                                color: Colors.red.withOpacity(0.3),
                                blurRadius: 12 * _pulseAnimation.value,
                                spreadRadius: 2 * _pulseAnimation.value,
                              )
                            ] : [],
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: Colors.red, width: 2),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: Stack(
                                children: [
                                  _buildCameraPreview(),
                                  if (_isRecording)
                                    Positioned(
                                      top: 16,
                                      left: 0,
                                      right: 0,
                                      child: Center(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: Colors.red,
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 12,
                                                height: 12,
                                                decoration: const BoxDecoration(
                                                  color: Colors.white,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              const Text(
                                                'RECORDING',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    Positioned(
                      bottom: 0,
                      child: _buildRecordButton(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 80),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  "Record a short video showing why the price has changed from the original estimate.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReviewScreen() {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Review & Resubmit'),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: _retakeVideo,
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.black),
        ),
        titleTextStyle: const TextStyle(color: Colors.black, fontSize: 20, fontWeight: FontWeight.bold),
      ),
      body: _isProcessing
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 24),
                  Text(
                    'AI is analyzing assessment...',
                    style: theme.textTheme.titleLarge?.copyWith(color: Colors.black),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 48.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      height: 200,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: Icon(Icons.play_circle_outline_rounded, color: Colors.white, size: 64),
                      ),
                    ),
                    const SizedBox(height: 24),
                    
                    const SizedBox(height: 24),

                    Text('Updated Bid Price (AED)', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        hintText: 'Enter new amount',
                        prefixText: 'AED ',
                      ),
                      validator: (v) => (v == null || v.isEmpty) ? "Required" : null,
                    ),
                    
                    const SizedBox(height: 24),
                    
                    Text('Proposed Returning Time', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: _pickDateTime,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade400),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today_outlined, color: Colors.orange, size: 20),
                            const SizedBox(width: 12),
                            Text(
                              _selectedDateTime == null 
                                  ? 'Select Date & Time' 
                                  : DateFormat('MMM dd, yyyy - hh:mm a').format(_selectedDateTime!),
                              style: TextStyle(
                                color: _selectedDateTime == null ? Colors.grey.shade600 : Colors.black,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 24),
                    
                    Text('AI Analysis', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _descriptionController,
                      readOnly: true,
                      decoration: InputDecoration(
                        hintText: 'AI findings will appear here...',
                        // prefixIcon removed as requested
                        filled: true,
                        fillColor: Colors.blue.withOpacity(0.05),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.blue.withOpacity(0.2)),
                        ),
                      ),
                      maxLines: 4,
                    ),
                    
                    const SizedBox(height: 24),

                    Text('Vendor Remarks', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _vendorRemarksController,
                      decoration: const InputDecoration(
                        hintText: 'Describe additional work, parts needed, or other remarks...',
                        prefixIcon: Icon(Icons.description_outlined),
                      ),
                      maxLines: 4,
                      validator: (v) => (v == null || v.isEmpty) ? "Please provide a reason for the price change" : null,
                    ),
                    
                    const SizedBox(height: 40),
                    
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _retakeVideo,
                            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                            child: const Text('Retake Video'),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: _isSubmitting ? null : _submitPriceUpdate,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            child: _isSubmitting 
                                ? const CircularProgressIndicator(color: Colors.white)
                                : const Text('RESUBMIT BID'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildCameraPreview() {
    if (_errorMessage != null) {
      return Container(
        color: Colors.black,
        child: Center(child: Text(_errorMessage!, style: const TextStyle(color: Colors.white))),
      );
    }
    if (!_isCameraInitialized || _cameraController == null) {
      return Container(
        color: Colors.black,
        child: const Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: _cameraController!.value.previewSize!.height,
          height: _cameraController!.value.previewSize!.width,
          child: CameraPreview(_cameraController!),
        ),
      ),
    );
  }

  Widget _buildRecordButton() {
    return GestureDetector(
      onTap: _isCameraInitialized ? _toggleRecording : null,
      child: AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, child) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(
                color: _isRecording ? Colors.red : Colors.red.shade700,
                width: 4,
              ),
              boxShadow: [
                BoxShadow(
                  color: _isRecording ? Colors.red.withOpacity(0.5) : Colors.black.withOpacity(0.2),
                  blurRadius: _isRecording ? 16 * _pulseAnimation.value : 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: _isRecording ? 32 : 64,
                height: _isRecording ? 32 : 64,
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(_isRecording ? 8 : 32),
                ),
              ),
            ),
          );
        }
      ),
    );
  }
}
