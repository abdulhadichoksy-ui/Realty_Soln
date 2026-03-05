import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// Service for AI-powered video analysis using Google Gemini API
/// Analyzes maintenance videos to generate titles, descriptions, and categories
class AIVideoAnalysisService {
  static const String _apiKey = 'AIzaSyC_o6egwrkUPgJwtM_7xWdhYxttJxXS_fQ';
  static const String _baseUrl = 'https://generativelanguage.googleapis.com/v1beta';
  
  /// Analyze a video file - REAL AI ONLY, NO MOCK
  Future<Map<String, String>> analyzeVideo(File videoFile) async {
    debugPrint('=== Starting REAL AI video analysis ===');
    
    try {
      // Step 1: Upload to Firebase Storage with timeout
      debugPrint('Step 1: Uploading video to Firebase Storage...');
      final videoUrl = await _uploadToFirebaseStorage(videoFile)
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              throw Exception('Video upload timed out. Please check your internet connection.');
            },
          );
      debugPrint('✓ Video uploaded successfully: ${videoUrl.substring(0, 50)}...');
      
      // Step 2: Call Gemini API
      debugPrint('Step 2: Calling Gemini AI for video analysis...');
      final response = await _callGeminiAPI(videoUrl)
          .timeout(
            const Duration(seconds: 45),
            onTimeout: () {
              throw Exception('AI analysis timed out. Please try again.');
            },
          );
      debugPrint('✓ Gemini AI responded successfully');
      
