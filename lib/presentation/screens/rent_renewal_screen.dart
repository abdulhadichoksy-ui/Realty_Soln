import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/app/services/rent_renewal_service.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';

class RentRenewalScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const RentRenewalScreen({super.key, required this.userData});

  @override
  State<RentRenewalScreen> createState() => _RentRenewalScreenState();
}

class _RentRenewalScreenState extends State<RentRenewalScreen> {
  final RentRenewalService _renewalService = RentRenewalService();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isAdmin = widget.userData['role']?.toString().toLowerCase() == 'admin';

    if (isAdmin) {
      return DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Rent Renewals'),
            elevation: 0,
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Calculate Rent'),
                Tab(text: 'Set Fees'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _buildAdminRequestsView(theme, isFinalFeeStage: false),
              _buildAdminRequestsView(theme, isFinalFeeStage: true),
            ],
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Rent Renewals'),
          elevation: 0,
          bottom: const TabBar(
            tabs: [
              Tab(text: 'My Properties'),
              Tab(text: 'Admin Responses'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildPropertiesView(theme),
            _buildLandlordReviewView(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminRequestsView(ThemeData theme, {required bool isFinalFeeStage}) {
    return StreamBuilder<QuerySnapshot>(
      stream: isFinalFeeStage 
          ? _renewalService.getLandlordApprovedRequests()
          : _renewalService.getPendingRenewalRequests(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _buildEmptyState(
            theme, 
            isFinalFeeStage ? 'No Requests Ready for Fee' : 'No Pending Requests', 
            isFinalFeeStage 
                ? 'Requests approved by landlords will appear here for final fee setting'
                : 'Requests from landlords awaiting rent calculation will appear here',
            Icons.notifications_none_outlined
          );
        }

        final requests = snapshot.data!.docs;

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: requests.length,
          itemBuilder: (context, index) {
            final request = requests[index].data() as Map<String, dynamic>;
            final requestId = requests[index].id;
            return _buildRequestCard(context, requestId, request).animate().fadeIn(delay: (index * 50).ms);
          },
        );
      },
    );
  }

  Widget _buildLandlordReviewView(ThemeData theme) {
    return StreamBuilder<QuerySnapshot>(
      stream: _renewalService.getAdminApprovedRequestsForLandlord(widget.userData['uid']),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _buildEmptyState(
            theme, 
            'No Responses Yet', 
            'Admin responses to your rent increase requests will appear here',
            Icons.chat_bubble_outline
          );
        }

        final responses = snapshot.data!.docs;

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: responses.length,
          itemBuilder: (context, index) {
            final response = responses[index].data() as Map<String, dynamic>;
            final responseId = responses[index].id;
            return _buildLandlordReviewCard(context, responseId, response).animate().fadeIn(delay: (index * 50).ms);
          },
        );
      },
    );
  }

