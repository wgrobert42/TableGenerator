import 'package:material_ui/material_ui.dart';

/// Colores del diseño: blanco y negro con un solo acento menta.
abstract final class Tinta {
  static const fondo = Color(0xFFFFFFFF);
  static const superficie = Color(0xFFF2F2EF);
  static const linea = Color(0xFFE3E3DF);
  static const texto = Color(0xFF000000);
  static const secundario = Color(0xFF6B6B67);

  /// Único acento: progreso, completado y cámara.
  static const menta = Color(0xFF19D3A2);

  /// Solo para datos dudosos.
  static const ambar = Color(0xFFFFB547);

  /// Solo para borrar.
  static const rojo = Color(0xFFFF4D43);
}

const fuente = 'Geist';

ThemeData temaPartidas() {
  const esquema = ColorScheme(
    brightness: Brightness.light,
    primary: Tinta.texto,
    onPrimary: Tinta.fondo,
    secondary: Tinta.menta,
    onSecondary: Tinta.texto,
    tertiary: Tinta.ambar,
    onTertiary: Tinta.texto,
    error: Tinta.rojo,
    onError: Tinta.fondo,
    surface: Tinta.fondo,
    onSurface: Tinta.texto,
    onSurfaceVariant: Tinta.secundario,
    surfaceContainerHighest: Tinta.superficie,
    surfaceContainerHigh: Tinta.superficie,
    surfaceContainer: Tinta.superficie,
    surfaceContainerLow: Tinta.fondo,
    surfaceContainerLowest: Tinta.fondo,
    outline: Tinta.linea,
    outlineVariant: Tinta.linea,
    inverseSurface: Tinta.texto,
    onInverseSurface: Tinta.fondo,
    inversePrimary: Tinta.menta,
    surfaceTint: Colors.transparent,
  );
  final redondo12 = BorderRadius.circular(12);
  final redondo14 = BorderRadius.circular(14);
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: esquema,
    fontFamily: fuente,
    scaffoldBackgroundColor: Tinta.fondo,
    splashFactory: InkSparkle.splashFactory,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: fuente,
      bodyColor: Tinta.texto,
      displayColor: Tinta.texto,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Tinta.fondo,
      foregroundColor: Tinta.texto,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontFamily: fuente,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Tinta.texto),
    ),
    cardTheme: CardThemeData(
      color: Tinta.fondo,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Tinta.linea),
      ),
    ),
    dividerTheme: const DividerThemeData(color: Tinta.linea, thickness: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Tinta.texto,
        foregroundColor: Tinta.fondo,
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: redondo14),
        textStyle: const TextStyle(
            fontFamily: fuente, fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Tinta.texto,
        minimumSize: const Size(48, 52),
        side: const BorderSide(color: Tinta.linea),
        shape: RoundedRectangleBorder(borderRadius: redondo14),
        textStyle: const TextStyle(
            fontFamily: fuente, fontSize: 16, fontWeight: FontWeight.w500),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Tinta.texto,
        textStyle: const TextStyle(
            fontFamily: fuente, fontSize: 15, fontWeight: FontWeight.w500),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Tinta.superficie,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      labelStyle: const TextStyle(color: Tinta.secundario),
      floatingLabelStyle: const TextStyle(color: Tinta.texto),
      border: OutlineInputBorder(
          borderRadius: redondo12, borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
          borderRadius: redondo12, borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
          borderRadius: redondo12,
          borderSide: const BorderSide(color: Tinta.texto, width: 1.2)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Tinta.texto,
      contentTextStyle: const TextStyle(
          fontFamily: fuente, fontSize: 15, color: Tinta.fondo),
      actionTextColor: Tinta.menta,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: redondo12),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Tinta.fondo,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Tinta.linea,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Tinta.fondo,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Tinta.menta,
      linearTrackColor: Tinta.linea,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Tinta.fondo,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: redondo14, side: const BorderSide(color: Tinta.linea)),
    ),
  );
}
