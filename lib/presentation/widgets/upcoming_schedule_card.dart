import 'package:flutter/material.dart';

class UpcomingScheduleCard extends StatelessWidget {
  final String title;
  final String assignee;
  final String date;
  final String time;

  const UpcomingScheduleCard({
    super.key,
    required this.title,
    required this.assignee,
    required this.date,
    required this.time,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final onPrimary = colorScheme.onPrimary; // Should be black

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colorScheme.primary, // Lime Green
        borderRadius: BorderRadius.circular(32.0),
      ),
      child: Column(
        children: [
          // --- TOP SECTION: Maintenance Details ---
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.construction_rounded, color: onPrimary, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: onPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Assigned to: $assignee',
                      style: TextStyle(color: onPrimary.withOpacity(0.7), fontSize: 14),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded, color: onPrimary.withOpacity(0.5), size: 18),
            ],
          ),
          
          const Spacer(),

          // --- DIVIDER (Dashed Line Simulation) ---
          Row(
            children: List.generate(20, (index) => Expanded(
              child: Container(
                height: 2,
                color: onPrimary.withOpacity(0.2),
                margin: const EdgeInsets.symmetric(horizontal: 2),
              ),
            )),
          ),

          const Spacer(),

          // --- BOTTOM SECTION: Date and Time ---
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.calendar_month_outlined, color: onPrimary.withOpacity(0.7), size: 20),
                  const SizedBox(width: 8),
                  Text(
                    date,
                    style: TextStyle(
                      color: onPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Icon(Icons.access_time_rounded, color: onPrimary.withOpacity(0.7), size: 20),
                  const SizedBox(width: 8),
                  Text(
                    time,
                    style: TextStyle(
                      color: onPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          )
        ],
      ),
    );
  }
}