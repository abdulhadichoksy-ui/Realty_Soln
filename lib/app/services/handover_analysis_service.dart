import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// Service for AI-powered Property Handover and Takeover analysis
class HandoverAnalysisService {
  static const String _apiKey = 'AIzaSyC_o6egwrkUPgJwtM_7xWdhYxttJxXS_fQ';
  static const String _baseUrl = 'https://generativelanguage.googleapis.com/v1beta';

  /// Analyze a handover or takeover video
  Future<Map<String, String>> analyzePropertyVideo(File videoFile, bool isHandover) async {
    debugPrint('=== Starting Handover/Takeover video analysis ===');
    
    try {
      // Step 1: Upload to Firebase Storage
      final videoUrl = await _uploadToFirebaseStorage(videoFile);
      
      // Step 2: Call Gemini API
      final response = await _callGeminiAPI(videoUrl, isHandover);
      
      // Step 3: Extract text
      final text = _extractTextFromResponse(response);
      
      return {
        'reportText': text,
        'videoUrl': videoUrl,
      };
      
    } catch (e) {
      debugPrint('✗ Handover Analysis ERROR: $e');
      rethrow;
    }
  }

  /// Compare two reports to identify damages
  Future<String> compareReports(String handoverReport, String takeoverReport) async {
    final endpoint = '$_baseUrl/models/gemini-2.0-flash-exp:generateContent?key=$_apiKey';
    final url = Uri.parse(endpoint);

    final requestBody = {
      'contents': [
        {
          'parts': [
            {
              'text': '''You are a property inspector. Compare these two reports for the same property.
Report 1 (Handover - start of tenancy):
$handoverReport

Report 2 (Takeover - end of tenancy):
$takeoverReport

Identify specific damages or deteriorations caused by the tenant. Ignore normal wear and tear. 
List the findings clearly as:
DAMAGES IDENTIFIED:
1. [Area]: [Damage Description]
...

If no significant damages are found, state "No significant damages identified." '''
            }
          ]
        }
      ],
      'generationConfig': {
        'temperature': 0.1,
        'maxOutputTokens': 2048,
      }
    };

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(requestBody),
    );

    if (response.statusCode == 200) {
      final jsonResponse = jsonDecode(response.body);
      return _extractTextFromResponse(jsonResponse);
    } else {
      throw Exception('Gemini API comparison error: ${response.body}');
    }
  }

  Future<String> _uploadToFirebaseStorage(File videoFile) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = 'handover_video_$timestamp.mp4';
    
    final ref = FirebaseStorage.instance
        .ref()
        .child('handover_videos')
        .child(fileName);
    
    final uploadTask = ref.putFile(
      videoFile,
      SettableMetadata(contentType: 'video/mp4'),
    );
    
    final snapshot = await uploadTask;
    return await snapshot.ref.getDownloadURL();
  }

  Future<Map<String, dynamic>> _callGeminiAPI(String videoUrl, bool isHandover) async {
    final endpoint = '$_baseUrl/models/gemini-2.0-flash-exp:generateContent?key=$_apiKey';
    final url = Uri.parse(endpoint);
    
    final type = isHandover ? 'Handover' : 'Takeover';

    final requestBody = {
      'contents': [
        {
          'parts': [
            {
              'text': '''You are a property inspection expert. This is a $type video of a property.
Analyze the video and provide a comprehensive condition report.
List every area visible (e.g., Walls, Flooring, AC, Kitchen Cabinets, Bathroom fixtures, etc.) and describe their current condition (e.g., "Excellent", "Minor scratches", "Paint peeling").

Format your response as a detailed list. Be specific about any visible issues. '''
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
        'maxOutputTokens': 2048,
      }
    };

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(requestBody),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Gemini API error: ${response.body}');
    }
  }

  Future<List<int>> _downloadVideoBytes(String videoUrl) async {
    final response = await http.get(Uri.parse(videoUrl));
    return response.bodyBytes;
  }

  String _extractTextFromResponse(Map<String, dynamic> response) {
    try {
      final text = response['candidates'][0]['content']['parts'][0]['text'] as String;
      return text;
    } catch (e) {
      throw Exception('Failed to extract text from AI response: $e');
    }
  }
}
