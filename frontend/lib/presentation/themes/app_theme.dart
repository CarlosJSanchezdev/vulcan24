import 'package:flutter/material.dart';

/// Paleta de marca.
///
/// Los colores de acento se usan como **color de texto e icono** sobre fondos
/// claros (blanco, `surface` o el mismo color al 8-10% de opacidad), por lo que
/// deben cumplir WCAG 2.2 AA 1.4.3 (>= 4.5:1 en texto normal, >= 3:1 en texto
/// grande e iconos). Los valores anotados están medidos, no estimados.
class AppColors {
  static const primary = Color(0xFF085FFF); // 5.13:1 sobre blanco
  static const primaryLight = Color(0xFFE3F2FD);
  static const secondary = Color(0xFFC2410C); // 5.18:1 sobre blanco (antes #FF6F00 -> 2.79)
  static const secondaryLight = Color(0xFFFFF3E0);
  static const success = Color(0xFF2E7D32); // 5.13:1 sobre blanco
  static const successLight = Color(0xFFE8F5E9);
  static const successDark = Color(0xFF1B5E20); // texto sobre successLight: 7.00:1
  static const danger = Color(0xFFC62828); // 5.62:1 sobre blanco
  static const dangerLight = Color(0xFFFFEBEE);
  static const warning = Color(0xFF8F6B00); // 4.92:1 sobre blanco (antes #F9A825 -> 1.97)
  static const warningLight = Color(0xFFFFF8E1);

  /// Acentos accesibles para estados y roles. A diferencia de los `Colors.purple`
  /// / `Colors.teal` / `Colors.amber` de Material, estos sí permiten texto blanco
  /// encima (>= 4.5:1) o texto oscuro sobre su variante `*Light`.
  static const purple = Color(0xFF6A1B9A); // blanco encima: 7.06:1
  static const purpleLight = Color(0xFFF3E5F5);
  static const teal = Color(0xFF00696F); // blanco encima: 6.46:1
  static const tealLight = Color(0xFFE0F7FA);
  static const navy = Color(0xFF0B3D91); // blanco encima: 10.04:1

  /// Extremo claro del gradiente de marca (solo decorativo, siempre bajo texto blanco).
  static const primaryBright = Color(0xFF2E7BFF);

  /// Acento del FAB central de la barra inferior (paleta #10 adaptada).
  /// Blanco encima: 5.60:1; sobre surface: 5.09:1.
  static const brandAccent = Color(0xFF6C4CE0);

  /// Estrella de calificación. Es una variante oscura del ámbar de Material
  /// (`Colors.amber` da 1.63:1 y no es perceptible); 5.02:1 sobre blanco.
  static const rating = Color(0xFFB45309);

  static const surface = Color(0xFFF3F4F6); // 60% — tarjeta blanca separa 1.10:1
  static const card = Colors.white;
  static const textPrimary = Color(0xFF111827); // 16.12:1 sobre surface, 17.74:1 sobre blanco
  static const textSecondary = Color(0xFF4B5563); // 6.87:1 sobre surface, 7.56:1 sobre blanco
  static const divider = Color(0xFFEEEEEE); // decorativo: separadores de 1px

  /// Borde de tarjetas y superficies elevadas.
  ///
  /// Es decorativo: existe porque una tarjeta blanca sobre `surface` (#F3F4F6)
  /// tiene **1.10:1** (antes 1.05:1), es decir, se percibe como si no existiera. No sustituye al
  /// [inputBorder] de los campos (ese sí necesita 3:1 por WCAG 1.4.11).
  static const border = Color(0xFFE5E7EB);

  /// Borde de los campos de texto. A diferencia de [divider], este borde es la
  /// única forma de percibir el input (fondo blanco sobre scaffold #F3F4F6), así
  /// que WCAG 1.4.11 exige 3:1. #EEEEEE daba 1.16:1; #8A8A8A da 3.45:1 sobre blanco
  /// y 3.14:1 sobre surface.
  static const inputBorder = Color(0xFF8A8A8A);

