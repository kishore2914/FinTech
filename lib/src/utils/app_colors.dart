import 'package:flutter/material.dart';

/// App Color Constants - Dark Theme
/// Matte Black Background with Gold Accent
class AppColors {
  // Gold Accent Color (Primary)
  static const Color primary = Color(0xFFD4AF37);
  static const Color goldAccent = Color(0xFFD4AF37);
  
  // Gold shades (for gradients and variations)
  static const Color goldLight = Color(0xFFE5C158);
  static const Color goldDark = Color(0xFFB8941F);
  
  // For gradients
  static const List<Color> primaryGradient = [
    Color(0xFFD4AF37), // gold
    Color(0xFFB8941F), // goldDark
  ];
  
  // Background colors
  static const Color scaffoldBackground = Color(0xFF121212); // Matte Black
  static const Color cardBackground = Color(0xFF1F1F1F);
  
  // Text colors
  static const Color textPrimary = Color(0xFFFFFFFF); // White
  static const Color textSecondary = Color(0xFFBDBDBD); // Light Grey
  
  // Private constructor to prevent instantiation
  AppColors._();
}

