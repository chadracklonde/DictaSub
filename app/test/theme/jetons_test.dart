import 'dart:math' as math;

import 'package:dictasub/theme/jetons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double _l(Color c) {
  double f(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double contraste(Color a, Color b) {
  final x = _l(a), y = _l(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  // Règle d'accessibilité (WCAG AA) : 4,5:1 pour le texte.
  final paires = <String, (Color, Color)>{
    'texte / fond': (Jetons.texte, Jetons.fond),
    'texte / surface': (Jetons.texte, Jetons.surface),
    'atténué / fond': (Jetons.texteAttenue, Jetons.fond),
    'atténué / surface': (Jetons.texteAttenue, Jetons.surface),
    'atténué / panneau': (Jetons.texteAttenue, Jetons.panneau),
    'sur accent / accent': (Jetons.surAccent, Jetons.accent),
    'sur enregistrement / enregistrement': (Jetons.surEnregistrement, Jetons.enregistrement),
    'alerte / fond': (Jetons.alerte, Jetons.fond),
    'alerte / surface': (Jetons.alerte, Jetons.surface),
    'sur alerte / alerte': (Jetons.surAlerte, Jetons.alerte),
    'danger / fond': (Jetons.dangerTexte, Jetons.fond),
    'accent / fond': (Jetons.accent, Jetons.fond),
  };
  paires.forEach((nom, p) {
    test('contraste suffisant : $nom', () {
      expect(contraste(p.$1, p.$2), greaterThanOrEqualTo(4.5));
    });
  });
}
