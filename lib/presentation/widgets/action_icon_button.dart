import 'package:flutter/material.dart';

class ActionIconButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const ActionIconButton({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      // Using a transparent behavior to make the entire widget area tappable.
      behavior: HitTestBehavior.translucent,
      child: Column(
        mainAxisSize: MainAxisSize.min, // Takes up minimum vertical space.
        children: [
          // --- ICON CONTAINER ---
          // This container provides the circular background for the icon.
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              // The background is a very light tint of the main icon color.
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            // The icon is centered within the circle.
            child: Icon(icon, color: color, size: 30),
          ),
          const SizedBox(height: 12),
          
          // --- LABEL ---
          // The text label below the icon.
          Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}