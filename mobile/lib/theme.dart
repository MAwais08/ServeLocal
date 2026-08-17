import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ServLocal v2 design system — "Teal Canvas".
abstract final class SL {
  // Brand
  static const teal = Color(0xFF0097A7);
  static const tealDark = Color(0xFF006E7C);
  static const tealDeep = Color(0xFF00838F);
  static const tealText = Color(0xFF00606B);
  static const tealBright = Color(0xFF00A9B5);
  static const tealMint = Color(0xFF00C2B8);
  static const tealLight = Color(0xFF7BD8E0);
  static const tealSoft = Color(0xFF4FC3CE);

  // Ink / text
  static const ink = Color(0xFF122028);
  static const label = Color(0xFF31424D);
  static const body = Color(0xFF5B6773);
  static const muted = Color(0xFF67757E);
  static const hint = Color(0xFF8A97A3);
  static const faint = Color(0xFFB4BEC7);

  // Surfaces
  static const bg = Color(0xFFF4F7F8);
  static const bgSubtle = Color(0xFFF7FAFB);
  static const card = Colors.white;
  static const border = Color(0xFFE3EAED);
  static const divider = Color(0xFFF0F3F5);
  static const dividerDark = Color(0xFFDFE6EA);
  static const navy = Color(0xFF122028);
  static const navIdle = Color(0xFF7C8B94);

  // Status
  static const green = Color(0xFF16A34A);
  static const greenBright = Color(0xFF22C55E);
  static const greenDark = Color(0xFF15803D);
  static const greenText = Color(0xFF2F6B45);
  static const greenDot = Color(0xFF4ADE80);
  static const amber = Color(0xFFB45309);
  static const gold = Color(0xFFF5B942);
  static const yellow = Color(0xFFFFD166);
  static const red = Color(0xFFD9534F);
  static const redDark = Color(0xFFB3423E);
  static const redBorder = Color(0xFFEBC5C3);
  static const redBg = Color(0xFFFDEEEC);
  static const heart = Color(0xFFE5484D);
  static const google = Color(0xFF4285F4);
  static const visa = Color(0xFF1A4FA3);

