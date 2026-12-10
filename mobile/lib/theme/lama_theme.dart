import 'package:material_ui/material_ui.dart';
import 'package:lama_mobile/models/lama_models.dart';

/// App version matching root `LAMA/package.json` (`AGENTS.md` §6.18).
const String kLamaAppVersion = '2.5.0';

/// Official Changelog URL matching the web client (`AGENTS.md` §6.18).
const String kLamaChangelogUrl =
    'https://github.com/cniweb/LAMA/blob/main/CHANGELOG.md';

/// Core color tokens inspired by the LAMA web app (`frontend/src/**`).
abstract final class LamaColors {
  // Felt table greens (`frontend/src/index.css`)
  static const Color feltBase = Color(0xFF0F3823);
  static const Color feltDotLight = Color(0xFF165B38);
  static const Color feltDotDark = Color(0xFF11442A);
  static const Color feltVignette = Color(0xFF071E12);

  // Dark slate surfaces
  static const Color slate950 = Color(0xFF020617);
  static const Color slate900 = Color(0xFF0F172A);
  static const Color slate800 = Color(0xFF1E293B);
  static const Color slate700 = Color(0xFF334155);
  static const Color slate600 = Color(0xFF475569);
  static const Color slate500 = Color(0xFF64748B);
  static const Color slate400 = Color(0xFF94A3B8);
  static const Color slate300 = Color(0xFFCBD5E1);
  static const Color slate200 = Color(0xFFE2E8F0);
  static const Color slate100 = Color(0xFFF1F5F9);

  // Brand accents
  static const Color amber500 = Color(0xFFF59E0B);
  static const Color amber400 = Color(0xFFFBBF24);
  static const Color amber300 = Color(0xFFFCD34D);
  static const Color yellow300 = Color(0xFFFDE047);
  static const Color yellow500 = Color(0xFFEAB308);
  static const Color playableGlow = Color(0xFFFACC15);

  static const Color emerald600 = Color(0xFF059669);
  static const Color emerald500 = Color(0xFF10B981);
  static const Color emerald400 = Color(0xFF34D399);
  static const Color emerald300 = Color(0xFF6EE7B7);
  static const Color emerald950 = Color(0xFF022C22);
  static const Color teal500 = Color(0xFF14B8A6);
  static const Color teal400 = Color(0xFF2DD4BF);

  static const Color pink500 = Color(0xFFEC4899);
  static const Color pink400 = Color(0xFFF472B6);
  static const Color pink300 = Color(0xFFF9A8D4);
  static const Color pink950 = Color(0xFF500724);

  static const Color rose600 = Color(0xFFE11D48);
  static const Color rose500 = Color(0xFFF43F5E);
  static const Color rose400 = Color(0xFFFB7185);
  static const Color rose300 = Color(0xFFFDA4AF);
  static const Color rose950 = Color(0xFF4C0519);

  static const Color blue600 = Color(0xFF2563EB);
  static const Color blue400 = Color(0xFF60A5FA);
  static const Color blue100 = Color(0xFFDBEAFE);

  // Card back indigo
  static const Color indigo950 = Color(0xFF1E1B4B);
  static const Color indigo900 = Color(0xFF312E81);
  static const Color indigo400 = Color(0xFF818CF8);
  static const Color indigo300 = Color(0xFFA5B4FC);
}

/// Visual palette for a single [CardValue], matching `CARD_STYLES` in `Card.tsx`.
@immutable
class CardVisualStyle {
  const CardVisualStyle({
    required this.background,
    required this.foreground,
    required this.border,
    this.badgeBackground,
  });

  final Color background;
  final Color foreground;
  final Color border;
  final Color? badgeBackground;
}

