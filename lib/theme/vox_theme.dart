import 'package:material_ui/material_ui.dart';

/// VOX LIVE Signature Dark Violet Theme
/// Matching the exact web application palette (#0F0C20 to #1A1235).
class VoxTheme {
  // Primary Dark Violet Background Colors
  static const Color backgroundStart = Color(0xFF0F0C20); // Deep Obsidian Violet
  static const Color backgroundEnd = Color(0xFF1A1235);   // Midnight Purple Violet
  static const Color surface = Color(0xFF140F2D);         // Elevated Card Surface
  static const Color surfaceLight = Color(0xFF1E1742);    // Highlight Surface
  static const Color surfaceBorder = Color(0x22FFFFFF);   // Subtle White Border

  // Accent & Brand Colors
  static const Color primaryPurple = Color(0xFF8A2BE2);   // Neon Purple
  static const Color primaryViolet = Color(0xFF9333EA);   // Bright Violet
  static const Color goldAccent = Color(0xFFF59E0B);      // Imperial Gold / Amber
  static const Color goldLight = Color(0xFFFCD34D);       // Soft Gold
  static const Color neonPink = Color(0xFFFF2E93);        // Cyber Pink
  static const Color neonCyan = Color(0xFF00E5FF);        // Electric Cyan
  static const Color emeraldGreen = Color(0xFF10B981);    // Online Emerald
  static const Color roseBadge = Color(0xFFF43F5E);       // Notification Rose

  // Signature Gradients
  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [backgroundStart, backgroundEnd],
  );

  static const LinearGradient purpleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF8A2BE2), Color(0xFF6D28D9), Color(0xFF4F46E5)],
  );

  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF59E0B), Color(0xFFFBBF24), Color(0xFFD97706)],
  );

  static const LinearGradient cyanGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF00E5FF), Color(0xFF0284C7), Color(0xFF4338CA)],
  );

  static const LinearGradient lavenderCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6B42E7), Color(0xFF8256F6), Color(0xFFAC82FF)],
  );

  // Bottom Navigation Background Gradient
  static const LinearGradient bottomNavGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xF00F0C20),
      Color(0xF9140E2C),
    ],
  );

  /// MaterialApp ThemeData Definition
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: backgroundStart,
      primaryColor: primaryPurple,
      useMaterial3: true,
      fontFamily: 'Roboto',
      colorScheme: const ColorScheme.dark(
        primary: primaryPurple,
        secondary: goldAccent,
        surface: surface,
        error: roseBadge,
        onPrimary: Colors.white,
        onSecondary: Colors.black,
        onSurface: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.2,
        ),
        iconTheme: IconThemeData(color: Colors.white),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        elevation: 0,
        selectedItemColor: goldAccent,
        unselectedItemColor: Color(0xFF94A3B8),
        selectedLabelStyle: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
        unselectedLabelStyle: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
        type: BottomNavigationBarType.fixed,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: surfaceBorder, width: 1),
        ),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        contentTextStyle: const TextStyle(
          color: Color(0xFFCBD5E1),
          fontSize: 14,
        ),
      ),
      dividerColor: surfaceBorder,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
      listTileTheme: const ListTileThemeData(
        enableFeedback: false,
      ),
      iconButtonTheme: const IconButtonThemeData(
        style: ButtonStyle(
          enableFeedback: false,
          splashFactory: NoSplash.splashFactory,
        ),
      ),
      elevatedButtonTheme: const ElevatedButtonThemeData(
        style: ButtonStyle(
          enableFeedback: false,
          splashFactory: NoSplash.splashFactory,
        ),
      ),
      textButtonTheme: const TextButtonThemeData(
        style: ButtonStyle(
          enableFeedback: false,
          splashFactory: NoSplash.splashFactory,
        ),
      ),
    );
  }
}
