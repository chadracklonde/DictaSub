import 'package:material_ui/material_ui.dart';

import 'jetons.dart';

/// Thème sombre unique de DictaSub (les maquettes n'existent qu'en sombre).
ThemeData themeDictaSub() {
  const schema = ColorScheme.dark(
    primary: Jetons.accent,
    onPrimary: Jetons.surAccent,
    secondary: Jetons.accent,
    onSecondary: Jetons.surAccent,
    error: Jetons.enregistrement,
    onError: Jetons.surEnregistrement,
    surface: Jetons.fond,
    onSurface: Jetons.texte,
    surfaceContainerHighest: Jetons.surfaceHaute,
    outline: Jetons.bordure,
    outlineVariant: Jetons.bordureDouce,
  );
  const police = 'Inter'; // repli sur la police du système si non embarquée
  return ThemeData(
    useMaterial3: true,
    colorScheme: schema,
    scaffoldBackgroundColor: Jetons.fond,
    fontFamily: police,
    textTheme: const TextTheme(
      titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      bodyMedium: TextStyle(fontSize: 14, height: 1.3),
      bodySmall: TextStyle(fontSize: 12, color: Jetons.texteAttenue),
    ).apply(bodyColor: Jetons.texte, displayColor: Jetons.texte),
    // Zones tactiles d'au moins 44 dp partout.
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(Jetons.cibleMin, Jetons.cibleMin),
        backgroundColor: Jetons.accent,
        foregroundColor: Jetons.surAccent,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Jetons.rayonBouton)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(Jetons.cibleMin, Jetons.cibleMin),
        foregroundColor: Jetons.texte,
        side: const BorderSide(color: Jetons.bordure),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Jetons.rayonBouton)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Jetons.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Jetons.rayonChamp),
        borderSide: const BorderSide(color: Jetons.bordure),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Jetons.rayonChamp),
        borderSide: const BorderSide(color: Jetons.accent, width: 2),
      ),
    ),
    focusColor: Jetons.accent,
  );
}
