import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Colores de marca que no cambian entre el modo claro y el oscuro.
class AppColors {
  static const Color navy = Color(0xFF0B1E3C);
  static const Color navyDark = Color(0xFF071530);
  static const Color green = Color(0xFF2FA84F);

  /// Degradado de la acción principal (celeste → índigo), tomado de la
  /// plantilla minimalista que eligió el equipo.
  static const Color gradientStart = Color(0xFF34C8E8);
  static const Color gradientEnd = Color(0xFF4E4AF2);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment(-0.25, -1),
    end: Alignment(0.25, 1.2),
    colors: [gradientStart, gradientEnd],
  );
}

/// Color propio de cada sección: los iconos de color de la barra inferior,
/// los accesos rápidos y los menús.
enum AppSection {
  dashboard(Color(0xFF7C6CFF)),
  invoices(Color(0xFF3B8CFF)),
  clients(Color(0xFFFF9F43)),
  products(Color(0xFF1FBFA2)),
  profile(Color(0xFFFF6B9A)),
  verify(Color(0xFF2EBD6E)),
  map(Color(0xFFFF8A3D)),
  news(Color(0xFF4C7DFF)),
  forum(Color(0xFF9B6CFF)),
  videos(Color(0xFFFF5A5F)),
  company(Color(0xFF0EA5B7)),
  rates(Color(0xFFE59E0B)),
  account(Color(0xFF64748B));

  final Color color;

  const AppSection(this.color);
}

/// Valores del estilo «en relieve» que dependen del modo claro u oscuro.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color background;
  final Color surface;
  final Color surfaceEnd;
  final Color field;
  final Color shadowDark;
  final Color shadowLight;
  final Color text;
  final Color muted;
  final Color success;
  final Color successBg;
  final Color warning;
  final Color warningBg;
  final Color danger;
  final Color dangerBg;

  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceEnd,
    required this.field,
    required this.shadowDark,
    required this.shadowLight,
    required this.text,
    required this.muted,
    required this.success,
    required this.successBg,
    required this.warning,
    required this.warningBg,
    required this.danger,
    required this.dangerBg,
  });

  static const light = AppPalette(
    background: Color(0xFFEDF0F5),
    surface: Color(0xFFF5F7FA),
    surfaceEnd: Color(0xFFF5F7FA),
    field: Color(0xFFE2E7EE),
    shadowDark: Color(0xFFC5CEDB),
    shadowLight: Color(0xFFFFFFFF),
    text: Color(0xFF141B2B),
    muted: Color(0xFF657084),
    success: Color(0xFF15803D),
    successBg: Color(0xFFDCF3E4),
    warning: Color(0xFF8A5A00),
    warningBg: Color(0xFFFFF0D2),
    danger: Color(0xFFC62828),
    dangerBg: Color(0xFFFDE3E3),
  );

  static const dark = AppPalette(
    background: Color(0xFF242C3B),
    surface: Color(0xFF353D50),
    surfaceEnd: Color(0xFF2A3242),
    field: Color(0xFF1D2431),
    shadowDark: Color(0xFF181D27),
    shadowLight: Color(0xFF38445A),
    text: Color(0xFFFFFFFF),
    muted: Color(0xFFA4ABBA),
    success: Color(0xFF4ADE80),
    successBg: Color(0x2934C778),
    warning: Color(0xFFFBBF24),
    warningBg: Color(0x29FBBF24),
    danger: Color(0xFFF87171),
    dangerBg: Color(0x29F87171),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ?? light;

  bool get isDark => background.computeLuminance() < 0.2;

  /// Relleno de las tarjetas: plano en claro y con un leve degradado en
  /// oscuro, como en la plantilla.
  Gradient get surfaceGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [surface, surfaceEnd],
  );

  /// Sombra doble de un elemento en relieve: luz arriba a la izquierda y
  /// sombra abajo a la derecha.
  List<BoxShadow> raised({double depth = 1}) => [
    BoxShadow(
      color: shadowLight.withValues(alpha: isDark ? 0.55 : 1),
      offset: Offset(-4 * depth, -4 * depth),
      blurRadius: 12 * depth,
    ),
    BoxShadow(
      color: shadowDark.withValues(alpha: isDark ? 0.9 : 0.85),
      offset: Offset(5 * depth, 6 * depth),
      blurRadius: 16 * depth,
    ),
  ];

  /// Sombra larga bajo el botón degradado.
  List<BoxShadow> get glow => [
    BoxShadow(
      color: (isDark ? shadowDark : AppColors.gradientEnd).withValues(
        alpha: isDark ? 0.9 : 0.32,
      ),
      offset: const Offset(0, 12),
      blurRadius: 26,
      spreadRadius: -4,
    ),
  ];

  SystemUiOverlayStyle get overlayStyle =>
      isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      background: c(background, other.background),
      surface: c(surface, other.surface),
      surfaceEnd: c(surfaceEnd, other.surfaceEnd),
      field: c(field, other.field),
      shadowDark: c(shadowDark, other.shadowDark),
      shadowLight: c(shadowLight, other.shadowLight),
      text: c(text, other.text),
      muted: c(muted, other.muted),
      success: c(success, other.success),
      successBg: c(successBg, other.successBg),
      warning: c(warning, other.warning),
      warningBg: c(warningBg, other.warningBg),
      danger: c(danger, other.danger),
      dangerBg: c(dangerBg, other.dangerBg),
    );
  }
}

