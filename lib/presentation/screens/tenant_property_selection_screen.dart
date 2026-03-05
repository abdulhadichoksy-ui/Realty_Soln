import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:realty_soln/presentation/screens/dashboards/tenant_dashboard.dart';

class TenantPropertySelectionScreen extends StatelessWidget {
  final Map<String, dynamic> userData;
  final Function(Map<String, dynamic> property, String propertyId) onPropertySelected;

  const TenantPropertySelectionScreen({
    super.key,
    required this.userData,
    required this.onPropertySelected,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Select Property"),
        automaticallyImplyLeading: false,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirestoreService().getPropertiesForTenant(userData['uid']),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return const Center(child: Text("No properties assigned to your account."));
          }

          // If there is only one property, we could auto-select, but since this
          // screen might be reached explicitly to "Switch Property", we should check
          // if we want that behavior. For now, let's list them. 
          // (The "auto-select-on-login" logic might best reside in a parent wrapper 
          // or we just let them click it).

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final id = docs[index].id;
              
              // Location Formatting
              final address = [
                data['unitNumber'] != null ? 'Unit ${data['unitNumber']}' : '',
                data['buildingName'],
                data['streetName'],
                data['city'] 
              ].where((s) => s != null && s.toString().isNotEmpty).join(', ');

              // Image Logic (Demo fallback)
              final List<dynamic>? storedImages = data['images'] as List<dynamic>?;
              final String imageUrl = (storedImages != null && storedImages.isNotEmpty) 
                  ? storedImages.first.toString() 
                  : 'https://images.unsplash.com/photo-1560518883-ce09059eeffa?ixlib=rb-1.2.1&auto=format&fit=crop&w=500&q=80'; // Demo image

              return InkWell(
                onTap: () => onPropertySelected(data, id),
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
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
                      // --- TOP PART: IMAGE ---
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                            child: Image.network(
                              imageUrl,
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          // Overlay Gradient
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withOpacity(0.1),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          // Property Name Badge
                          Positioned(
                            top: 16,
                            left: 16,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.6),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.white.withOpacity(0.2)),
                              ),
                              child: Text(
                                data['name'] ?? 'Property',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      // --- MIDDLE PART: DIVIDER WITH CUTOUTS ---
                      Container(
                        color: Colors.white,
                        height: 20,
                        child: Row(
                          children: [
                            const SizedBox(
                              width: 10, 
                              height: 20,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Color(0xFFF5F5F7), // Match background color
                                  borderRadius: BorderRadius.horizontal(right: Radius.circular(10)),
                                ),
                              ),
                            ),
                            Expanded(
                              child: CustomPaint(
                                painter: DashedLinePainter(color: Colors.grey.withOpacity(0.3)),
                              ),
                            ),
                            const SizedBox(
                              width: 10, 
                              height: 20,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Color(0xFFF5F5F7), // Match background color
                                  borderRadius: BorderRadius.horizontal(left: Radius.circular(10)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // --- BOTTOM PART: DETAILS ---
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "LOCATION",
                                    style: TextStyle(
                                      color: Colors.grey[400],
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    data['city']?.toUpperCase() ?? 'UNKNOWN CITY',
                                    style: const TextStyle(
                                      color: Color(0xFF1E1E1E),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 18,
                                    ),
                                  ),
                                  Text(
                                    address.isEmpty ? 'No Address' : address,
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 12,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            // Action Button
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Theme.of(context).primaryColor,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Theme.of(context).primaryColor.withOpacity(0.3),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.arrow_forward,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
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
