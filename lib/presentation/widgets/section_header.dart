import 'package:flutter/material.dart';

class SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;
  final bool isSmall;
  final double bottomPadding;

  const SectionHeader({
    super.key,
    required this.title,
    this.onSeeAll,
    this.isSmall = false,
    this.bottomPadding = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    // --- FONT STYLE LOGIC ---
    // Choose the text style based on the isSmall flag.
    final TextStyle? titleStyle = isSmall
        ? textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600) // Smaller, less bold
        : textTheme.headlineSmall; // Original, larger style

    return Padding(
      padding: EdgeInsets.fromLTRB(24.0, 24.0, 24.0, bottomPadding),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            title,
            style: titleStyle,
          ),
          
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              child: const Text('See all'),
            ),
        ],
      ),
    );
  }
}