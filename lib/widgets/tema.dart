import 'package:material_ui/material_ui.dart';

/// Cores do Realfy (mesma paleta do protótipo), com tema claro e escuro.
@immutable
class Cores extends ThemeExtension<Cores> {
  final Color bg, surface, ink, muted, line, accent, accentInk, accentSoft, fig, warn, warnSoft, ok, okSoft;
  const Cores({
    required this.bg,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.line,
    required this.accent,
    required this.accentInk,
    required this.accentSoft,
    required this.fig,
    required this.warn,
    required this.warnSoft,
    required this.ok,
    required this.okSoft,
  });

  static const claro = Cores(
    bg: Color(0xFFF3F5F4),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF18201E),
    muted: Color(0xFF5B6865),
    line: Color(0xFFD6DEDB),
    accent: Color(0xFF0D7A6B),
    accentInk: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFE0F1ED),
    fig: Color(0xFF15302B),
    warn: Color(0xFFB4471B),
    warnSoft: Color(0xFFFBE9E1),
    ok: Color(0xFF1F7A3A),
    okSoft: Color(0xFFE2F3E6),
  );
  static const escuro = Cores(
    bg: Color(0xFF111816),
    surface: Color(0xFF19221F),
    ink: Color(0xFFE7EEEC),
    muted: Color(0xFF9AAAA6),
    line: Color(0xFF2C3935),
    accent: Color(0xFF4CC4AE),
    accentInk: Color(0xFF0B1A17),
    accentSoft: Color(0xFF1D332E),
    fig: Color(0xFFD9EBE6),
    warn: Color(0xFFF08A5D),
    warnSoft: Color(0xFF3A2219),
    ok: Color(0xFF5FCF7F),
    okSoft: Color(0xFF18301F),
  );

  @override
  Cores copyWith() => this;
  @override
  Cores lerp(ThemeExtension<Cores>? other, double t) => t < .5 ? this : (other as Cores);
}

extension CoresCtx on BuildContext {
  Cores get cores => Theme.of(this).extension<Cores>()!;
}

ThemeData temaRealfy(Cores c, Brightness b) {
  final base = ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: ColorScheme.fromSeed(seedColor: c.accent, brightness: b, primary: c.accent, onPrimary: c.accentInk, surface: c.surface),
    scaffoldBackgroundColor: c.bg,
    extensions: [c],
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.bg,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c.accent, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 46),
        foregroundColor: c.ink,
        side: BorderSide(color: c.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: c.surface, indicatorColor: c.accentSoft, height: 66),
    dividerColor: c.line,
  );
}
