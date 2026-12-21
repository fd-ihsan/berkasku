import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Warna diambil dari ikon aplikasi: biru tua + emas.
const Color kNavy900 = Color(0xFF0A2547);
const Color kNavy700 = Color(0xFF0D3B6E);
const Color kBlue500 = Color(0xFF0377B8);
const Color kGold = Color(0xFFE7B03A);

const String kFont = 'PlusJakartaSans';

/// Tema terang yang tetap (tidak mengikuti mode gelap HP).
ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF0A5AA3)).copyWith(
    primary: const Color(0xFF0B4F8E),
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFDCEBFA),
    onPrimaryContainer: const Color(0xFF072B4F),
    secondary: const Color(0xFF9A6A0B),
    onSecondary: Colors.white,
    secondaryContainer: const Color(0xFFFBEBC5),
    onSecondaryContainer: const Color(0xFF3E2A00),
    tertiaryContainer: const Color(0xFFFBEBC5),
    onTertiaryContainer: const Color(0xFF3E2A00),
    surface: Colors.white,
    onSurface: const Color(0xFF0F1B2D),
    onSurfaceVariant: const Color(0xFF51617A),
    surfaceContainerLow: Colors.white,
    surfaceContainerHighest: const Color(0xFFE6ECF4),
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: kFont,
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFFF2F5FA),
    appBarTheme: const AppBarTheme(
      backgroundColor: kNavy700,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      titleTextStyle: TextStyle(
        fontFamily: kFont,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontFamily: kFont, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

/// Tema gelap biru untuk layar kunci dan sambutan (gaya aplikasi bank).
ThemeData buildNavyTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF0A5AA3),
    brightness: Brightness.dark,
  ).copyWith(
    primary: kGold,
    onPrimary: const Color(0xFF2A1B00),
    surface: kNavy900,
    onSurface: Colors.white,
    onSurfaceVariant: const Color(0xFFB9CCE4),
    error: const Color(0xFFFF9C94),
    secondaryContainer: const Color(0x26FFFFFF),
    onSecondaryContainer: Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: kFont,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

/// Latar gradasi biru tua untuk layar kunci dan sambutan.
class NavyBackdrop extends StatelessWidget {
  const NavyBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: buildNavyTheme(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
        child: Scaffold(
          body: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [kNavy900, kNavy700, kBlue500],
                stops: [0.0, 0.55, 1.0],
              ),
            ),
            child: SafeArea(child: child),
          ),
        ),
      ),
    );
  }
}