      // Step 3: Parse results
      final result = _parseGeminiResponse(response);
      debugPrint('✓ Analysis complete: ${result['title']}');
      return result;
      
    } catch (e) {
      debugPrint('✗ AI Analysis ERROR: $e');
      // Re-throw the error to show user what went wrong
      rethrow;
    }
  }
  
  /// Upload video to Firebase Storage
  Future<String> _uploadToFirebaseStorage(File videoFile) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = 'maintenance_video_$timestamp.mp4';
    
    debugPrint('  Uploading: $fileName');
    debugPrint('  File size: ${await videoFile.length()} bytes');
    
    final ref = FirebaseStorage.instance
        .ref()
        .child('ai_temp_videos')
        .child(fileName);
    
    // Upload with progress tracking
    final uploadTask = ref.putFile(
      videoFile,
      SettableMetadata(
        contentType: 'video/mp4',
        customMetadata: {'uploadedAt': DateTime.now().toIso8601String()},
      ),
    );
    
    // Track upload progress
    uploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
      final progress = (snapshot.bytesTransferred / snapshot.totalBytes) * 100;
      debugPrint('  Upload progress: ${progress.toStringAsFixed(1)}%');
    });
    
    // Wait for upload to complete
    final snapshot = await uploadTask;
    debugPrint('  Upload state: ${snapshot.state}');
    
    if (snapshot.state != TaskState.success) {
      throw Exception('Upload failed with state: ${snapshot.state}');
    }
    
    // Get download URL
    final downloadUrl = await snapshot.ref.getDownloadURL();
    return downloadUrl;
  }
  
  /// Download video content as bytes for inline_data
  Future<List<int>> _downloadVideoBytes(String videoUrl) async {
    debugPrint('  Downloading video for inline encoding...');
    final response = await http.get(Uri.parse(videoUrl));
    if (response.statusCode == 200) {
      debugPrint('  Video downloaded: ${response.bodyBytes.length} bytes');
      return response.bodyBytes;
    } else {
      throw Exception('Failed to download video: ${response.statusCode}');
    }
  }
  
  /// Call Gemini API for real AI video analysis
  Future<Map<String, dynamic>> _callGeminiAPI(String videoUrl) async {
    // Use Gemini Flash Latest - The most stable endpoint for high-speed analysis
    final endpoint = '$_baseUrl/models/gemini-flash-latest:generateContent?key=$_apiKey';
    final url = Uri.parse(endpoint);
    
    debugPrint('  Model: Gemini Flash Latest');
    debugPrint('  Video URL: ${videoUrl.substring(0, 50)}...');
    
    final requestBody = {
      'contents': [
        {
          'parts': [
            {
              'text': '''You are a property maintenance expert analyzing a video of a maintenance issue.

Carefully examine the video and provide:
1. TITLE: A specific, professional title (max 50 chars) describing the exact issue you see
2. DESCRIPTION: A detailed 2-3 sentence description of what you observe, including severity and location if visible
3. CATEGORY: Select the most appropriate category from: Plumbing, Electrical, AC, Heating, Appliances, Structural, Painting, Pest Control, Handyman, Other
4. VENDOR_TAG: Select the most appropriate professional tag ONLY from: Plumber, Electrician, HVAC Technician, Handyman, General, Cleaner, Security Specialist, Painter, Pest Control

Format your response EXACTLY like this:
TITLE: [specific issue title]
DESCRIPTION: [detailed professional description]
CATEGORY: [single category name]
VENDOR_TAG: [single vendor tag name]

IMPORTANT: If the video does not clearly show a maintenance issue (e.g., it shows a computer screen, a person, or is unclear), DO NOT REFUSE. Instead, provide a best-guess interpretation or a generic maintenance report based on any visible objects. For example, if you see a computer, report an "Electrical" issue with "Computer/Equipment Malfunction" and tag "Electrician". ALWAYS return the structured format above.'''
            },
            {
              'inline_data': {
                'mime_type': 'video/mp4',
                'data': base64Encode(await _downloadVideoBytes(videoUrl)),
              }
            }
          ]
        }
      ],
      'generationConfig': {
        'temperature': 0.2,
        'topK': 40,
        'topP': 0.95,
        'maxOutputTokens': 1024,
      },
      'safetySettings': [
        {
          'category': 'HARM_CATEGORY_HARASSMENT',
          'threshold': 'BLOCK_NONE'
        },
        {
          'category': 'HARM_CATEGORY_HATE_SPEECH',
          'threshold': 'BLOCK_NONE'
        },
      ]
    };
    
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode(requestBody),
    );
    
    debugPrint('  Response status: ${response.statusCode}');
    
    if (response.statusCode == 200) {
      final jsonResponse = jsonDecode(response.body);
      debugPrint('  FULL API RESPONSE: $jsonResponse'); // Debug full response
      return jsonResponse;
    } else {
      debugPrint('  Error body: ${response.body}');
      throw Exception('Gemini API error (${response.statusCode}): ${response.body}');
    }
  }
  
  /// Parse Gemini API response
  Map<String, String> _parseGeminiResponse(Map<String, dynamic> response) {
    try {
      final candidates = response['candidates'] as List?;
      if (candidates == null || candidates.isEmpty) {
        // Check if there's a prompt feedback blocking it
        if (response['promptFeedback'] != null) {
          debugPrint('  Prompt Feedback: ${response['promptFeedback']}');
        }
        throw Exception('No candidates in response - content might be blocked');
      }
      
      final content = candidates[0]['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List?;
      
      if (parts == null || parts.isEmpty) {
        debugPrint('  Candidate data: ${candidates[0]}');
        throw Exception('No parts in candidate content');
      }
      
      final text = parts[0]['text'] as String?;
      
      if (text == null || text.isEmpty) {
        debugPrint('  Part data: ${parts[0]}');
        throw Exception('Empty text in response part');
      }
      
      debugPrint('  AI Response:\n$text');
      
      // Parse structured response
      // Check for refusal or non-compliant response
      if (text.toLowerCase().contains('unable to assist') || 
          text.toLowerCase().contains('not related to') ||
          text.toLowerCase().contains('cannot assist')) {
         debugPrint('  AI refused to analyze. Using fallback.');
         return {
           'title': 'Maintenance Issue Detected',
           'description': 'The AI could not specifically identify the issue but a video report was submitted. Please review the video for details. (AI Refusal: $text)',
           'category': 'Other',
           'vendorTag': 'General',
         };
      }

      // Parse structured response
      final titleMatch = RegExp(r'TITLE:\s*(.+?)(?=\n|DESCRIPTION:|$)', multiLine: true).firstMatch(text);
      final descMatch = RegExp(r'DESCRIPTION:\s*(.+?)(?=\nCATEGORY:|$)', multiLine: true, dotAll: true).firstMatch(text);
      final catMatch = RegExp(r'CATEGORY:\s*(.+?)(?=\n|VENDOR_TAG:|$)', multiLine: true).firstMatch(text);
      final tagMatch = RegExp(r'VENDOR_TAG:\s*(.+?)(?=\n|$)', multiLine: true).firstMatch(text);
      
      final title = titleMatch?.group(1)?.trim();
      final description = descMatch?.group(1)?.trim();
      final category = catMatch?.group(1)?.trim();
      final vendorTag = tagMatch?.group(1)?.trim();
      
      if (title == null || description == null || category == null || vendorTag == null) {
        debugPrint('  Could not parse structured response. Using raw text as description.');
        return {
          'title': 'Video Report',
          'description': text.replaceAll(RegExp(r'TITLE:|DESCRIPTION:|CATEGORY:|VENDOR_TAG:'), '').trim(),
          'category': 'Other',
          'vendorTag': 'General',
        };
      }
      
      return {
        'title': title,
        'description': description,
        'category': category,
        'vendorTag': vendorTag,
      };
    } catch (e) {
      debugPrint('  Parse error: $e');
      throw Exception('Failed to parse AI response: $e');
    }
  }
}
