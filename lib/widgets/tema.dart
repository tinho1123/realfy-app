import 'package:material_ui/material_ui.dart';

/// Identidade visual do Realfy: verde sobre branco, com modo escuro.
@immutable
class Cores extends ThemeExtension<Cores> {
  final Color bg, surface, surface2, ink, muted, line, accent, accentInk, accentSoft, accentDeep, fig, warn, warnSoft, ok, okSoft, sombra;
  const Cores({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.ink,
    required this.muted,
    required this.line,
    required this.accent,
    required this.accentInk,
    required this.accentSoft,
    required this.accentDeep,
    required this.fig,
    required this.warn,
    required this.warnSoft,
    required this.ok,
    required this.okSoft,
    required this.sombra,
  });

  static const claro = Cores(
    bg: Color(0xFFF6F8F7),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF0F4F2),
    ink: Color(0xFF0F1A14),
    muted: Color(0xFF627069),
    line: Color(0xFFE2E8E5),
    accent: Color(0xFF14A04B),
    accentInk: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFE5F6EC),
    accentDeep: Color(0xFF0B6B32),
    fig: Color(0xFF15301F),
    warn: Color(0xFFC2410C),
    warnSoft: Color(0xFFFFEDE3),
    ok: Color(0xFF14A04B),
    okSoft: Color(0xFFE5F6EC),
    sombra: Color(0x140F1A14),
  );
  static const escuro = Cores(
    bg: Color(0xFF0B110E),
    surface: Color(0xFF151D18),
    surface2: Color(0xFF1C2620),
    ink: Color(0xFFEAF2ED),
    muted: Color(0xFF94A39B),
    line: Color(0xFF26322B),
    accent: Color(0xFF34D17A),
    accentInk: Color(0xFF06150C),
    accentSoft: Color(0xFF173324),
    accentDeep: Color(0xFF7BE5A8),
    fig: Color(0xFFD7EBDF),
    warn: Color(0xFFFF8A4C),
    warnSoft: Color(0xFF3A2216),
    ok: Color(0xFF34D17A),
    okSoft: Color(0xFF173324),
    sombra: Color(0x00000000),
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
    colorScheme: ColorScheme.fromSeed(
      seedColor: c.accent,
      brightness: b,
      primary: c.accent,
      onPrimary: c.accentInk,
      surface: c.surface,
      onSurface: c.ink,
    ),
    scaffoldBackgroundColor: c.bg,
    extensions: [c],
  );
  final r12 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink),
    appBarTheme: AppBarTheme(backgroundColor: c.bg, foregroundColor: c.ink, elevation: 0, scrolledUnderElevation: 0, centerTitle: false),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface2,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.accent, width: 2),
      ),
      labelStyle: TextStyle(color: c.muted),
      hintStyle: TextStyle(color: c.muted.withValues(alpha: .7)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: r12,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        foregroundColor: c.ink,
        side: BorderSide(color: c.line, width: 1.5),
        shape: r12,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.accent,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      indicatorColor: c.accentSoft,
      height: 68,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? c.ink : c.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? c.accentDeep : c.muted)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.surface2,
      selectedColor: c.accentSoft,
      side: BorderSide.none,
      shape: StadiumBorder(),
      labelStyle: TextStyle(color: c.ink),
    ),
    dividerColor: c.line,
    dividerTheme: DividerThemeData(color: c.line, space: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.ink,
      contentTextStyle: TextStyle(color: c.surface),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: c.surface, showDragHandle: true),
  );
}
