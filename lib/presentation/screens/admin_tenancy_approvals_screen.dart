import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class AdminTenancyApprovalsScreen extends StatefulWidget {
  const AdminTenancyApprovalsScreen({super.key});

  @override
  State<AdminTenancyApprovalsScreen> createState() => _AdminTenancyApprovalsScreenState();
}

class _AdminTenancyApprovalsScreenState extends State<AdminTenancyApprovalsScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  late Stream<QuerySnapshot> _requestsStream;

  @override
  void initState() {
    super.initState();
    _requestsStream = _firestoreService.getPendingTenancyRequests();
  }

  Future<void> _launchUrl(String url) async {
    final Uri uri = Uri.parse(url);
    if (!await launchUrl(uri)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not launch $url')),
        );
      }
    }
  }

  Future<void> _approveRequest(String propertyId, String tenantId) async {
    try {
      await _firestoreService.approveTenantLink(propertyId: propertyId, tenantId: tenantId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tenancy approved successfully'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error approving tenancy: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _rejectRequest(String propertyId) async {
    try {
      await _firestoreService.rejectTenantLink(propertyId: propertyId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tenancy request rejected'), backgroundColor: Colors.orange),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error rejecting tenancy: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tenancy Approvals'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _requestsStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('No pending approvals', style: TextStyle(fontSize: 18, color: Colors.grey)),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: snapshot.data!.docs.length,
            separatorBuilder: (context, index) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              final doc = snapshot.data!.docs[index];
              final data = doc.data() as Map<String, dynamic>;
              final propertyId = doc.id;
              final pendingTenantId = data['pendingTenantId'];
              final contractUrl = data['tenancyContractUrl'];
              final requestedAt = data['tenancyRequestedAt'] as Timestamp?;

              return _TenantRequestCard(
                propertyId: propertyId,
                data: data,
                onApprove: _approveRequest,
                onReject: _rejectRequest,
              );
            },
          );
        },
      ),
    );
  }
}

class _TenantRequestCard extends StatefulWidget {
  final String propertyId;
  final Map<String, dynamic> data;
  final Function(String, String) onApprove;
  final Function(String) onReject;

  const _TenantRequestCard({
    required this.propertyId,
    required this.data,
    required this.onApprove,
    required this.onReject,
  });

  @override
  State<_TenantRequestCard> createState() => _TenantRequestCardState();
}

class _TenantRequestCardState extends State<_TenantRequestCard> {
  late Future<DocumentSnapshot> _tenantFuture;

  @override
  void initState() {
    super.initState();
    final pendingTenantId = widget.data['pendingTenantId'];
    if (pendingTenantId != null) {
      _tenantFuture = FirebaseFirestore.instance.collection('users').doc(pendingTenantId.toString()).get();
    } else {
      _tenantFuture = Future.error('No tenant ID provided');
    }
  }

  Future<void> _launchUrl(String? url) async {
    if (url == null || url.isEmpty || url.toLowerCase() == 'null') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid URL: URL is empty or null')),
        );
      }
      return;
    }

    try {
      final Uri uri = Uri.parse(url);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not launch $url')),
          );
        }
      }
    } catch (e) {
      print('Error launching URL: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text('Error launching URL: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
      final data = widget.data;
      final propertyId = widget.propertyId;
      final pendingTenantId = data['pendingTenantId']?.toString();
      final contractUrl = data['tenancyContractUrl']?.toString();
      final requestedAt = data['tenancyRequestedAt'] as Timestamp?;

      return Container(
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          children: [
            // Header Section
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.apartment_rounded, color: Colors.blue, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data['name']?.toString() ?? 'Unknown Property',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A1D1E),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Unit ${data['unitNumber']?.toString() ?? '-'} • ${data['city']?.toString() ?? '-'}',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Text(
                      'Pending',
                      style: TextStyle(
                        color: Colors.orange.shade800,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1, thickness: 1, color: Color(0xFFF3F4F6)),

            // Tenant & Contract Info
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'PROPOSED TENANT',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (pendingTenantId != null && pendingTenantId.isNotEmpty)
                    FutureBuilder<DocumentSnapshot>(
                      future: _tenantFuture,
                      builder: (context, tenantSnapshot) {
                        if (tenantSnapshot.hasError) return const Text('Error loading tenant');
                        if (!tenantSnapshot.hasData) {
                          return Row(
                            children: [
                              Container(
                                width: 40, height: 40,
                                decoration: BoxDecoration(color: Colors.grey.shade200, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 12),
                              Container(width: 100, height: 16, color: Colors.grey.shade200),
                            ],
                          );
                        }
                        final tenantData = tenantSnapshot.data!.data() as Map<String, dynamic>?;
                        
                        return Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: const Color(0xFF1A1D1E),
                              child: Text(
                                (tenantData?['fullName']?.toString() ?? 'U')[0].toUpperCase(),
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tenantData?['fullName']?.toString() ?? 'Unknown',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Color(0xFF1A1D1E),
                                    ),
                                  ),
                                  Text(
                                    tenantData?['email']?.toString() ?? 'No email',
                                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    )
                  else
                     const Text('Error: No Tenant Linked', style: TextStyle(color: Colors.red)),

                  const SizedBox(height: 20),

                  // Contract Link
                  InkWell(
                    onTap: (contractUrl != null && contractUrl.isNotEmpty) 
                        ? () => _launchUrl(contractUrl) 
                        : null,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF9FAFB),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: const Icon(Icons.description_outlined, color: Color(0xFF1A1D1E), size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Tenancy Contract',
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                ),
                                if (requestedAt != null)
                                  Text(
                                    'Shared on ${DateFormat('MMM dd, yyyy').format(requestedAt.toDate())}',
                                    style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                                  ),
                              ],
                            ),
                          ),
                          const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Action Buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => widget.onReject(propertyId),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('REJECT', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: (pendingTenantId != null && pendingTenantId.isNotEmpty)
                          ? () => widget.onApprove(propertyId, pendingTenantId) 
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1A1D1E),
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.grey.shade300,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      child: const Text('APPROVE', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
  }
}