  Widget _buildLandlordReviewCard(BuildContext context, String responseId, Map<String, dynamic> response) {
    final theme = Theme.of(context);
    final adminCalculatedRent = (response['adminCalculatedRent'] ?? 0).toDouble();
    final currentRent = (response['currentRent'] ?? 0).toDouble();
    final adminNotes = response['adminNotes'] as String?;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.colorScheme.primary.withOpacity(0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Admin Multi-Stage Review",
                      style: TextStyle(color: theme.colorScheme.primary, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      response['propertyName'] ?? "Property",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  "ACTION REQUIRED",
                  style: TextStyle(color: Colors.blue.shade900, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 16),
          _buildRequestDetailRow(Icons.payments_outlined, "Current Rent", "AED ${NumberFormat('#,##0').format(currentRent)}"),
          const SizedBox(height: 8),
          _buildRequestDetailRow(Icons.calculate_outlined, "Calculated Rent", "AED ${NumberFormat('#,##0').format(adminCalculatedRent)}"),
          if (adminNotes != null && adminNotes.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Admin Notes:",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.grey),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    adminNotes,
                    style: TextStyle(fontSize: 13, color: Colors.grey[800]),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _finalizeLandlordDecision(responseId, false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text("Cancel Increase", style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _finalizeLandlordDecision(responseId, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text("Approve & Finalize", style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _finalizeLandlordDecision(String responseId, bool approve) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      await _renewalService.landlordFinalizeRentIncrease(
        noticeId: responseId,
        landlordId: widget.userData['uid'],
        approve: approve,
      );

      if (!mounted) return;
      Navigator.pop(context); // Close loading

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(approve ? 'Rent increase approved! Admin will now set the fee and notify the tenant.' : 'Rent increase request cancelled.'),
          backgroundColor: approve ? Colors.green : Colors.orange,
        ),
      );
    } catch (e) {
      if (mounted) Navigator.pop(context);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Widget _buildPropertiesView(ThemeData theme) {
    final String userRole = widget.userData['role']?.toString().toLowerCase() ?? '';
    final bool isAdmin = userRole == 'admin';
    return StreamBuilder<QuerySnapshot>(
      stream: _renewalService.getPropertiesForRenewal(isAdmin ? null : widget.userData['uid']),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _buildEmptyState(
            theme,
            'No Properties for Renewal',
            'Properties will appear here when they\'re due for renewal',
            Icons.assignment_turned_in_outlined
          );
        }

        final properties = snapshot.data!.docs;

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 24),
          itemCount: properties.length,
          itemBuilder: (context, index) {
            final property = properties[index].data() as Map<String, dynamic>;
            final propertyId = properties[index].id;

            return _buildPropertyCard(
              context: context,
              propertyId: propertyId,
              property: property,
            ).animate().fadeIn(duration: 300.ms, delay: (index * 50).ms);
          },
        );
      },
    );
  }

  Widget _buildEmptyState(ThemeData theme, String title, String subtitle, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 80,
            color: theme.colorScheme.primary.withOpacity(0.3),
          ),
          const SizedBox(height: 16),
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.textTheme.bodySmall?.color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPropertyCard({
    required BuildContext context,
    required String propertyId,
    required Map<String, dynamic> property,
  }) {
    final theme = Theme.of(context);
    final currentRent = (property['rentAmount'] ?? property['rent'] ?? 0).toDouble();
    
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        children: [
          // Title Section
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Align(
              alignment: Alignment.center,
              child: Text(
                property['name'] ?? 'Property',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1A1D1E),
                ),
              ),
            ),
          ),
          
          // Inner White Card
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    children: [
                      // Header Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${property['bedrooms'] ?? 2} BR',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1A1D1E),
                                  fontSize: 20,
                                ),
                              ),
                              Text(
                                property['area'] ?? 'Location',
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w500,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'Current Rent',
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'AED ${NumberFormat.compact().format(currentRent)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1A1D1E),
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const Divider(height: 1, color: Color(0xFFEEEEEE)),
                      const SizedBox(height: 16),
                      // Expiry Date
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.calendar_today_outlined, size: 16, color: Colors.red[700]),
                          const SizedBox(width: 8),
                          Text(
                            'Expires: ${property['leaseEndDate'] != null ? DateFormat('dd MMM yyyy').format((property['leaseEndDate'] as Timestamp).toDate()) : 'Unknown'}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.red[700],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Blue Footer / Action Section
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(24),
                      bottomRight: Radius.circular(24),
                    ),
                  ),
                  child: StreamBuilder<QuerySnapshot>(
                    stream: _renewalService.getNoticeForProperty(propertyId),
                    builder: (context, noticeSnapshot) {
                      final bool hasActiveRequest = noticeSnapshot.hasData && noticeSnapshot.data!.docs.isNotEmpty;

                      return SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: (!hasActiveRequest)
                              ? () => _requestRenewal(propertyId, property, currentRent)
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: hasActiveRequest ? Colors.grey[200] : Colors.white,
                            foregroundColor: hasActiveRequest ? Colors.grey[600] : theme.colorScheme.primary,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            hasActiveRequest
                                ? 'Review Requested'
                                : 'Request Rent Increase Review',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }



  Widget _buildRequestCard(BuildContext context, String requestId, Map<String, dynamic> request) {
    final theme = Theme.of(context);
    final String status = request['status'] ?? 'landlord_requested';
    final bool isApprovedByLandlord = status == 'landlord_approved';
    final adminCalculatedRent = request['adminCalculatedRent'];

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Property Renewal Request",
                      style: TextStyle(color: Colors.grey[500], fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      request['propertyName'] ?? "Property ID: ${(request['propertyId']?.toString() ?? 'Unknown').length >= 8 ? (request['propertyId']?.toString() ?? 'Unknown').substring(0, 8) : (request['propertyId']?.toString() ?? 'Unknown')}",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isApprovedByLandlord ? Colors.green.shade50 : Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isApprovedByLandlord ? "APPROVED BY LANDLORD" : "AWAITING CALCULATION",
                  style: TextStyle(
                    color: isApprovedByLandlord ? Colors.green.shade900 : Colors.orange.shade900, 
                    fontSize: 10, 
                    fontWeight: FontWeight.bold
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 16),
          if (request['landlordEmail'] != null)
            _buildRequestDetailRow(
              Icons.person_outline, 
              "Requested By", 
              request['landlordEmail']
            )
          else
            FutureBuilder<String?>(
              future: _renewalService.getUserEmail(request['landlordId']),
              builder: (context, snapshot) {
                final email = snapshot.data ?? 'No Email';
                return _buildRequestDetailRow(
                   Icons.person_outline, 
                   "Requested By", 
                   email
                );
              },
            ),
          const SizedBox(height: 8),
          _buildRequestDetailRow(Icons.payments_outlined, "Current Rent", "AED ${NumberFormat('#,##0').format(request['currentRent'])}"),
          if (adminCalculatedRent != null) ...[
            const SizedBox(height: 8),
            _buildRequestDetailRow(Icons.calculate_outlined, "Proposed Rent", "AED ${NumberFormat('#,##0').format(adminCalculatedRent)}"),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => isApprovedByLandlord 
                  ? _adminSetFeeDialog(requestId, request)
                  : _adminSetRentDialog(requestId, request),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(
                isApprovedByLandlord ? "Set Final Fee & Send" : "Calculate & Set Rent", 
                style: const TextStyle(fontWeight: FontWeight.bold)
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _adminSetRentDialog(String requestId, Map<String, dynamic> request) async {
    final currentRent = (request['currentRent'] ?? 0).toDouble();
    final newRentController = TextEditingController();
    final notesController = TextEditingController();

    if (!context.mounted) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set New Rent Amount'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Property: ${request['propertyName'] ?? 'Unknown'}",
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                "Landlord: ${request['landlordEmail'] ?? 'No Email'}",
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                "Current Rent: AED ${NumberFormat('#,##0').format(currentRent)}",
                style: TextStyle(color: Colors.grey[800], fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              const Text(
                'Please calculate the new rent using official government resources and enter it below:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              const Text(
                'New Rent Amount (AED)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: newRentController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  prefixText: 'AED ',
                  border: OutlineInputBorder(),
                  hintText: 'e.g., 75000',
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Notes for Landlord (Optional)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'e.g., Based on RERA calculator...',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Submit to Landlord'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final newRent = double.tryParse(newRentController.text);
      if (newRent == null || newRent <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please enter a valid rent amount'), backgroundColor: Colors.red),
          );
        }
        return;
      }
      
      try {
        await _renewalService.adminApproveRentIncrease(
          noticeId: requestId,
          adminCalculatedRent: newRent,
          adminId: widget.userData['uid'],
          adminNotes: notesController.text.trim().isEmpty ? null : notesController.text.trim(),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Rent amount sent to landlord for approval!'), backgroundColor: Colors.green),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Future<void> _adminSetFeeDialog(String requestId, Map<String, dynamic> request) async {
    final settings = await _renewalService.getRenewalSettings();
    final double defaultFee = settings['defaultFee'] ?? 1000.0;
    final feeController = TextEditingController(text: defaultFee.toStringAsFixed(0));
    final adminCalculatedRent = (request['adminCalculatedRent'] ?? 0).toDouble();

    if (!context.mounted) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set Renewal Fee'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Property: ${request['propertyName'] ?? 'Unknown'}",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              "Approved Rent: AED ${NumberFormat('#,##0').format(adminCalculatedRent)}",
              style: TextStyle(color: Colors.green[800], fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text('The landlord has approved the new rent amount. Please set the renewal fee to send the final notice to the tenant.'),
            const SizedBox(height: 16),
            const Text(
              'Renewal Fee (AED)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: feeController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                prefixText: 'AED ',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            StatefulBuilder(
              builder: (context, setState) {
                feeController.addListener(() => setState(() {}));
                final fee = double.tryParse(feeController.text) ?? 0.0;
                final vat = fee * 0.05;
                return Text(
                  'Total (inc. 5% VAT): AED ${(fee + vat).toStringAsFixed(2)}',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send to Tenant'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final fee = double.tryParse(feeController.text) ?? 1000.0;
      final vat = fee * 0.05;
      
      try {
        await _renewalService.setFeeAndSendToTenant(
          noticeId: requestId,
          renewalFee: fee,
          vatAmount: vat,
          adminId: widget.userData['uid'],
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Renewal notice successfully sent to tenant!'), backgroundColor: Colors.green),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Widget _buildRequestDetailRow(IconData icon, String label, String? value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey[600]),
        const SizedBox(width: 8),
        Text(
          "$label: ",
          style: TextStyle(color: Colors.grey[600], fontSize: 13),
        ),
        Text(
          value ?? 'N/A',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: Color(0xFF1A1D1E),
          ),
        ),
      ],
    );
  }

  Future<void> _requestRenewal(
    String propertyId,
    Map<String, dynamic> property,
    double currentRent,
  ) async {
    String tenantId = property['tenantId'] ?? '';
    
    if (tenantId.isEmpty) {
      final String? assignedTenantId = await _showAssignTenantDialog(propertyId);
      if (assignedTenantId == null) return;
      tenantId = assignedTenantId;
    }

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      await _renewalService.requestRenewal(
        propertyId: propertyId,
        tenantId: tenantId,
        landlordId: widget.userData['uid'],
        currentRent: currentRent,
        propertyName: property['name'],
        landlordName: widget.userData['fullName'],
        landlordEmail: widget.userData['email'],
      );

      if (!mounted) return;
      Navigator.pop(context); // Close loading

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rent increase request sent to Admin for review!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (mounted) Navigator.pop(context);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }



  Future<String?> _showAssignTenantDialog(String propertyId) async {
    final TextEditingController emailController = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Assign Tenant'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('This property does not have a tenant assigned. Please enter the tenant\'s email to proceed.'),
            const SizedBox(height: 16),
            TextField(
              controller: emailController,
              decoration: const InputDecoration(
                labelText: 'Tenant Email',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.email_outlined),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final email = emailController.text.trim();
              if (email.isEmpty) return;

              // Show local loading (simple) - ideally handle better
              
              final user = await FirestoreService().getUserByEmail(email);
              if (user != null) {
                // Assign tenant
                await FirestoreService().assignTenantToProperty(
                  propertyId: propertyId, 
                  tenantId: user['uid']
                );
                
                if (context.mounted) {
                   Navigator.pop(context, user['uid']);
                }
              } else {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('User not found with this email')),
                  );
                }
              }
            },
            child: const Text('Assign & Continue'),
          ),
        ],
      ),
    );
  }
}
