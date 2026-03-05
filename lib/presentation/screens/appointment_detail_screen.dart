import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:realty_soln/presentation/widgets/video_player_screen.dart';

class AppointmentDetailScreen extends StatelessWidget {
  final Map<String, dynamic> ticketData;

  const AppointmentDetailScreen({super.key, required this.ticketData});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = ticketData;
    final List<dynamic> mediaUrls = data['mediaUrls'] ?? [];
    final String ticketId = data['ticketId'] ?? 'UNKNOWN';
    final String shortId = ticketId.length > 8 ? ticketId.substring(0, 8).toUpperCase() : ticketId.toUpperCase();
    
    // Parse dates
    final createdAt = data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now();
    final updatedAt = data['updatedAt'] != null ? (data['updatedAt'] as Timestamp).toDate() : DateTime.now();

    return Scaffold(
      backgroundColor: Colors.white, // White background to contrast with Grey Card
      appBar: AppBar(
        title: const Text("Appointment Details"),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold),
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(10.0),
        child: Column(
          children: [
            // Boarding Pass Card
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6), // Grey Card Background
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Top Section
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      children: [
                        // Header: Brand & ID
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "RealtySoln", 
                              style: TextStyle(
                                color: theme.colorScheme.primary, // Blue
                                fontSize: 20, 
                                fontWeight: FontWeight.bold,
                                fontStyle: FontStyle.italic,
                              )
                            ),
                            Text(
                              "ID $shortId", 
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontWeight: FontWeight.w500,
                              )
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                        
                        // Route / Status Section
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Left: Category
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  data['category'] ?? 'General',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1A1D1E),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Category",
                                  style: TextStyle(
                                    color: Colors.grey.shade500,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            
                            // Center: Icon with Dashed Lines
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 10.0),
                                child: Row(
                                  children: [
                                    Expanded(child: _buildDashedLine()),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary, // Blue
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: theme.colorScheme.primary.withOpacity(0.3),
                                            blurRadius: 8,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(Icons.construction, color: Colors.white, size: 20),
                                    ),
                                    Expanded(child: _buildDashedLine()),
                                  ],
                                ),
                              ),
                            ),
                            
                            // Right: Status
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  data['status'] ?? 'Open',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1A1D1E),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Status",
                                  style: TextStyle(
                                    color: Colors.grey.shade500,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        
                        const SizedBox(height: 32),
                        
                        // Info Row
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildInfoColumn("Created", "${createdAt.day}/${createdAt.month}", CrossAxisAlignment.start),
                            _buildInfoColumn("Time", "${createdAt.hour}:${createdAt.minute.toString().padLeft(2, '0')}", CrossAxisAlignment.center),
                            _buildInfoColumn("Priority", data['priority'] ?? 'Medium', CrossAxisAlignment.end),
                          ],
                        ),
                        
                        const SizedBox(height: 32),
                        
                        // Description Section (Plain text, left aligned)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Description",
                                style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                data['description'] ?? 'No description provided.',
                                textAlign: TextAlign.left,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF1A1D1E),
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Footer Section (Blue)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary, // Blue Footer
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(32),
                        bottomRight: Radius.circular(32),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildFooterStat("Bids", data['bidsCount']?.toString() ?? '0', isWhite: true),
                        Container(width: 1, height: 40, color: Colors.white.withOpacity(0.2)),
                        _buildFooterStat("Photos", "${mediaUrls.length}", isWhite: true),
                        Container(width: 1, height: 40, color: Colors.white.withOpacity(0.2)),
                        _buildFooterStat("Type", "Maint.", isWhite: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 32),
            
            // Media Section
            if (mediaUrls.isNotEmpty) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Attached Media",
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 120,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: mediaUrls.length,
                  itemBuilder: (context, index) {
                    final url = (mediaUrls[index] as String?) ?? '';
                    final isVideo = url.toLowerCase().contains('.mp4') || 
                                    url.toLowerCase().contains('.mov') || 
                                    url.toLowerCase().contains('.avi');

                    return Padding(
                      padding: const EdgeInsets.only(right: 12.0),
                      child: GestureDetector(
                        onTap: () {
                           if (isVideo) {
                             Navigator.push(
                               context,
                               MaterialPageRoute(
                                 builder: (context) => VideoPlayerScreen(videoUrl: url),
                               ),
                             );
                           } else {
                             showDialog(
                               context: context,
                               builder: (context) => Dialog(
                                 child: Image.network(url),
                               ),
                             );
                           }
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              isVideo 
                                  ? Container(
                                      width: 120,
                                      height: 120,
                                      color: Colors.black87,
                                      child: const Center(
                                        child: Icon(Icons.videocam, color: Colors.white38, size: 40),
                                      ),
                                    )
                                  : Image.network(
                                      url,
                                      height: 120,
                                      width: 120,
                                      fit: BoxFit.cover,
                                    ),
                              if (isVideo)
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.5),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 32),
            ],
            
            const SizedBox(height: 40),
            
            // Close Button
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                elevation: 0,
              ),
              child: const Text("Close Details", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoColumn(String label, String value, CrossAxisAlignment alignment) {
    return Column(
      crossAxisAlignment: alignment,
      children: [
        Text(
          label,
          style: TextStyle(color: Colors.grey.shade400, fontSize: 12, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E), fontSize: 16),
        ),
      ],
    );
  }

  Widget _buildFooterStat(String label, String value, {bool isWhite = false}) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: isWhite ? Colors.white.withOpacity(0.8) : Colors.black.withOpacity(0.5),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: isWhite ? Colors.white : Colors.black,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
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
                decoration: BoxDecoration(color: Colors.grey.shade300),
              ),
            );
          }),
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
        );
      },
    );
  }
}
