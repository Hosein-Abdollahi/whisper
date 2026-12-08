import 'package:flutter/material.dart';

/// Colours and text styles shared by every screen.
class V {
  static const black = Color(0xFF050304);
  static const obsidian = Color(0xFF1A080C);
  static const maroon = Color(0xFF3D0B14);
  static const wine = Color(0xFF2A0B12);
  static const deepCrimson = Color(0xFF6E0F1F);
  static const crimson = Color(0xFFA3172D);
  static const crimsonLight = Color(0xFFD4485A);
  static const silver = Color(0xFF8F8A92);
  static const bone = Color(0xFFEADFD0);
  static const boneBright = Color(0xFFF2ECE2);
  static const muted = Color(0xFFA99CA0);
  static const soft = Color(0xFFC9BFC1);

  /// Blackletter, for titles.
  static TextStyle blackletter(double size, {Color color = boneBright}) =>
      TextStyle(fontFamily: 'Unifraktur', fontSize: size, height: 1.05, color: color);

  /// Small roman capitals, for labels.
  static TextStyle label(double size, {Color color = muted, double spacing = 3}) => TextStyle(
        fontFamily: 'Cinzel',
        fontWeight: FontWeight.w600,
        fontSize: size,
        letterSpacing: spacing,
        color: color,
      );

  /// Book serif, for song names, artists and body text.
  static TextStyle serif(double size,
          {Color color = bone, bool italic = false, FontWeight weight = FontWeight.w600}) =>
      TextStyle(
        fontFamily: 'Cormorant',
        fontSize: size,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        fontWeight: italic ? FontWeight.w500 : weight,
        color: color,
        height: 1.2,
      );
}

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: V.black,
    fontFamily: 'Cormorant',
    colorScheme: const ColorScheme.dark(
      primary: V.crimson,
      secondary: V.silver,
      surface: V.black,
      onSurface: V.bone,
    ),
    splashColor: V.crimson.withOpacity(0.12),
    highlightColor: Colors.transparent,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: V.crimsonLight,
      selectionColor: V.deepCrimson,
      selectionHandleColor: V.crimson,
    ),
  );
}