/// Temas claro y oscuro. La app usa el modo del teléfono
/// (`ThemeMode.system`).
class AppTheme {
  static ThemeData get light => _build(AppPalette.light, Brightness.light);

  static ThemeData get dark => _build(AppPalette.dark, Brightness.dark);

  static ThemeData _build(AppPalette p, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final primary = isDark ? const Color(0xFF5AA8F5) : const Color(0xFF3F5FEA);
    final radius14 = BorderRadius.circular(14);

    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.gradientEnd,
          brightness: brightness,
        ).copyWith(
          primary: primary,
          onPrimary: Colors.white,
          secondary: p.success,
          surface: p.surface,
          onSurface: p.text,
          outline: p.muted,
          outlineVariant: p.shadowDark,
          error: p.danger,
          errorContainer: p.dangerBg,
          onErrorContainer: p.danger,
          surfaceContainerHighest: p.field,
          surfaceTint: Colors.transparent,
        );

    final textTheme =
        (isDark
                ? Typography.material2021().white
                : Typography.material2021().black)
            .apply(bodyColor: p.text, displayColor: p.text)
            .copyWith(
              headlineSmall: TextStyle(
                fontWeight: FontWeight.w800,
                height: 1.1,
                letterSpacing: -0.5,
                fontSize: 26,
                color: p.text,
              ),
              titleLarge: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 20,
                color: p.text,
              ),
              bodyLarge: TextStyle(fontSize: 15, height: 1.4, color: p.text),
            );

    // Botón principal: degradado con un borde claro fino y sombra larga.
    Widget gradientBackground(
      BuildContext context,
      Set<WidgetState> states,
      Widget? child,
    ) {
      final disabled = states.contains(WidgetState.disabled);
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius14,
          gradient: disabled ? null : AppColors.primaryGradient,
          color: disabled ? p.field : null,
          border: Border.all(
            color: Colors.white.withValues(alpha: disabled ? 0 : 0.35),
            width: 1.2,
          ),
          boxShadow: disabled ? null : p.glow,
        ),
        child: child,
      );
    }

    // Botón secundario: superficie en relieve, sin borde.
    Widget raisedBackground(
      BuildContext context,
      Set<WidgetState> states,
      Widget? child,
    ) {
      final pressed = states.contains(WidgetState.pressed);
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius14,
          color: p.surface,
          boxShadow: pressed ? null : p.raised(depth: 0.7),
        ),
        child: child,
      );
    }

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      dividerColor: p.shadowDark.withValues(alpha: 0.6),
      extensions: [p],
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: p.overlayStyle,
        titleTextStyle: TextStyle(
          color: p.text,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        margin: const EdgeInsets.symmetric(vertical: 6),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.muted,
        textColor: p.text,
        subtitleTextStyle: TextStyle(color: p.muted, fontSize: 13),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.field,
        labelStyle: TextStyle(color: p.muted),
        hintStyle: TextStyle(color: p.muted),
        prefixIconColor: p.muted,
        suffixIconColor: p.muted,
        border: OutlineInputBorder(
          borderRadius: radius14,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius14,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius14,
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius14,
          borderSide: BorderSide(color: p.danger, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius14,
          borderSide: BorderSide(color: p.danger, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? p.muted : Colors.white,
          ),
          overlayColor: WidgetStatePropertyAll(
            Colors.white.withValues(alpha: 0.12),
          ),
          elevation: const WidgetStatePropertyAll(0),
          minimumSize: const WidgetStatePropertyAll(Size.fromHeight(54)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              letterSpacing: 0.2,
            ),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: radius14),
          ),
          backgroundBuilder: gradientBackground,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? p.muted : primary,
          ),
          side: const WidgetStatePropertyAll(BorderSide.none),
          minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 18),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: radius14),
          ),
          backgroundBuilder: raisedBackground,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.surface : p.field,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? primary : p.muted,
          ),
          side: const WidgetStatePropertyAll(BorderSide.none),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontWeight: FontWeight.w600),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.field,
        selectedColor: primary.withValues(alpha: 0.18),
        side: BorderSide.none,
        labelStyle: TextStyle(color: p.text, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: radius14),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? const Color(0xFF3A4459) : AppColors.navy,
        contentTextStyle: const TextStyle(color: Colors.white),
        actionTextColor: AppColors.gradientStart,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: radius14),
      ),
    );
  }
}