  // ---------------------------------------------------------------
  // Tokens del rediseño Stitch (sobre la paleta #10). Pares
  // contenedor/on-contenedor medidos AA; `inkMuted` sustituye al gris genérico.
  // ---------------------------------------------------------------
  static const inkMuted = Color(0xFF575E70); // 5.89:1 sobre surface, 6.48:1 sobre blanco
  static const primaryContainer = Color(0xFFEFF0FF);
  static const onPrimaryContainer = Color(0xFF00297A); // 11.62:1
  static const surfaceContainer = Color(0xFFE1E2E4);
  static const onSurfaceContainer = Color(0xFF191C1E); // 13.21:1
  static const darkCard = Color(0xFF141B2B);
  /// Fondo oscuro de los modales (Stitch: #101726, opaco).
  static const scrim = Color(0xFF101726);
  static const darkCardElevated = Color(0xFF293040);
  static const onDark = Colors.white; // 17.19:1 sobre darkCard
  static const onDarkMuted = Color(0xFFA4ABBF); // 7.50:1 sobre darkCard, 7.73:1 sobre ink

  static const successContainer = Color(0xFFC5FFC8);
  static const onSuccessContainer = Color(0xFF003914); // 11.60:1
  static const warningContainer = Color(0xFFFFEEDE);
  static const onWarningContainer = Color(0xFF472A00); // 11.59:1
  static const dangerContainer = Color(0xFFFFEDEA);
  static const onDangerContainer = Color(0xFF690005); // 11.58:1

  /// Fondo detrás de la columna de la app en viewports > 448 px (escritorio).
  static const canvas = surfaceContainer;

  /// Gradiente de los bloques hero.
  ///
  /// Antes el hero usaba `[primary, primary]` (el mismo color dos veces), así que
  /// no había degradado posible. Ahora va de azul marino a azul claro de marca.
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navy, primary, primaryBright],
    stops: [0.0, 0.58, 1.0],
  );

  /// Sombra suave para tarjetas y heros. Muy contenida a propósito: en el estilo
  /// limpio la separación la da el borde, no la sombra.
  static List<BoxShadow> get softShadow => const [
        BoxShadow(
          color: Color(0x0A101828), // rgba(16,24,40,.04)
          blurRadius: 2,
          offset: Offset(0, 1),
        ),
      ];

  /// Sombra con tinte de marca, solo para el hero y el botón principal.
  static List<BoxShadow> get brandShadow => const [
        BoxShadow(
          color: Color(0x47085FFF), // rgba(8,95,255,.28)
          blurRadius: 26,
          offset: Offset(0, 10),
        ),
      ];

  /// Sombra de la barra de navegación flotante (shadow-lg).
  static List<BoxShadow> get navShadow => const [
        BoxShadow(
          color: Color(0x1A101828),
          blurRadius: 18,
          offset: Offset(0, 8),
        ),
      ];

  /// Sombra de hojas/modales centrados (shadow-2xl).
  static List<BoxShadow> get sheetShadow => const [
        BoxShadow(
          color: Color(0x33101828),
          blurRadius: 32,
          offset: Offset(0, 12),
        ),
      ];
}

/// Radios del sistema. Usar estos en vez de números sueltos.
class AppRadius {
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;

  /// Regla de forma del rediseño: acciones = pill, tarjetas/inputs = 20,
  /// tiles de icono = 16, hojas/modales = 24, checkbox/radio = 12.
  static const card = 20.0;
  static const input = 20.0;
  static const sheet = 24.0;
  static const tile = 16.0;
  static const pill = 9999.0;

  static BorderRadius get smAll => BorderRadius.circular(sm);
  static BorderRadius get mdAll => BorderRadius.circular(md);
  static BorderRadius get lgAll => BorderRadius.circular(lg);
  static BorderRadius get xlAll => BorderRadius.circular(xl);
  static BorderRadius get cardAll => BorderRadius.circular(card);
  static BorderRadius get inputAll => BorderRadius.circular(input);
  static BorderRadius get sheetAll => BorderRadius.circular(sheet);
  static BorderRadius get tileAll => BorderRadius.circular(tile);
  static BorderRadius get pillAll => BorderRadius.circular(pill);
}

/// Escala de espaciado (múltiplos de 4). Usar estos en vez de números sueltos.
class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

/// Escala tipográfica del sistema (5 roles).
///
/// Antes cada pantalla elegía sus tamaños (22, 18, 16, 15, 14, 13, 12…) y el
/// resultado se desalineaba entre pantallas. Aquí quedan fijados y el resto de la
/// app los consume con `Theme.of(context).textTheme.*`.
class AppTypography {
  static const _display = 'WixMadeforDisplay';
  static const _body = 'InstrumentSans';
  static const _mono = 'SplineSansMono';