  // Gradients
  static const headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [tealDark, teal],
  );
  static const splashGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0, .55, 1],
    colors: [tealDark, teal, tealBright],
  );
  static const avatarTeal = LinearGradient(colors: [teal, tealMint]);
  static const tealButtonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [tealBright, teal],
  );
  static const avatarPurple = LinearGradient(
    colors: [Color(0xFF7C5CD6), Color(0xFFA88BEB)],
  );
  static const avatarOrange = LinearGradient(
    colors: [Color(0xFFE0762F), Color(0xFFF0A868)],
  );
  static const avatarGreen = LinearGradient(
    colors: [Color(0xFF16A34A), Color(0xFF4ADE80)],
  );
  static const avatarPink = LinearGradient(
    colors: [Color(0xFFD6467A), Color(0xFFF08BB1)],
  );
  static const avatarBlue = LinearGradient(
    colors: [Color(0xFF2F6BD8), Color(0xFF6EA8F0)],
  );
  static const successGradient = LinearGradient(colors: [green, greenBright]);

  // Shadows
  static const cardShadow = [
    BoxShadow(
      color: Color(0x1A082C34),
      blurRadius: 10,
      offset: Offset(0, 3),
      spreadRadius: -4,
    ),
  ];
  static const cardShadowLg = [
    BoxShadow(
      color: Color(0x24082C34),
      blurRadius: 14,
      offset: Offset(0, 4),
      spreadRadius: -6,
    ),
  ];
  static const floatShadow = [
    BoxShadow(
      color: Color(0x38082C34),
      blurRadius: 26,
      offset: Offset(0, 10),
      spreadRadius: -10,
    ),
  ];
  static const navShadow = [
    BoxShadow(
      color: Color(0x80082C34),
      blurRadius: 28,
      offset: Offset(0, 12),
      spreadRadius: -10,
    ),
  ];
  static const ctaShadow = [
    BoxShadow(
      color: Color(0x800097A7),
      blurRadius: 20,
      offset: Offset(0, 8),
      spreadRadius: -8,
    ),
  ];

  // Discover & Bookings redesign — warm paper surface + a two-color system
  // (teal = browse/book, coral = post-a-job/offers). Scoped to Explore, the
  // Bookings tab, and Job Offers; every other screen keeps SL.bg/headerGradient.
  static const paperBg = Color(0xFFF7F3EC);
  static const coral = Color(0xFFEF5F3B);
  static const coralLight = Color(0xFFFF9E7F);
  static const coralDark = Color(0xFFC8471F);
  static const coralDeep = Color(0xFFB8431F);
  static const coralBg = Color(0xFFFCE6DD);

  static const inkHeaderGradient = RadialGradient(
    center: Alignment(-0.6, -1.3),
    radius: 1.5,
    colors: [Color(0xFF234750), Color(0xFF13262D), Color(0xFF0F1E24)],
    stops: [0, .55, 1],
  );
  static const coralGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [coral, coralDark],
  );
  static const coralShadow = [
    BoxShadow(
      color: Color(0x47C8471F),
      blurRadius: 16,
      offset: Offset(0, 6),
      spreadRadius: -6,
    ),
  ];

  // Radii
  static const rInput = 13.0;
  static const rBtn = 14.0;
  static const rCard = 16.0;
  static const rCardLg = 18.0;

  // Text — Sora for display/headings/buttons, Manrope for body.
  static TextStyle sora(
    double size, {
    FontWeight weight = FontWeight.w700,
    Color color = ink,
    double? spacing,
    double? height,
  }) => GoogleFonts.sora(
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: spacing,
    height: height,
  );

  static TextStyle manrope(
    double size, {
    FontWeight weight = FontWeight.w500,
    Color color = ink,
    double? spacing,
    double? height,
  }) => GoogleFonts.manrope(
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: spacing,
    height: height,
  );

  static TextStyle pageTitle({Color color = Colors.white}) =>
      sora(18, color: color, spacing: -.3);
  static TextStyle sectionTitle({double size = 16}) => sora(size, spacing: -.2);
  static TextStyle eyebrow({Color color = hint}) =>
      manrope(11.5, weight: FontWeight.w800, color: color, spacing: 1);
  static TextStyle fieldLabel() =>
      manrope(12, weight: FontWeight.w700, color: label);
  static TextStyle btn({double size = 15, Color color = Colors.white}) =>
      sora(size, color: color);

  static ThemeData theme() {
    final base = ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(seedColor: teal, primary: teal),
    );
    return base.copyWith(
      textTheme: GoogleFonts.manropeTextTheme(
        base.textTheme,
      ).apply(bodyColor: ink, displayColor: ink),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      dividerColor: divider,
      pageTransitionsTheme: _pageTransitions,
    );
  }

  // Screens paint their own surfaces from the fixed tokens above rather than
  // Theme.of(context), so this covers Flutter's own chrome (Material
  // ripples/dialogs that don't set an explicit color, scrollbars, etc.) —
  // it's a real dark ThemeData, just not a full per-screen re-skin.
  static ThemeData darkTheme() {
    const darkBg = Color(0xFF0F1A1F);
    const darkCard = Color(0xFF16242B);
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: teal,
        brightness: Brightness.dark,
        primary: tealBright,
        surface: darkCard,
      ),
    );
    return base.copyWith(
      textTheme: GoogleFonts.manropeTextTheme(
        base.textTheme,
      ).apply(bodyColor: Colors.white, displayColor: Colors.white),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      dividerColor: Colors.white24,
      pageTransitionsTheme: _pageTransitions,
    );
  }

  // A single, subtle fade on every platform — simple and unobtrusive.
  static const _pageTransitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: _FadeTransitionsBuilder(),
      TargetPlatform.iOS: _FadeTransitionsBuilder(),
      TargetPlatform.macOS: _FadeTransitionsBuilder(),
      TargetPlatform.windows: _FadeTransitionsBuilder(),
      TargetPlatform.linux: _FadeTransitionsBuilder(),
      TargetPlatform.fuchsia: _FadeTransitionsBuilder(),
    },
  );
}

/// Minimal cross-fade page transition — clean, quick, and platform-agnostic.
class _FadeTransitionsBuilder extends PageTransitionsBuilder {
  const _FadeTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeInOut),
      child: child,
    );
  }
}
