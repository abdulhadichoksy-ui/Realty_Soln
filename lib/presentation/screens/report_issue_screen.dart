import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:intl/intl.dart';
import 'package:realty_soln/app/services/auth_service.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:realty_soln/app/services/ai_video_analysis_service.dart';

class ReportIssueScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  final VoidCallback? onSubmitted;
  final String? selectedPropertyId;
  final String? selectedLandlordId;
  
  const ReportIssueScreen({
    super.key, 
    required this.userData,
    this.onSubmitted,
    this.selectedPropertyId,
    this.selectedLandlordId,
  });

  @override
  State<ReportIssueScreen> createState() => _ReportIssueScreenState();
}

class _ReportIssueScreenState extends State<ReportIssueScreen> with SingleTickerProviderStateMixin {
  // Services
  final FirestoreService _firestoreService = FirestoreService();
  final AuthService _authService = AuthService();
  final AIVideoAnalysisService _aiService = AIVideoAnalysisService();

  // Camera
  CameraController? _cameraController;
  List<CameraDescription>? _cameras;
  bool _isCameraInitialized = false;
  bool _isRecording = false;
  bool _isProcessing = false;
  String? _errorMessage;
  
  // Animation
  late AnimationController _animationController;
  late Animation<double> _pulseAnimation;

  // Review state
  File? _recordedVideo;
  String _aiGeneratedTitle = '';
  String _aiGeneratedDescription = '';
  String _aiGeneratedCategory = 'Other';
  String _aiGeneratedVendorTag = 'General';
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _categoryController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initializeCamera();
    
    // Initialize animation for pulsing effect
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
      _cameras = await availableCameras();
      if (_cameras == null || _cameras!.isEmpty) {
        setState(() {
          _errorMessage = 'No camera found on this device';
        });
        return;
      }

      _cameraController = CameraController(
        _cameras![0],
        ResolutionPreset.high,
        enableAudio: true,
      );

