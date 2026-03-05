import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:realty_soln/app/services/logging_service.dart';
import 'package:realty_soln/presentation/screens/add_property_screen.dart';
import 'package:realty_soln/presentation/screens/handover_upload_screen.dart';
import 'package:realty_soln/presentation/screens/damage_comparison_screen.dart';
import 'package:realty_soln/presentation/screens/tenant_linking_request_screen.dart';
import 'package:realty_soln/presentation/widgets/rating_dialog.dart';
import 'package:realty_soln/app/services/rating_service.dart';
import 'package:realty_soln/data/models/rating_model.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PropertyDetailScreen extends StatefulWidget {
  final Map<String, dynamic> propertyData;

  const PropertyDetailScreen({super.key, required this.propertyData});

  @override
  State<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends State<PropertyDetailScreen> {
  late Map<String, dynamic> propertyData;

  @override
  void initState() {
    super.initState();
    propertyData = widget.propertyData;
  }

  void _showDeleteConfirmationDialog(BuildContext context) {
    final FirestoreService firestoreService = FirestoreService();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Confirm Deletion'),
        content: const Text('Are you sure you want to delete this property? This action cannot be undone.'),
        actions: [
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
            onPressed: () async {
              try {
                await firestoreService.deleteProperty(propertyId: propertyData['propertyId']);
                // Pop twice: once for the dialog, once to go back from the detail screen
                if (context.mounted) {
                  Navigator.of(dialogContext).pop();
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Property deleted successfully.'), backgroundColor: Colors.green),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  Navigator.of(dialogContext).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to delete property: $e'), backgroundColor: Colors.red),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _linkTenantToProperty(BuildContext context) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TenantLinkingRequestScreen(
          propertyId: propertyData['propertyId'] ?? '',
          landlordId: propertyData['landlordId'] ?? '',
          propertyName: propertyData['name'] ?? 'Property',
        ),
      ),
    );

    if (result == true) {
      // Refresh data if needed, or rely on Stream param
       if (mounted) {
         setState(() {
           // Optimistic update or fetch new data if not using stream for this specific field
           // propertyData['tenancyStatus'] = 'pending'; 
         });
       }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final String propertyName = propertyData['name'] ?? 'Property Name';
    final String propertyId = propertyData['propertyId'] ?? 'ID123456';
    final String location = propertyData['address'] ?? 'Location';
    final String type = propertyData['type'] ?? 'Type';
    final String unitNumber = propertyData['unitNumber']?.toString() ?? 'N/A';

    return Scaffold(
      backgroundColor: Colors.white, // White Page Background
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildHeaderButton(context, Icons.close, () => Navigator.pop(context)),
                  Text(
                    'Property Details',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1A1D1E),
                    ),
                  ),
                  _buildHeaderButton(context, Icons.edit_rounded, () {
                    final String landlordId = propertyData['landlordId'] ?? '';
                     if (landlordId.isEmpty) {
                       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Cannot edit: Landlord ID missing")));
                       return;
                     }

                     Navigator.push(
                       context,
                       MaterialPageRoute(
                         builder: (context) => AddPropertyScreen(
                           landlordId: landlordId,
                           propertyId: propertyId,
                           initialData: propertyData,
                         ),
                       ),
                     ).then((_) {
                        // Refresh logic might be needed if this screen doesn't listen to streams directly.
                        if (mounted) setState(() {});
                     });
                  }),
                ],
              ),
            ),
            
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(10.0),
                child: Column(
                  children: [
                    // Main Ticket Card
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6), // Grey Card Background
                        borderRadius: BorderRadius.circular(32),
                      ),
                      child: Column(
                        children: [
                          // Top Section (Grey)
                          Container(
                            decoration: const BoxDecoration(
                              color: Color(0xFFF3F4F6), // Match card background
                              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                            ),
                            padding: const EdgeInsets.all(24.0),
                            child: Column(
                              children: [
                                // Top Row: Name and ID
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      propertyName,
                                      style: TextStyle(
                                        color: theme.colorScheme.primary, // Blue Text
                                        fontSize: 24,
                                        fontWeight: FontWeight.bold,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                    Text(
                                      'ID ${propertyId.length >= 8 ? propertyId.substring(0, 8).toUpperCase() : propertyId.toUpperCase()}',
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 40),
                                
                                // Route Section (Location -> Type)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      flex: 2,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            location.split(',').first.toUpperCase(), // City
                                            style: const TextStyle(
                                              fontSize: 20, // Reduced from 24
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF1A1D1E),
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Location',
                                            style: TextStyle(
                                              color: Colors.grey[600],
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    
                                    Expanded(
                                      flex: 3, // Give more space to the line
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 10.0),
                                        child: Row(
                                          children: [
                                            Expanded(child: _buildDashedLine()),
                                            Container(
                                              padding: const EdgeInsets.all(8),
                                              decoration: BoxDecoration(
                                                color: theme.colorScheme.primary, // Blue Circle
                                                shape: BoxShape.circle,
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: theme.colorScheme.primary.withOpacity(0.3),
                                                    blurRadius: 8,
                                                    offset: const Offset(0, 4),
                                                  ),
                                                ],
                                              ),
                                              child: const Icon(Icons.home_filled, color: Colors.white, size: 20),
                                            ),
                                            Expanded(child: _buildDashedLine()),
                                          ],
                                        ),
                                      ),
                                    ),
                                    
                                    Expanded(
                                      flex: 2,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            type.length >= 3 ? type.substring(0, 3).toUpperCase() : type.toUpperCase(), // Short code
                                            style: const TextStyle(
                                              fontSize: 20, // Reduced from 24
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF1A1D1E),
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            type,
                                            style: TextStyle(
                                              color: Colors.grey[600],
                                              fontSize: 12,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                
                                const SizedBox(height: 40),
                                
                              // Lower Details Row
                                Container(
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      top: BorderSide(color: Colors.black12),
                                      bottom: BorderSide(color: Colors.black12),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      _buildInfoColumn('Unit Number', unitNumber),
                                      _buildInfoColumn(
                                        'Status', 
                                        propertyData['tenantId'] != null ? 'Occupied' : 'Vacant'
                                      ),
                                      _buildInfoColumn(
                                        'Lease Ends', 
                                        propertyData['leaseEndDate'] != null && propertyData['leaseEndDate'] is Timestamp
                                            ? DateFormat('dd MMM yyyy').format((propertyData['leaseEndDate'] as Timestamp).toDate())
                                            : 'N/A'
                                      ),
                                    ],
                                  ),
                                ),
                                
                              ],
                            ),
                          ),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(24),
                                topRight: Radius.circular(24),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    propertyId,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF1A1D1E),
                                      letterSpacing: 1.0,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                GestureDetector(
                                  onTap: () {
                                    Clipboard.setData(ClipboardData(text: propertyId));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Property ID copied to clipboard'),
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.grey[100],
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.copy_rounded,
                                      size: 20,
                                      color: Color(0xFF1A1D1E),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          
                          // Footer Section (Blue) or Link Tenant Action
                          if (propertyData['tenantId'] == null)
                            if (propertyData['tenancyStatus'] == 'pending')
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.orange.shade300,
                                  borderRadius: const BorderRadius.only(
                                    bottomLeft: Radius.circular(32),
                                    bottomRight: Radius.circular(32),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.hourglass_top, color: Colors.white),
                                    SizedBox(width: 8),
                                    Text('Pending Tenant Approval', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              )
                            else
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFF60A5FA), // Light Blue
                                borderRadius: const BorderRadius.only(
                                  bottomLeft: Radius.circular(32),
                                  bottomRight: Radius.circular(32),
                                ),
                              ),
                              child: ElevatedButton.icon(
                                onPressed: () => _linkTenantToProperty(context),
                                icon: const Icon(Icons.link, color: Colors.blue),
                                label: const Text('Link Tenant', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                ),
                              ),
                            )
                          else
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                              decoration: BoxDecoration(
                                color: const Color(0xFF60A5FA), // Light Blue
                                borderRadius: const BorderRadius.only(
                                  bottomLeft: Radius.circular(32),
                                  bottomRight: Radius.circular(32),
                                ),
                              ),
                              child: propertyData['tenantId'] != null 
                                ? StreamBuilder<DocumentSnapshot>(
                                    stream: FirebaseFirestore.instance.collection('users').doc(propertyData['tenantId']).snapshots(),
                                    builder: (context, snapshot) {
                                      String rating = '-';
                                      if (snapshot.hasData && snapshot.data!.exists) {
                                        final data = snapshot.data!.data() as Map<String, dynamic>;
                                        final double r = (data['rating'] ?? 0.0).toDouble();
                                        rating = r > 0 ? r.toStringAsFixed(1) : 'New';
                                      }
                                      return Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                        children: [
                                          _buildFooterStat('Tenant', 'Active'),
                                          Container(width: 1, height: 40, color: Colors.black12),
                                          _buildFooterStat('Rating', rating),
                                          Container(width: 1, height: 40, color: Colors.black12),
                                          _buildFooterStat('Income', '\$${propertyData['rentAmount'] ?? 0}'),
                                        ],
                                      );
                                    }
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                    children: [
                                      _buildFooterStat('Tenants', '0'),
                                      Container(width: 1, height: 40, color: Colors.black12),
                                      _buildFooterStat('Tickets', '0'),
                                      Container(width: 1, height: 40, color: Colors.black12),
                                      _buildFooterStat('Income', '\$${propertyData['rentAmount'] ?? 0}'),
                                    ],
                                  ),
                            ),
                        ],
                      ),
                    ),
                    

                    const SizedBox(height: 24),

                    // Condition Audit Section
                    _buildConditionAuditSection(context, theme),
                    
                    const SizedBox(height: 32),
                    
                    // Save Button (Black)
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () => _showDeleteConfirmationDialog(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.black,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),
                        child: const Text(
                          'Delete Property',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderButton(BuildContext context, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: const BoxDecoration(
          color: Color(0xFFF3F4F6), // Grey Button Background
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: const Color(0xFF1A1D1E), size: 20),
      ),
    );
  }

  Widget _buildDashedLine() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.constrainWidth();
        const dashWidth = 4.0;
        final dashHeight = 1.0;
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          children: List.generate(dashCount, (_) {
            return SizedBox(
              width: dashWidth,
              height: dashHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.grey[300]),
              ),
            );
          }),
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
        );
      },
    );
  }

  Widget _buildInfoColumn(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[500],
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF1A1D1E),
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildFooterStat(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.black.withOpacity(0.6),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildConditionAuditSection(BuildContext context, ThemeData theme) {
    final FirestoreService firestoreService = FirestoreService();
    final String propertyId = propertyData['propertyId'] ?? '';
    final landlordId = propertyData['landlordId'] ?? '';

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Condition Audit',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A1D1E),
                ),
              ),
              Icon(Icons.assignment_turned_in_outlined, color: theme.colorScheme.primary),
            ],
          ),
          const SizedBox(height: 16),
          
          FutureBuilder<Map<String, dynamic>?>(
            future: firestoreService.getLatestConditionAudit(propertyId, 'handover'),
            builder: (context, handoverSnapshot) {
              return FutureBuilder<Map<String, dynamic>?>(
                future: firestoreService.getLatestConditionAudit(propertyId, 'takeover'),
                builder: (context, takeoverSnapshot) {
                  final hasHandover = handoverSnapshot.hasData && handoverSnapshot.data != null;
                  final hasTakeover = takeoverSnapshot.hasData && takeoverSnapshot.data != null;
                  final handoverData = handoverSnapshot.data;
                  final takeoverData = takeoverSnapshot.data;

                  return Column(
                    children: [
                      _buildAuditItem(
                        context,
                        'Handover Sheet',
                        hasHandover ? 'Completed' : 'Missing',
                        hasHandover ? Colors.green : Colors.orange,
                        () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => HandoverUploadScreen(
                                propertyId: propertyId,
                                propertyName: propertyData['name'] ?? 'Property',
                                landlordId: landlordId,
                                isHandover: true,
                                initialAuditData: handoverData,
                              ),
                            ),
                          ).then((_) {
                            if (mounted) setState(() {});
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      _buildAuditItem(
                        context,
                        'Takeover Sheet',
                        hasTakeover ? 'Completed' : 'Missing',
                        hasTakeover ? Colors.green : Colors.orange,
                        () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => HandoverUploadScreen(
                                propertyId: propertyId,
                                propertyName: propertyData['name'] ?? 'Property',
                                landlordId: landlordId,
                                isHandover: false,
                                initialAuditData: takeoverData,
                              ),
                            ),
                          ).then((_) {
                            if (mounted) setState(() {});
                          });
                        },
                      ),
                      
                      if (hasHandover && hasTakeover) ...[
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: () {
                             Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DamageComparisonScreen(
                                  propertyData: propertyData,
                                  handoverReport: handoverData!['reportText'],
                                  takeoverReport: takeoverData!['reportText'],
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.compare_arrows),
                          label: const Text('Compare & Notify Damages'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            minimumSize: const Size(double.infinity, 48),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAuditItem(BuildContext context, String label, String status, Color statusColor, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
              ],
            ),
          ],
        ),
      ),
    );
  }

}