import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // --- NEW DESIGN SYSTEM COLORS ---
  static const Color primaryGreen = Color(0xFF0385EF); // Updated to Blue as requested
  static const Color primaryBlack = Color(0xFF1A1A1A); // Dark Black/Grey
  static const Color secondaryGrey = Color(0xFFE5E7EB); // Darker grey for cards/inputs
  static const Color textGrey = Color(0xFF9CA3AF); // For secondary text
  static const Color background = Colors.white;

  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    
    // --- COLOR SCHEME ---
    colorScheme: const ColorScheme(
      brightness: Brightness.light,
      primary: primaryGreen,
      onPrimary: Colors.white, // Text on blue should be white
      primaryContainer: primaryGreen,
      onPrimaryContainer: Colors.white,
      secondary: primaryBlack,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFE5E7EB),
      onSecondaryContainer: primaryBlack,
      error: Color(0xFFEF4444),
      onError: Colors.white,
      background: background,
      onBackground: primaryBlack,
      surface: secondaryGrey,
      onSurface: primaryBlack,
    ),

    // --- TYPOGRAPHY ---
    textTheme: GoogleFonts.poppinsTextTheme( // Poppins is closer to the reference
      ThemeData.light().textTheme.copyWith(
        displayLarge: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: primaryBlack),
        headlineLarge: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: primaryBlack),
        headlineMedium: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: primaryBlack),
        headlineSmall: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: primaryBlack),
        titleLarge: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: primaryBlack),
        titleMedium: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: primaryBlack),
        bodyLarge: const TextStyle(fontSize: 16, color: primaryBlack),
        bodyMedium: const TextStyle(fontSize: 14, color: Color(0xFF6B7280)),
      ),
    ),
    
    // --- COMPONENT THEMES ---
    scaffoldBackgroundColor: background,
    
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: const IconThemeData(color: primaryBlack, size: 24),
      titleTextStyle: GoogleFonts.poppins(
        color: primaryBlack,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    ),
    
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32.0)), // Large rounded corners
      color: secondaryGrey,
      margin: EdgeInsets.zero,
    ),
    
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryBlack, // Black buttons
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24), // Reduced vertical padding
        textStyle: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30), // Pill shape
        ),
        elevation: 0,
      ),
    ),
    
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: primaryBlack,
        side: const BorderSide(color: Color(0xFFE5E7EB), width: 1.5),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24), // Reduced vertical padding
        textStyle: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
        ),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primaryBlack,
        textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
      ),
    ),
    
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: secondaryGrey,
      contentPadding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
      hintStyle: const TextStyle(color: textGrey),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30.0), // Pill shape inputs
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30.0),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30.0),
        borderSide: const BorderSide(color: primaryGreen, width: 2),
      ),
    ),
    
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: primaryBlack,
      selectedItemColor: primaryGreen,
      unselectedItemColor: Colors.white.withOpacity(0.5),
      elevation: 0,
      type: BottomNavigationBarType.fixed,
      showSelectedLabels: false, // Minimalist
      showUnselectedLabels: false,
    ),
  );
}