/// Exhaustive visual mapping for all 18 [CardValue] variants (`AGENTS.md` §6.19, §6.21).
CardVisualStyle cardVisualStyleFor(CardValue value) {
  return switch (value) {
    CardValue.n1 || CardValue.plus1 => const CardVisualStyle(
        background: Color(0xFFFEF9C3), // yellow-100
        foreground: Color(0xFF92400E), // amber-800
        border: Color(0xFFFCD34D), // amber-300
      ),
    CardValue.n2 || CardValue.plus2 => const CardVisualStyle(
        background: Color(0xFFFFEDD5), // orange-100
        foreground: Color(0xFF9A3412), // orange-800
        border: Color(0xFFFDBA74), // orange-300
      ),
    CardValue.n3 || CardValue.plus3 => const CardVisualStyle(
        background: Color(0xFFFFE4E6), // rose-100
        foreground: Color(0xFF9F1239), // rose-800
        border: Color(0xFFFDA4AF), // rose-300
      ),
    CardValue.n4 || CardValue.plus4 => const CardVisualStyle(
        background: Color(0xFFF3E8FF), // purple-100
        foreground: Color(0xFF6B21A8), // purple-800
        border: Color(0xFFD8B4FE), // purple-300
      ),
    CardValue.n5 || CardValue.plus5 => const CardVisualStyle(
        background: Color(0xFFDBEAFE), // blue-100
        foreground: Color(0xFF1E40AF), // blue-800
        border: Color(0xFF93C5FD), // blue-300
      ),
    CardValue.n6 || CardValue.plus6 => const CardVisualStyle(
        background: Color(0xFFD1FAE5), // emerald-100
        foreground: Color(0xFF065F46), // emerald-800
        border: Color(0xFF6EE7B7), // emerald-300
      ),
    CardValue.lama => const CardVisualStyle(
        background: Color(0xFFFCD34D), // amber-300
        foreground: Color(0xFF451A03), // amber-950
        border: Color(0xFFF59E0B), // amber-500
        badgeBackground: Color(0x33F59E0B),
      ),
    CardValue.pinkLama => const CardVisualStyle(
        background: Color(0xFFF9A8D4), // pink-300
        foreground: Color(0xFF500724), // pink-950
        border: Color(0xFFEC4899), // pink-500
        badgeBackground: Color(0x4DEC4899),
      ),
    CardValue.goldenLama => const CardVisualStyle(
        background: Color(0xFFFBBF24), // amber-400
        foreground: Color(0xFF451A03), // amber-950
        border: Color(0xFFCA8A04), // yellow-600
        badgeBackground: Color(0x4DCA8A04),
      ),
    CardValue.skip => const CardVisualStyle(
        background: Color(0xFFFECACA), // red-200
        foreground: Color(0xFF7F1D1D), // red-900
        border: Color(0xFFF87171), // red-400
        badgeBackground: Color(0x1F000000),
      ),
    CardValue.drawTwo => const CardVisualStyle(
        background: Color(0xFFA5F3FC), // cyan-200
        foreground: Color(0xFF164E63), // cyan-900
        border: Color(0xFF22D3EE), // cyan-400
        badgeBackground: Color(0x1F000000),
      ),
    CardValue.gift => const CardVisualStyle(
        background: Color(0xFFF5D0FE), // fuchsia-200
        foreground: Color(0xFF701A75), // fuchsia-900
        border: Color(0xFFE879F9), // fuchsia-400
        badgeBackground: Color(0x1F000000),
      ),
  };
}

/// Application Material 3 theme tailored for LAMA's dark-slate & felt-table aesthetic.
abstract final class LamaTheme {
  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      primary: LamaColors.emerald500,
      onPrimary: LamaColors.slate950,
      secondary: LamaColors.amber400,
      onSecondary: LamaColors.slate950,
      tertiary: LamaColors.pink400,
      surface: LamaColors.slate900,
      onSurface: LamaColors.slate100,
      error: LamaColors.rose500,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: LamaColors.feltBase,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: LamaColors.slate900,
        contentTextStyle: const TextStyle(
          color: LamaColors.slate100,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: LamaColors.slate700),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: LamaColors.slate900,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: LamaColors.slate700),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: LamaColors.slate900,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: LamaColors.slate950,
        hintStyle: const TextStyle(
          color: LamaColors.slate500,
          fontWeight: FontWeight.w600,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: LamaColors.slate700),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: LamaColors.amber400, width: 1.8),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}

/// Renders the signature LAMA green felt table background (`frontend/src/index.css`).
class FeltTableBackground extends StatelessWidget {
  const FeltTableBackground({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _FeltPatternPainter(),
      child: child,
    );
  }
}

class _FeltPatternPainter extends CustomPainter {
  const _FeltPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bgPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 1.05,
        colors: const [
          Color(0xFF13462C),
          LamaColors.feltBase,
          LamaColors.feltVignette,
        ],
        stops: const [0.0, 0.68, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    const step = 48.0;
    final lightDot = Paint()..color = LamaColors.feltDotLight.withAlpha(115);
    final darkDot = Paint()..color = LamaColors.feltDotDark.withAlpha(115);

    for (double y = 0; y <= size.height + step; y += step) {
      for (double x = 0; x <= size.width + step; x += step) {
        canvas.drawCircle(Offset(x, y), 3.6, lightDot);
        canvas.drawCircle(Offset(x + step * 0.5, y + step * 0.5), 3.6, darkDot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FeltPatternPainter oldDelegate) => false;
}
