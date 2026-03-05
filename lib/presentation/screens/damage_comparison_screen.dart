import 'package:flutter/material.dart';
import 'package:realty_soln/app/services/handover_analysis_service.dart';
import 'package:realty_soln/app/services/notification_service.dart';

class DamageComparisonScreen extends StatefulWidget {
  final Map<String, dynamic> propertyData;
  final String handoverReport;
  final String takeoverReport;

  const DamageComparisonScreen({
    super.key,
    required this.propertyData,
    required this.handoverReport,
    required this.takeoverReport,
  });

  @override
  State<DamageComparisonScreen> createState() => _DamageComparisonScreenState();
}

class _DamageComparisonScreenState extends State<DamageComparisonScreen> {
  final HandoverAnalysisService _analysisService = HandoverAnalysisService();
  final NotificationService _notificationService = NotificationService();
  
  bool _isLoading = false;
  String? _comparisonResult;

  @override
  void initState() {
    super.initState();
    _compareReports();
  }

  Future<void> _compareReports() async {
    setState(() => _isLoading = true);
    
    try {
      final result = await _analysisService.compareReports(
        widget.handoverReport,
        widget.takeoverReport,
      );
      setState(() {
        _comparisonResult = result;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _notifyParties() async {
    if (_comparisonResult == null) return;

    try {
      await _notificationService.notifyDamagesIdentified(
        propertyId: widget.propertyData['propertyId'],
        propertyName: widget.propertyData['name'] ?? 'Property',
        landlordId: widget.propertyData['landlordId'] ?? '',
        tenantId: widget.propertyData['tenantId'],
        damages: _comparisonResult!,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notifications sent successfully!'), backgroundColor: Colors.green),
      );
      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error sending notifications: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Damage Assessment'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: _isLoading 
        ? const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('AI is comparing reports...'),
              ],
            ),
          )
        : SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Identified Damages & Differences',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.withOpacity(0.2)),
                  ),
                  child: Text(
                    _comparisonResult ?? 'No analysis result available.',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  onPressed: _notifyParties,
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('Notify Admin, Landlord & Tenant'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel / Finish'),
                ),
              ],
            ),
          ),
    );
  }
}