      await _cameraController!.initialize();
      
      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to initialize camera: $e';
      });
    }
  }

  Future<void> _toggleRecording() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }

    if (_isRecording) {
      // Stop recording
      try {
        final videoFile = await _cameraController!.stopVideoRecording();
        
        // Dispose camera immediately to free resources and prevent nav issues
        await _cameraController!.dispose();
        _cameraController = null;
        
        _animationController.stop();
        _animationController.reset();
        
        setState(() {
          _isRecording = false;
          _isCameraInitialized = false; // Mark as uninitialized
          _recordedVideo = File(videoFile.path);
        });
        _generateAIDescription();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error stopping recording: $e'), backgroundColor: Colors.red),
          );
        }
      }
    } else {
      // Start recording
      try {
        await _cameraController!.startVideoRecording();
        _animationController.repeat(reverse: true);
        setState(() {
          _isRecording = true;
        });
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error starting recording: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Future<void> _generateAIDescription() async {
    if (_recordedVideo == null) return;
    
    setState(() {
      _isProcessing = true;
    });
    
    try {
      // Call AI service to analyze video
      final analysis = await _aiService.analyzeVideo(_recordedVideo!);
      
      setState(() {
        _aiGeneratedTitle = analysis['title'] ?? 'Maintenance Issue';
        _aiGeneratedDescription = analysis['description'] ?? 'Video recorded for maintenance review';
        _aiGeneratedCategory = analysis['category'] ?? 'Other';
        _aiGeneratedVendorTag = analysis['vendorTag'] ?? 'General';
        
        _titleController.text = _aiGeneratedTitle;
        _descriptionController.text = _aiGeneratedDescription;
        _categoryController.text = _aiGeneratedCategory;
        _isProcessing = false;
      });
    } catch (e) {
      debugPrint('AI analysis failed: $e');
      // Fallback to simple description
      final now = DateTime.now();
      setState(() {
        _aiGeneratedTitle = "Maintenance Request - ${DateFormat('MMM d, yyyy').format(now)}";
        _aiGeneratedDescription = "Issue recorded for maintenance review.";
        _aiGeneratedCategory = 'Other';
        _aiGeneratedVendorTag = 'General';
        
        _titleController.text = _aiGeneratedTitle;
        _descriptionController.text = _aiGeneratedDescription;
        _categoryController.text = _aiGeneratedCategory;
        _isProcessing = false;
      });
    }
  }

  DateTime? _availabilityStart;
  DateTime? _availabilityEnd;
  bool _isOffHours = false;
  static const double _offHoursCharge = 150.0;

  Future<void> _selectAvailabilityTime(BuildContext context) async {
    final DateTimeRange? pickedRange = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      initialDateRange: _availabilityStart != null && _availabilityEnd != null
          ? DateTimeRange(start: _availabilityStart!, end: _availabilityEnd!)
          : null,
      helpText: "Select Availability Date Range",
    );

    if (pickedRange != null) {
      if (!mounted) return;
      
      // Select Start Time
      final TimeOfDay? pickedStartTime = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 9, minute: 0),
        helpText: "Select Start Time (for the start date)",
      );

      if (pickedStartTime == null) return;
      
      if (!mounted) return;

      // Select End Time
      final TimeOfDay? pickedEndTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: pickedStartTime.hour + 1, minute: pickedStartTime.minute),
        helpText: "Select End Time (for the end date)",
      );

      if (pickedEndTime == null) return;

      final startDateTime = DateTime(
        pickedRange.start.year,
        pickedRange.start.month,
        pickedRange.start.day,
        pickedStartTime.hour,
        pickedStartTime.minute,
      );

      final endDateTime = DateTime(
        pickedRange.end.year,
        pickedRange.end.month,
        pickedRange.end.day,
        pickedEndTime.hour,
        pickedEndTime.minute,
      );

      if (endDateTime.isBefore(startDateTime)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('End date/time must be after start date/time'), backgroundColor: Colors.red),
        );
        return;
      }

      setState(() {
        _availabilityStart = startDateTime;
        _availabilityEnd = endDateTime;
        _isOffHours = _checkIfOffHours(startDateTime, endDateTime);
      });
    }
  }

  bool _checkIfOffHours(DateTime start, DateTime end) {
    bool isTimeOff(DateTime dt) {
      // Mon-Fri: weekday is 1-5. Sat=6, Sun=7.
      if (dt.weekday == DateTime.saturday || dt.weekday == DateTime.sunday) return true;
      if (dt.hour < 9 || dt.hour >= 18) return true;
      return false;
    }

    if (isTimeOff(start)) return true;
    if (isTimeOff(end)) return true;

    // Check if the range spans across a weekend or overnight
    // (e.g., Friday 5 PM to Monday 10 AM)
    if (end.difference(start).inHours > 9) {
      // If it's more than a standard work day, it likely spans off-hours
      return true;
    }

    return false;
  }

  Future<void> _submitIssue() async {
    print("DEBUG: _submitIssue called"); // LOG
    if (_recordedVideo == null) {
        print("DEBUG: No recorded video");
        return;
    }
    
    if (_availabilityStart == null || _availabilityEnd == null) {
      print("DEBUG: No availability selected");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select your availability time range'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    // Final off-hours check (check if current time is off-hours OR availability is off-hours)
    final now = DateTime.now();
    final bool currentIsOffHours = _checkIfOffHours(now, now.add(const Duration(minutes: 1)));
    final bool finalIsOffHours = _isOffHours || currentIsOffHours;

    final String? landlordId = widget.selectedLandlordId ?? widget.userData['landlordId'];
    final String? propertyId = widget.selectedPropertyId ?? widget.userData['propertyId'];
    print("DEBUG: LandlordID: $landlordId, PropertyID: $propertyId"); // LOG

    if (landlordId == null || propertyId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error: Landlord or Property ID not assigned to your account.'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() {
          _isProcessing = false;
        });
      }
      return;
    }

    try {
      print("DEBUG: Calling createMaintenanceTicket..."); // LOG
      await _firestoreService.createMaintenanceTicket(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _categoryController.text.isNotEmpty ? _categoryController.text : "Other",
        mediaFiles: [_recordedVideo!],
        tenantId: _authService.currentUser!.uid,
        landlordId: landlordId,
        propertyId: propertyId,
        availabilityStart: _availabilityStart,
        availabilityEnd: _availabilityEnd,
        vendorTag: _aiGeneratedVendorTag,
        isOffHours: finalIsOffHours,
      );
      print("DEBUG: createMaintenanceTicket returned successfully"); // LOG

      if (mounted) {
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Issue reported successfully! ✨'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
        
        // Reset state for next time (important for main dashboard tab usage)
        // We don't await this if popping, but for IndexedStack it clears the form
        _retakeVideo();

        if (widget.onSubmitted != null) {
          print("DEBUG: Executing onSubmitted callback...");
          widget.onSubmitted!();
        } else {
          // Redirect to dashboard
          print("DEBUG: Popping context..."); // LOG
          Navigator.of(context).pop();
          print("DEBUG: Pop called."); // LOG
        }
      }
    } catch (e) {
      print("DEBUG: DATA SUBMISSION ERROR: $e"); // LOG
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to submit: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _retakeVideo() async {
    setState(() {
      _recordedVideo = null;
      _titleController.clear();
      _descriptionController.clear();
      _availabilityStart = null;
      _availabilityEnd = null;
      _isOffHours = false;
      _errorMessage = null; // Clear any previous errors
    });
    // Re-initialize camera since we disposed it
    await _initializeCamera();
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _animationController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Show review screen if video is recorded
    if (_recordedVideo != null) {
      return _buildReviewScreen();
    }
    
    // Show camera screen
    return _buildCameraScreen();
  }

  Widget _buildCameraScreen() {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,

        title: const Text('Report Issue', style: TextStyle(color: Colors.black)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10.0),
          child: Column(
            children: [
              // Camera Preview Card with Overlapping Button
              Expanded(
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  clipBehavior: Clip.none, // Allow button to overflow if needed
                  children: [
                    // Camera Preview Container
                    AnimatedBuilder(
                      animation: _pulseAnimation,
                      builder: (context, child) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 40), // Leave space for half the button
                          padding: const EdgeInsets.all(6), // Gap between borders
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: _isRecording 
                                  ? Colors.red.withOpacity(0.6) 
                                  : Colors.red.withOpacity(0.3), 
                              width: 2
                            ), // Outer Border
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
                              border: Border.all(color: Colors.red, width: 2), // Inner Border
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20), // Slightly smaller to fit inside border
                              child: Stack(
                                children: [
                                  _buildCameraPreview(),
                                  
                                  // Recording Indicator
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
                    
                    // Record Button (Overlapping)
                    Positioned(
                      bottom: 0, // Position at the very bottom of the stack
                      child: _buildRecordButton(),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 120), // Increased space for bottom navbar
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReviewScreen() {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: Colors.white, // Explicitly white to prevent black screen issues
      appBar: AppBar(
        title: const Text('Review & Submit'),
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
                    'Uploading your video...',
                    style: theme.textTheme.titleLarge?.copyWith(color: Colors.black),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'This may take a moment',
                    style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(10.0, 24.0, 10.0, 140.0), // Added bottom padding for navbar
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Removed AI Generated badge for cleaner UX
                  const SizedBox(height: 8),
                  
                  // Video Preview
                  Container(
                    height: 200,
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(Icons.play_circle_outline_rounded, color: Colors.white, size: 64),
                          SizedBox(height: 8),
                          Text(
                            'Video Preview',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Title Field
                  Text('Title', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      hintText: 'Issue title',
                      prefixIcon: Icon(Icons.title_rounded),
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Description Field
                  Text('Description', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _descriptionController,
                    decoration: const InputDecoration(
                      hintText: 'Describe the issue...',
                      prefixIcon: Icon(Icons.description_outlined),
                    ),
                    maxLines: 5,
                  ),
                  
                  const SizedBox(height: 24),

                  // AI Assigned Tag (Now Editable)
                  Text('Specialization Required', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: [
                      'Plumber',
                      'Electrician',
                      'HVAC Technician',
                      'Handyman',
                      'General',
                      'Cleaner',
                      'Security Specialist',
                      'Painter',
                      'Pest Control',
                      'Other'
                    ].contains(_aiGeneratedVendorTag) ? _aiGeneratedVendorTag : 'General',
                    decoration: InputDecoration(
                      prefixIcon: Icon(Icons.auto_awesome_rounded, size: 18, color: theme.colorScheme.primary),
                      filled: true,
                      fillColor: theme.colorScheme.primary.withOpacity(0.08),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: theme.colorScheme.primary.withOpacity(0.2)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: theme.colorScheme.primary.withOpacity(0.2)),
                      ),
                    ),
                    items: [
                      'Plumber',
                      'Electrician',
                      'HVAC Technician',
                      'Handyman',
                      'General',
                      'Cleaner',
                      'Security Specialist',
                      'Painter',
                      'Pest Control',
                      'Other'
                    ].map((tag) => DropdownMenuItem(
                      value: tag,
                      child: Text(tag),
                    )).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _aiGeneratedVendorTag = value;
                        });
                      }
                    },
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Availability Selector
                  Text('Preferred Availability Time', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () => _selectAvailabilityTime(context),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      decoration: BoxDecoration(
                        border: Border.all(color: _isOffHours ? Colors.red.shade300 : Colors.grey),
                        borderRadius: BorderRadius.circular(12),
                        color: _isOffHours ? Colors.red.shade50 : null,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.access_time_rounded, 
                                color: _isOffHours ? Colors.red : Colors.grey),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _availabilityStart != null && _availabilityEnd != null
                                      ? (_availabilityStart!.day == _availabilityEnd!.day &&
                                         _availabilityStart!.month == _availabilityEnd!.month &&
                                         _availabilityStart!.year == _availabilityEnd!.year)
                                          ? '${DateFormat('MMM d').format(_availabilityStart!)}: ${DateFormat('h:mm a').format(_availabilityStart!)} - ${DateFormat('h:mm a').format(_availabilityEnd!)}'
                                          : '${DateFormat('MMM d').format(_availabilityStart!)} ${DateFormat('h:mm a').format(_availabilityStart!)} - ${DateFormat('MMM d').format(_availabilityEnd!)} ${DateFormat('h:mm a').format(_availabilityEnd!)}'
                                      : 'Select Time Range',
                                  style: TextStyle(
                                    color: _availabilityStart != null ? Colors.black : Colors.grey[600],
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.grey),
                            ],
                          ),
                          if (_isOffHours) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(Icons.info_outline, color: Colors.red, size: 14),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    "Off-hours selected. You will be charged extra for the off hours.",
                                    style: TextStyle(
                                      color: Colors.red.shade700,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),
                  
                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _retakeVideo,
                          icon: const Icon(Icons.videocam_outlined),
                          label: const Text('Retake'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: _submitIssue,
                          icon: const Icon(Icons.send_rounded),
                          label: const Text('SUBMIT'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildCameraPreview() {
    if (_errorMessage != null) {
      return Container(
        color: Colors.grey.shade900,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.white, size: 64),
                const SizedBox(height: 16),
                Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!_isCameraInitialized || _cameraController == null) {
      return Container(
        color: Colors.grey.shade900,
        child: const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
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