import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:realty_soln/presentation/screens/tenant_ticket_detail_screen.dart';

class PendingTicketsScreen extends StatefulWidget {
  const PendingTicketsScreen({super.key});

  @override
  State<PendingTicketsScreen> createState() => _PendingTicketsScreenState();
}

class _PendingTicketsScreenState extends State<PendingTicketsScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  Future<void> _cancelTicket(String ticketId, String title) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Cancel Ticket"),
        content: Text("Are you sure you want to cancel '$title'?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("No"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text("Yes, Cancel"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _firestoreService.deleteTicket(ticketId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Ticket cancelled successfully!'), backgroundColor: Colors.green),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error cancelling ticket: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Pending Tickets")),
        body: const Center(child: Text("Please log in to view pending tickets.")),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("Pending Tickets"),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold),
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestoreService.getPendingTicketsForTenant(user.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                   Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.check_circle_outline, size: 64, color: Colors.grey.shade300),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    "No pending tickets",
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "All your tickets have been reviewed!",
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
                  ),
                ],
              ),
            );
          }

          final tickets = snapshot.data!.docs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            // Filter out tickets that are actionable (they appear on dashboard for Tenant to Pay)
            // We want to SHOW all pending tickets here, even if they are high value (Landlord's job).
            // Just ensure they don't look actionable.
            return data['hasActionableBid'] != true;
          }).toList();
          
          if (tickets.isEmpty) {
             return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                   Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.check_circle_outline, size: 64, color: Colors.grey.shade300),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    "No pending tickets",
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "All your tickets have been reviewed!",
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
                  ),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 12),
            itemCount: tickets.length,
            separatorBuilder: (context, index) => const SizedBox(height: 24),
            itemBuilder: (context, index) {
              final ticket = tickets[index];
              final data = ticket.data() as Map<String, dynamic>;
              data['ticketId'] ??= ticket.id;
              return _buildTicketCard(theme, data);
            },
          );
        },
      ),
    );
  }

  Widget _buildTicketCard(ThemeData theme, Map<String, dynamic> data) {
    final createdAt = data['createdAt']?.toDate();
    final dateStr = createdAt != null ? DateFormat('dd/MM/yyyy').format(createdAt) : 'N/A';
    final timeStr = createdAt != null ? DateFormat('HH:mm').format(createdAt) : 'N/A';
    final ticketIdStr = data['ticketId']?.toString() ?? 'N/A';
    final ticketIdShort = ticketIdStr.length >= 8 ? ticketIdStr.substring(0, 8) : ticketIdStr;

    return StreamBuilder<QuerySnapshot>(
      stream: FirestoreService().getBidsForTicket(data['ticketId']),
      builder: (context, snapshot) {
        bool allHighBids = false;
        bool actionRequired = false;

        if (snapshot.hasData) {
          final bids = snapshot.data!.docs;
          if (bids.isNotEmpty) {
            // Check if ALL bids are >= 500. If so, hide this ticket from Tenant pending UI.
            allHighBids = bids.every((doc) {
              final b = doc.data() as Map<String, dynamic>;
              final amt = (b['maxAmount'] as num?)?.toDouble() ?? 0.0;
              return amt >= 500;
            });
            
            // Check if ANY bid is < 500 (Action Required from Tenant)
            actionRequired = bids.any((doc) {
              final b = doc.data() as Map<String, dynamic>;
              final amt = (b['maxAmount'] as num?)?.toDouble() ?? 0.0;
              return amt < 500;
            });
          }
        }

        // If filtering applies (all bids are high value), we do NOT hide it anymore.
        // It will just show as "PENDING" because actionRequired will be false.

        return GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => TenantTicketDetailScreen(ticketData: data),
              ),
            );
          },
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6), // Grey outer layer
              borderRadius: BorderRadius.circular(32),
            ),
            child: Column(
            children: [
              // Title in grey section with Delete Action
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Invisible Icon for centering balance
                    const IconButton(
                        onPressed: null, 
                        icon: Icon(Icons.close, color: Colors.transparent, size: 20)
                    ),
                    
                    Expanded(
                      child: Text(
                        data['title'] ?? 'Appointment',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1A1D1E),
                          fontSize: 16,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    
                    // Cancel Action
                    IconButton(
                      onPressed: () => _cancelTicket(
                        data['ticketId'],
                        data['title'] ?? 'this ticket',
                      ),
                      icon: const Icon(Icons.close, color: Colors.grey, size: 20),
                      tooltip: "Cancel Ticket",
                    ),
                  ],
                ),
              ),
              
              // Inner Card (White + Blue Footer)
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
                    // White Section
                    Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // Left: Status/Category
                              SizedBox(
                                width: 80,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      actionRequired ? "ACTION" : "PENDING", 
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: actionRequired ? Colors.red : const Color(0xFF1A1D1E),
                                        fontSize: 18,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      data['category'] ?? 'General',
                                      style: const TextStyle(
                                        color: Color(0xFF1A1D1E),
                                        fontWeight: FontWeight.w500,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              
                              // Center: Icon with Dashed Line
                              Expanded(
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    CustomPaint(
                                      size: const Size(double.infinity, 1),
                                      painter: DashedLinePainter(color: Colors.grey.shade300),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: theme.colorScheme.primary.withOpacity(0.3),
                                            blurRadius: 10,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        _getIconForCategory(data['category']),
                                        color: Colors.white, 
                                        size: 24
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              
                              // Right: Time/Type
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    timeStr,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1A1D1E),
                                    ),
                                  ),
                                  const Text(
                                    "Time",
                                    style: TextStyle(
                                      color: Color(0xFF1A1D1E),
                                      fontWeight: FontWeight.w500,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          
                          const SizedBox(height: 24),
                          
                          // Bottom Details Row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Created",
                                    style: TextStyle(color: Colors.grey[400], fontSize: 12, fontWeight: FontWeight.w500),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    dateStr,
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E), fontSize: 14),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    "Priority",
                                    style: TextStyle(color: Colors.grey[400], fontSize: 12, fontWeight: FontWeight.w500),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    data['priority'] ?? 'Medium',
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E), fontSize: 14),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    
                    // Blue Footer
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(24),
                          bottomRight: Radius.circular(24),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildFooterStat("Assigned To", "Pending"),
                          Container(width: 1, height: 30, color: Colors.white.withOpacity(0.2)),
                          _buildFooterStat("Type", data['category'] ?? 'General'),
                          Container(width: 1, height: 30, color: Colors.white.withOpacity(0.2)),
                          _buildFooterStat("Ticket #", ticketIdShort),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            ),
          ),
        );
      }
    );
  }

  Widget _buildFooterStat(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.8),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  IconData _getIconForCategory(String? category) {
    switch (category) {
      case 'Plumbing':
        return Icons.water_drop_outlined;
      case 'Electrical':
        return Icons.electrical_services_outlined;
      case 'AC':
        return Icons.ac_unit_outlined;
      case 'Painting':
        return Icons.format_paint_outlined;
      case 'Handyman':
        return Icons.handyman_outlined;
      default:
        return Icons.construction_outlined;
    }
  }
}

class DashedLinePainter extends CustomPainter {
  final Color color;
  
  DashedLinePainter({required this.color});
  
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    
    const dashWidth = 5;
    const dashSpace = 3;
    double startX = 0;
    
    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX, 0),
        Offset(startX + dashWidth, 0),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }
  
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
