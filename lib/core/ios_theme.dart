import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// Modern iOS 26-inspired design system (Liquid Glass, hairline borders,
/// soft corners, Apple system colors, and full light/dark mode support).
class IosDesignTheme {
  const IosDesignTheme._();

  // Apple System Colors
  static const Color systemBlue = Color(0xFF007AFF);
  static const Color systemBlueDark = Color(0xFF0A84FF);
  static const Color systemIndigo = Color(0xFF5856D6);
  static const Color systemGreen = Color(0xFF34C759);
  static const Color systemRed = Color(0xFFFF3B30);
  static const Color systemOrange = Color(0xFFFF9500);

  // Foreground/badge colors over the blue iOS hero gradient
  static const Color heroForeground = Colors.white;
  static Color get heroForegroundMuted => Colors.white.withValues(alpha: 0.84);
  static Color get heroBadgeBackground => Colors.white.withValues(alpha: 0.2);

  // Floating LiquidGlassTabBar layout constants
  static const double tabBarHeight = 64;
  static const double tabBarMinBottomMargin = 12;

  /// Extra bottom offset for a nested Scaffold FAB so it floats cleanly above
  /// [LiquidGlassTabBar] on both Home-button and Face ID iPhones.
  static double fabBottomPadding(BuildContext context) {
    final inheritedBottom = MediaQuery.paddingOf(context).bottom;
    const minTabBarHeight = tabBarHeight + tabBarMinBottomMargin;
    return inheritedBottom > minTabBarHeight
        ? inheritedBottom
        : minTabBarHeight;
  }

  // Grouped backgrounds & surfaces
  static const Color lightCanvas = Color(0xFFF2F2F7);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightFieldFill = Color(0xFFE9E9EE);
  static const Color lightBorder = Color(0x1A3C3C43);

  static const Color darkCanvas = Color(0xFF000000);
  static const Color darkCard = Color(0xFF1C1C1E);
  static const Color darkFieldFill = Color(0xFF2C2C2E);
  static const Color darkBorder = Color(0x2EFFFFFF);

  static bool isApplePlatform(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
  }

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final primary = isDark ? systemBlueDark : systemBlue;
    final canvas = isDark ? darkCanvas : lightCanvas;
    final surface = isDark ? darkCard : lightCard;
    final fieldFill = isDark ? darkFieldFill : lightFieldFill;
    final hairline = isDark ? darkBorder : lightBorder;
    final onSurface = isDark ? Colors.white : const Color(0xFF111114);
    final secondaryText =
        isDark ? const Color(0xFFAEAEB2) : const Color(0xFF636366);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      primary: primary,
      secondary: isDark ? const Color(0xFF7D7AFF) : systemIndigo,
      error: isDark ? const Color(0xFFFF453A) : systemRed,
      surface: surface,
      surfaceContainerHighest: fieldFill,
      onSurface: onSurface,
      onSurfaceVariant: secondaryText,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvas,
      splashFactory: NoSplash.splashFactory,
      highlightColor: primary.withValues(alpha: 0.06),
    );

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: canvas.withValues(alpha: 0.88),
        foregroundColor: onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: onSurface,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        iconTheme: IconThemeData(color: primary),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: hairline, width: 0.8),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: hairline,
        thickness: 0.7,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        titleTextStyle: TextStyle(
          color: onSurface,
          fontSize: 15.5,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.2,
        ),
        subtitleTextStyle: TextStyle(
          color: secondaryText,
          fontSize: 13,
          height: 1.3,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldFill.withValues(alpha: isDark ? 0.9 : 0.72),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: hairline, width: 0.8),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: hairline, width: 0.8),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.error, width: 1.2),
        ),
        labelStyle: TextStyle(color: secondaryText, fontSize: 14),
        hintStyle: TextStyle(color: secondaryText.withValues(alpha: 0.85)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          backgroundColor: primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.15,
          ),
          shape: const StadiumBorder(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: BorderSide(color: primary.withValues(alpha: 0.35), width: 1.0),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.15,
          ),
          shape: const StadiumBorder(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
          shape: const StadiumBorder(),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 4,
        highlightElevation: 2,
        shape: const StadiumBorder(),
        extendedTextStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.15,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: isDark ? darkCard : Colors.white,
        selectedColor: primary,
        secondarySelectedColor: primary,
        labelStyle: TextStyle(
          color: onSurface,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        side: BorderSide(color: hairline, width: 0.8),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        showCheckmark: false,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return isDark ? const Color(0xFF3A3A3C) : Colors.white;
            }
            return fieldFill.withValues(alpha: isDark ? 0.7 : 0.75);
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return onSurface;
            return secondaryText;
          }),
          side: WidgetStateProperty.all(
            BorderSide(color: hairline, width: 0.7),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          textStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return systemGreen;
          return isDark ? const Color(0xFF39393D) : const Color(0xFFE5E5EA);
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? const Color(0xFF242426) : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: hairline, width: 0.8),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            isDark ? const Color(0xFF2C2C2E) : const Color(0xFF1C1C1E),
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      textTheme: base.textTheme.copyWith(
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          color: onSurface,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: onSurface,
        ),
        titleSmall: base.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: onSurface,
        ),
      ),
    );
  }
}

/// Floating iOS 26 Liquid Glass tab bar with blur, specular border, and pill indicator.
class LiquidGlassTabItem {
  const LiquidGlassTabItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class LiquidGlassTabBar extends StatelessWidget {
  const LiquidGlassTabBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.items,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<LiquidGlassTabItem> items;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final inactive =
        isDark ? const Color(0xFFAEAEB2) : const Color(0xFF3C3C43).withValues(alpha: 0.72);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        bottomInset > 0 ? bottomInset : IosDesignTheme.tabBarMinBottomMargin,
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
            child: Container(
              height: IosDesignTheme.tabBarHeight,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1C1C1E).withValues(alpha: 0.76)
                    : Colors.white.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.18)
                      : Colors.white.withValues(alpha: 0.9),
                  width: 1.0,
                ),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: _TabPill(
                        item: items[i],
                        selected: i == selectedIndex,
                        primary: primary,
                        inactive: inactive,
                        isDark: isDark,
                        onTap: () => onSelected(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.item,
    required this.selected,
    required this.primary,
    required this.inactive,
    required this.isDark,
    required this.onTap,
  });

  final LiquidGlassTabItem item;
  final bool selected;
  final Color primary;
  final Color inactive;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          color: selected
              ? (isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : primary.withValues(alpha: 0.11))
              : Colors.transparent,
        ),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? item.selectedIcon : item.icon,
              size: 21,
              color: selected ? primary : inactive,
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? primary : inactive,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// Subtle status pill styled after modern iOS badges.
class IosStatusBadge extends StatelessWidget {
  const IosStatusBadge({
    super.key,
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: color,
          letterSpacing: -0.1,
        ),
      ),
    );
  }
}

/// Modern blue glass summary card for key metrics (e.g. open invoices).
class IosHeroGradientCard extends StatelessWidget {
  const IosHeroGradientCard({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.55, 1.0],
          colors: isDark
              ? const [Color(0xFF0B6EF6), Color(0xFF0742A8), Color(0xFF092869)]
              : const [Color(0xFF168BFF), Color(0xFF0A6CE6), Color(0xFF004BB5)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A6CE6).withValues(alpha: isDark ? 0.34 : 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.24),
          width: 0.9,
        ),
      ),
      padding: const EdgeInsets.all(20),
      child: child,
    );
  }
}