  // Roles del rediseño Stitch (escala móvil: la columna de la app es máx. 448 px).
  static const displayLg = TextStyle(
    fontFamily: _display, fontSize: 28, fontWeight: FontWeight.w700,
    letterSpacing: -0.5, height: 34 / 28,
  );
  static const headlineLg = TextStyle(
    fontFamily: _display, fontSize: 22, fontWeight: FontWeight.w700,
    letterSpacing: -0.3, height: 28 / 22,
  );
  static const headlineMd = TextStyle(
    fontFamily: _display, fontSize: 18, fontWeight: FontWeight.w600,
    letterSpacing: -0.2, height: 24 / 18,
  );
  static const titleMd = TextStyle(
    fontFamily: _body, fontSize: 16, fontWeight: FontWeight.w600,
    letterSpacing: -0.1, height: 22 / 16,
  );
  static const bodyMd = TextStyle(
    fontFamily: _body, fontSize: 14, fontWeight: FontWeight.w400, height: 20 / 14,
  );
  static const bodySm = TextStyle(
    fontFamily: _body, fontSize: 13, fontWeight: FontWeight.w400, height: 18 / 13,
  );
  static const labelLg = TextStyle(
    fontFamily: _body, fontSize: 14, fontWeight: FontWeight.w600, height: 18 / 14,
  );
  static const labelSm = TextStyle(
    fontFamily: _body, fontSize: 12, fontWeight: FontWeight.w600,
    letterSpacing: 0.2, height: 16 / 12,
  );
  static const monoSm = TextStyle(
    fontFamily: _mono, fontSize: 12, fontWeight: FontWeight.w500,
    letterSpacing: 0.4, height: 16 / 12,
  );

  // Nombres heredados (pantallas aún sin rediseñar). Conservan valores/color
  // anteriores para no romper el árbol existente; solo adoptan las familias.
  static const display = TextStyle(
    fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.4, height: 1.25,
    color: AppColors.textPrimary, fontFamily: _display,
  );
  static const title = TextStyle(
    fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.2, height: 1.3,
    color: AppColors.textPrimary, fontFamily: _display,
  );
  static const item = TextStyle(
    fontSize: 15, fontWeight: FontWeight.w600, height: 1.35,
    color: AppColors.textPrimary, fontFamily: _body,
  );
  static const body = TextStyle(
    fontSize: 13, fontWeight: FontWeight.w400, height: 1.5,
    color: AppColors.textSecondary, fontFamily: _body,
  );
  static const label = TextStyle(
    fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.4, height: 1.3,
    color: AppColors.textSecondary, fontFamily: _body,
  );

  static TextTheme get textTheme => const TextTheme(
        headlineMedium: display,
        titleLarge: title,
        titleMedium: item,
        bodyMedium: bodyMd,
        bodySmall: bodySm,
        labelLarge: labelLg,
        labelSmall: labelSm,
      );
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'InstrumentSans',
      scaffoldBackgroundColor: AppColors.surface,
      textTheme: AppTypography.textTheme,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.light,
        primary: AppColors.primary,
        secondary: AppColors.secondary,
        surface: AppColors.surface,
        error: AppColors.danger,
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        elevation: 0,
        // La AppBar se separa del contenido por su color + borde inferior, no por
        // sombra. `surfaceTintColor` transparente evita el tinte de M3 que la
        // teñiría al hacer scroll.
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        toolbarHeight: 64,
        shape: Border(bottom: BorderSide(color: AppColors.divider)),
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
      cardTheme: CardTheme(
        elevation: 0,
        color: AppColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          // El borde es lo que hace visible la tarjeta sobre `surface`.
          side: const BorderSide(color: AppColors.border),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 14,
        ),
        labelStyle: const TextStyle(color: AppColors.textSecondary),
        hintStyle: const TextStyle(color: AppColors.textSecondary),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          elevation: 0,
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          textStyle: AppTypography.labelLg,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          side: const BorderSide(color: AppColors.primary, width: 1.5),
          foregroundColor: AppColors.primary,
          textStyle: AppTypography.labelLg,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        labelStyle: AppTypography.labelSm,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        side: BorderSide.none,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        thickness: 1,
        space: 1,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.secondary,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        ),
        showDragHandle: true,
      ),
      dialogTheme: DialogTheme(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sheet),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xs,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
      ),
    );
  }
}
