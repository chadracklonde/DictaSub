import 'package:characters/characters.dart';

import 'configuration.dart';

/// Nature d'une alerte de lisibilité.
enum TypeAlerte { nombreDeLignes, longueurDeLigne, vitesseDeLecture }

/// Une limite de lisibilité dépassée.
class AlerteLisibilite {
  const AlerteLisibilite({
    required this.type,
    required this.valeur,
    required this.limite,
    this.ligne,
  });

  final TypeAlerte type;

  /// Valeur mesurée (nombre de lignes, caractères de la ligne, car./s).
  /// Vaut [double.infinity] pour une vitesse sur une durée nulle.
  final num valeur;

  /// Limite de la configuration qui est dépassée.
  final num limite;

  /// Numéro de la ligne concernée, à partir de 1 (alerte de longueur seulement).
  final int? ligne;

  /// Message prêt à afficher, en français.
  String get message {
    switch (type) {
      case TypeAlerte.nombreDeLignes:
        return '${_nombre(valeur)} lignes (maximum ${_nombre(limite)})';
      case TypeAlerte.longueurDeLigne:
        return 'Ligne $ligne : ${_nombre(valeur)} caractères '
            '(maximum ${_nombre(limite)})';
      case TypeAlerte.vitesseDeLecture:
        if (valeur.isInfinite) {
          return 'Durée nulle : impossible à lire '
              '(maximum ${_nombre(limite)} caractères par seconde)';
        }
        return 'Lecture trop rapide : ${_nombre(valeur)} caractères par '
            'seconde (maximum ${_nombre(limite)})';
    }
  }

  @override
  bool operator ==(Object other) =>
      other is AlerteLisibilite &&
      other.type == type &&
      other.valeur == valeur &&
      other.limite == limite &&
      other.ligne == ligne;

  @override
  int get hashCode => Object.hash(type, valeur, limite, ligne);

  @override
  String toString() => 'AlerteLisibilite($type, valeur: $valeur, '
      'limite: $limite${ligne == null ? '' : ', ligne: $ligne'})';
}

String _nombre(num n) {
  if (n is int || n == n.roundToDouble()) return n.round().toString();
  return n.toStringAsFixed(1).replaceAll('.', ',');
}

/// Nombre de caractères perçus (graphèmes) : « é » en deux points de code,
/// un drapeau ou un emoji composé comptent pour un.
int compterCaracteres(String texte) => texte.characters.length;

/// Découpe un texte en lignes (`\n` ou `\r\n`). Les retours à la ligne
/// au début et à la fin sont ignorés ; un texte vide n'a aucune ligne.
List<String> lignesDuTexte(String texte) {
  final lignes = texte.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
  var debut = 0;
  var fin = lignes.length;
  while (debut < fin && lignes[debut].trim().isEmpty) {
    debut++;
  }
  while (fin > debut && lignes[fin - 1].trim().isEmpty) {
    fin--;
  }
  return lignes.sublist(debut, fin);
}

/// Contrôle la lisibilité d'un sous-titre et renvoie ses alertes (liste vide
/// si tout est dans les limites).
///
/// - Lignes : le texte est lu tel qu'il est coupé (retours à la ligne).
/// - Vitesse : tous les graphèmes des lignes, espaces compris, retours à la
///   ligne exclus, divisés par la durée en secondes.
/// - Une limite n'est dépassée que strictement : 42 caractères ou 17 car./s
///   exactement sont acceptés.
List<AlerteLisibilite> analyserLisibilite({
  required String texte,
  required int dureeMs,
  ConfigurationLisibilite config = const ConfigurationLisibilite(),
}) {
  final lignes = lignesDuTexte(texte);
  if (lignes.isEmpty) return const [];
  final alertes = <AlerteLisibilite>[];

  if (lignes.length > config.maxLignes) {
    alertes.add(AlerteLisibilite(
      type: TypeAlerte.nombreDeLignes,
      valeur: lignes.length,
      limite: config.maxLignes,
    ));
  }

  var total = 0;
  for (var i = 0; i < lignes.length; i++) {
    final n = compterCaracteres(lignes[i]);
    total += n;
    if (n > config.maxCaracteresParLigne) {
      alertes.add(AlerteLisibilite(
        type: TypeAlerte.longueurDeLigne,
        valeur: n,
        limite: config.maxCaracteresParLigne,
        ligne: i + 1,
      ));
    }
  }

  if (total > 0) {
    if (dureeMs <= 0) {
      alertes.add(AlerteLisibilite(
        type: TypeAlerte.vitesseDeLecture,
        valeur: double.infinity,
        limite: config.maxCaracteresParSeconde,
      ));
    } else if (total * 1000 > config.maxCaracteresParSeconde * dureeMs) {
      alertes.add(AlerteLisibilite(
        type: TypeAlerte.vitesseDeLecture,
        valeur: total * 1000 / dureeMs,
        limite: config.maxCaracteresParSeconde,
      ));
    }
  }
  return alertes;
}
