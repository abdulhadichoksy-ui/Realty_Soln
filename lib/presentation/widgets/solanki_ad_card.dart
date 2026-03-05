import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';

class SolankiAdCard extends StatelessWidget {
  const SolankiAdCard({super.key});

  Future<void> _launchURL() async {
    final Uri url = Uri.parse('https://solankione.com');
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw Exception('Could not launch $url');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Defines the gold color based on the premium aesthetic
    final Color goldColor = const Color(0xFFC19E63);

    return Container(
      // Remove horizontal margin so parent can control it (e.g., Tenant Dashboard Padding)
      margin: const EdgeInsets.symmetric(vertical: 12),
      child: GestureDetector(
        onTap: _launchURL,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFBFBF9), // Off-white premium background
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: goldColor.withOpacity(0.3), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 15,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Ad Image Header with Overlay
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
                child: Stack(
                  children: [
                    Image.asset(
                      'assets/images/ad.png',
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                    // Gradient Overlay for Text Readability
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.black.withOpacity(0.6),
                              Colors.transparent,
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.center,
                          ),
                        ),
                      ),
                    ),
                    // Header Text Overlay
                    Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "SOLANKI ONE",
                            style: GoogleFonts.playfairDisplay(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.5,
                              fontSize: 18,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: goldColor, // Gold pill
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              "FEATURED",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Content Grid
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildStat(goldColor, FontAwesomeIcons.calendar, "COMPLETION", "Q2-2028"),
                        const SizedBox(width: 16),
                        _buildStat(goldColor, FontAwesomeIcons.locationDot, "PRIME LOCATION", "DLRC"),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Divider(height: 1, endIndent: 20, indent: 20, color: goldColor.withOpacity(0.2)),
                    const SizedBox(height: 24),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildStat(goldColor, FontAwesomeIcons.tag, "STARTING FROM", "AED 545k"),
                        const SizedBox(width: 16),
                        _buildStat(goldColor, FontAwesomeIcons.percent, "POST HANDOVER", "1% Per Month"),
                      ],
                    ),
                  ],
                ),
              ),
              
              // Bottom CTA hint
              Container(
                 padding: const EdgeInsets.all(14),
                 decoration: BoxDecoration(
                   color: goldColor.withOpacity(0.1),
                   borderRadius: const BorderRadius.only(
                     bottomLeft: Radius.circular(20),
                     bottomRight: Radius.circular(20),
                   ),
                 ),
                 child: Row(
                   mainAxisAlignment: MainAxisAlignment.center,
                   children: [
                     Text(
                       "View Project Details",
                       style: GoogleFonts.lato(
                         color: const Color(0xFF8B6B38),
                         fontWeight: FontWeight.bold,
                         fontSize: 13,
                       ),
                     ),
                     const SizedBox(width: 8),
                     const Icon(Icons.arrow_forward, size: 16, color: Color(0xFF8B6B38)),
                   ],
                 ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStat(Color color, IconData icon, String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 12),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey.shade800,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.playfairDisplay(
              color: const Color(0xFF1A1D1E),
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
             textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
