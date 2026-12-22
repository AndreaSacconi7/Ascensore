import 'package:flutter/material.dart';

/// Colours of the app: a cartoon lift. Everything has a thick [ink] outline; yellow is "your move", green is a yes or
/// a bet on target, red is a no or a bet gone wrong.
class AppColors {
  AppColors._();

  /// Outlines, hard shadows, and text on light surfaces.
  static const ink = Color(0xFF120B3A);

  static const blue = Color(0xFF2A52F0);
  static const deep = Color(0xFF1B2AA8);
  static const gold = Color(0xFFFFD233);
  static const goldLight = Color(0xFFFFE06A);
  static const amber = Color(0xFFF5A300);
  static const red = Color(0xFFFF4B3E);
  static const redDeep = Color(0xFFC1242F);
  static const green = Color(0xFF2FD37F);
  static const greenDeep = Color(0xFF12955A);
  static const sky = Color(0xFF4CC9FF);
  static const skyDeep = Color(0xFF1F8FD0);
  static const royal = Color(0xFF4467F3);
  static const royalDeep = Color(0xFF2138BD);
  static const grey = Color(0xFF9AA3CF);
  static const greyDeep = Color(0xFF6F79AB);

  /// Text on blue: [soft] for descriptions, [faint] for what is not there yet.
  static const soft = Color(0xFFDCE4FF);
  static const faint = Color(0xFFAEB9F5);

  /// The light box of dialogs and forms, and its dividers.
  static const paper = Color(0xFFEAF0FF);
  static const paperLine = Color(0xFFC5D0F5);

  /// Points won and lost, as text on ink.
  static const gain = Color(0xFF5DF5A4);
  static const loss = Color(0xFFFF9A8F);

  static const background = blue;
  static const backgroundGradient = LinearGradient(
    colors: [Color(0xFF2F74FF), blue, Color(0xFF2130C4)],
    stops: [0, 0.45, 1],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const felt = RadialGradient(
    colors: [Color(0xFF25C877), Color(0xFF12A05E), Color(0xFF0B7A48)],
    stops: [0, 0.6, 1],
    center: Alignment(0, -0.1),
    radius: 0.75,
  );
}

class AppText {
  AppText._();

  static const showFamily = 'Lilita One';
  static const bodyFamily = 'Nunito';

  /// The big round lettering: titles, names, numbers, buttons.
  static TextStyle show(double size, {Color color = Colors.white, double height = 1.1}) => TextStyle(
        fontFamily: showFamily,
        fontSize: size,
        height: height,
        color: color,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
      );

  /// Everything that is read as a sentence.
  static TextStyle body(double size, {Color color = Colors.white, double height = 1.35}) => TextStyle(
        fontFamily: bodyFamily,
        fontSize: size,
        height: height,
        color: color,
        fontWeight: FontWeight.w800,
        letterSpacing: 0,
      );
}

class AppTheme {
  AppTheme._();

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AppColors.gold,
      onPrimary: AppColors.ink,
      secondary: AppColors.green,
      onSecondary: AppColors.ink,
      surface: AppColors.deep,
      onSurface: Colors.white,
      error: AppColors.redDeep,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: Brightness.dark,
      fontFamily: AppText.bodyFamily,
    );

    // Fields sit on the light box: white, with the same outline as everything else
    OutlineInputBorder field(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: 3),
        );
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      textTheme: base.textTheme.copyWith(
        bodyLarge: AppText.show(22, color: AppColors.ink),
        bodyMedium: AppText.body(16),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: AppText.show(20, color: AppColors.grey),
        errorStyle: AppText.body(14, color: AppColors.redDeep),
        counterStyle: AppText.body(14, color: AppColors.greyDeep),
        suffixIconColor: AppColors.ink,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: field(AppColors.ink),
        enabledBorder: field(AppColors.ink),
        focusedBorder: field(AppColors.blue),
        errorBorder: field(AppColors.redDeep),
        focusedErrorBorder: field(AppColors.redDeep),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.blue,
        selectionColor: Color(0x664CC9FF),
        selectionHandleColor: AppColors.blue,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(10)),
        textStyle: AppText.body(13),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.gold),
    );
  }
}
