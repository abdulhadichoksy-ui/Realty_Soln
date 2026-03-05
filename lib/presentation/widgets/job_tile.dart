import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class JobTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final bool showCompleteButton;
  final Map<String, dynamic>? jobData;
  final List<Map<String, String>>? footerStats;
  final Color? subtitleColor;

  const JobTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.showCompleteButton = false,
    this.jobData,
    this.footerStats,
    this.subtitleColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6), // Grey outer layer
          borderRadius: BorderRadius.circular(32),
        ),
        child: Column(
          children: [
            // Title in grey section
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
              child: Text(
                title,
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
                            SizedBox(
                              width: 80,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    subtitle.toUpperCase(),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: subtitleColor ?? const Color(0xFF1A1D1E),
                                      fontSize: 20,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    jobData?['category'] ?? 'Job',
                                    style: const TextStyle(
                                      color: Color(0xFF1A1D1E),
                                      fontWeight: FontWeight.w500,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Center Icon with Dashed Line
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12.0),
                                child: Row(
                                  children: [
                                    Expanded(child: _buildDashedLine()),
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: showCompleteButton ? Colors.green : theme.colorScheme.primary,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: (showCompleteButton ? Colors.green : theme.colorScheme.primary).withOpacity(0.3),
                                            blurRadius: 10,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: Icon(icon, color: Colors.white, size: 24),
                                    ),
                                    Expanded(child: _buildDashedLine()),
                                  ],
                                ),
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1A1D1E),
                                  ),
                                ),
                                const Text(
                                  "Updated",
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
                                const Text(
                                  '30/11/2025',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E), fontSize: 14),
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
                                  jobData?['priority'] ?? 'Medium',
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
                      color: showCompleteButton ? Colors.green : theme.colorScheme.primary,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(24),
                        bottomRight: Radius.circular(24),
                      ),
                    ),
                    child: showCompleteButton
                        ? Row(
                            children: [
                              // Map Button
                              Padding(
                                padding: const EdgeInsets.only(left: 24.0, right: 12.0),
                                child: InkWell(
                                  onTap: () async {
                                    onTap(); 
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.map_rounded, color: Colors.green, size: 24),
                                  ),
                                ),
                              ),
                              // Complete Button
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 24.0),
                                  child: ElevatedButton.icon(
                                    onPressed: onTap,
                                    icon: const Icon(Icons.check_circle_rounded, size: 18),
                                    label: const Text('Complete'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: Colors.green,
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(30),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: footerStats != null
                                ? _buildFooterItems(footerStats!)
                                : [
                                    _buildFooterStat("Type", jobData?['category'] ?? 'General'),
                                    Container(width: 1, height: 30, color: Colors.white.withOpacity(0.2)),
                                    _buildPropertyLocationStat(jobData?['propertyId'], jobData?['property']),
                                    Container(width: 1, height: 30, color: Colors.white.withOpacity(0.2)),
                                    _buildFooterStat("Status", subtitle),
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

  Widget _buildPropertyLocationStat(String? propertyId, String? propertyNameFallback) {
    if (propertyNameFallback != null && propertyNameFallback != 'N/A') {
       return _buildFooterStat("Location", propertyNameFallback);
    }
    if (propertyId == null) {
       return _buildFooterStat("Location", "N/A");
    }

    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('properties').doc(propertyId).get(),
      builder: (context, snapshot) {
        String displayValue = "...";
        if (snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>;
          displayValue = data['buildingName'] ?? data['address'] ?? 'Unknown';
          // Truncate if too long
          if (displayValue.length > 10) {
            displayValue = "${displayValue.substring(0, 8)}..";
          }
        }
        return _buildFooterStat("Location", displayValue);
      },
    );
  }

  List<Widget> _buildFooterItems(List<Map<String, String>> footerStats) {
    List<Widget> items = [];
    for (int i = 0; i < footerStats.length; i++) {
      items.add(_buildFooterStat(footerStats[i]['label']!, footerStats[i]['value']!));
      if (i < footerStats.length - 1) {
        items.add(Container(width: 1, height: 30, color: Colors.white.withOpacity(0.2)));
      }
    }
    return items;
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

  Widget _buildDashedLine() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Flex(
          direction: Axis.horizontal,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            (constraints.constrainWidth() / 8).floor(),
            (index) => SizedBox(
              width: 4,
              height: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3)),
              ),
            ),
          ),
        );
      },
    );
  }
}
