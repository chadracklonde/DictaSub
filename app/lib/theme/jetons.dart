import 'package:material_ui/material_ui.dart';

/// Jetons de design tirés des maquettes (`maquettes/project/*.dc.html`).
/// Les écrans n'utilisent jamais de couleur ou de taille en dur : ils passent par ces jetons.
abstract final class Jetons {
  // Surfaces (du plus sombre au plus clair)
  static const fond = Color(0xFF0F1115);
  static const panneau = Color(0xFF15181E); // barres du bas
  static const surface = Color(0xFF1A1D23); // cartes, champs
  static const surfaceHaute = Color(0xFF242831); // boutons, menus
  static const bordure = Color(0xFF3A404C);
  static const bordureDouce = Color(0xFF2C313B);

  // Texte
  static const texte = Color(0xFFF2F4F7);
  static const texteAttenue = Color(0xFFA7AEBB);

  // Accent et états
  static const accent = Color(0xFF5EC8B8);
  static const surAccent = Color(0xFF06231F);
  static const enregistrement = Color(0xFFFF5A5F);
  static const surEnregistrement = Color(0xFF1A0506);
  static const dangerTexte = Color(0xFFFF8A8E);
  static const alerte = Color(0xFFFFD27A);
  static const surAlerte = Color(0xFF2A1D00);
  static const ondeInactive = Color(0xFF565E6D);

  // Rayons
  static const rayonPetit = 8.0;
  static const rayonChamp = 10.0;
  static const rayonBouton = 12.0;
  static const rayonCarte = 14.0;
  static const rayonPilule = 28.0;

  // Tailles tactiles (cahier des charges : gros boutons)
  static const cibleMin = 44.0;
  static const boutonPrincipal = 56.0;
  static const boutonDicter = 68.0;

  // Espacements
  static const marge = 12.0;
  static const margeLarge = 16.0;

  // Durées d'animation (réduites à zéro si l'utilisateur le demande)
  static const dureeCourte = Duration(milliseconds: 150);
}
