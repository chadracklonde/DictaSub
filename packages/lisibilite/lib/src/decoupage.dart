import 'package:characters/characters.dart';

import 'alertes.dart';
import 'configuration.dart';
import 'repartition.dart';

/// Un sous-titre proposé par le découpage. Les temps sont en millisecondes,
/// dans les bornes du passage écouté.
class SegmentPropose {
  const SegmentPropose({
    required this.texte,
    required this.debutMs,
    required this.finMs,
    required this.alertes,
  });

  /// Texte déjà réparti en lignes (séparées par `\n`).
  final String texte;
  final int debutMs;
  final int finMs;

  /// Alertes de lisibilité restantes (vitesse surtout : le découpage ne peut
  /// pas rendre un passage trop court plus lent à lire).
  final List<AlerteLisibilite> alertes;

  int get dureeMs => finMs - debutMs;

  @override
  String toString() => 'SegmentPropose($debutMs-$finMs, "$texte")';
}

/// Proposition de découpage : une simple valeur, jamais appliquée d'office.
/// L'appelant la présente à l'utilisateur et n'en fait des sous-titres
/// qu'après validation.
class PropositionDecoupage {
  const PropositionDecoupage({
    required this.segments,
    required this.debutMs,
    required this.finMs,
    required this.strategie,
  });

  /// Segments dans l'ordre, jointifs : le premier commence à [debutMs], le
  /// dernier finit à [finMs], chacun commence où le précédent finit.
  /// Vide seulement si le texte dicté est vide.
  final List<SegmentPropose> segments;

  /// Bornes du passage écouté, telles que fournies.
  final int debutMs;
  final int finMs;

  /// Stratégie réellement utilisée (repli sur la proportionnelle si les
  /// pauses fournies ne permettent pas de répartir).
  final StrategieRepartition strategie;

  /// Vrai si le texte ne tient pas en un seul sous-titre.
  bool get decoupageNecessaire => segments.length > 1;

  /// Toutes les alertes restantes, tous segments confondus.
  List<AlerteLisibilite> get alertes =>
      [for (final s in segments) ...s.alertes];

  bool get respecteLesLimites => segments.every((s) => s.alertes.isEmpty);
}

/// Propose le découpage d'une dictée trop longue en plusieurs sous-titres.
///
/// - Le texte est coupé à la fin des phrases (`. ! ? …`), à défaut aux
///   virgules et autres ponctuations (`, ; : –`), à défaut entre deux mots.
///   Un mot plus long qu'une ligne est coupé entre deux graphèmes en dernier
///   recours.
/// - Chaque sous-titre tient dans les limites de [config] (nombre et longueur
///   des lignes) et le texte est réparti en lignes équilibrées.
/// - Les sous-titres couvrent exactement `[debutMs, finMs]`, sans trou ni
///   chevauchement, chacun d'au moins 1 ms (voir ci-dessous).
/// - Les temps de la dictée n'interviennent jamais : seuls les bornes du
///   passage écouté et, pour [StrategieRepartition.pauses], les [pauses] de la
///   voix de ce passage (mêmes millisecondes que les bornes) comptent.
///
/// Cas limites : un texte vide donne aucun segment ; si le passage dure moins
/// de 1 ms par segment, le texte reste en un seul segment.
/// Lève [ArgumentError] si les bornes sont invalides.
PropositionDecoupage proposerDecoupage({
  required String texte,
  required int debutMs,
  required int finMs,
  ConfigurationLisibilite config = const ConfigurationLisibilite(),
  StrategieRepartition strategie = StrategieRepartition.proportionnelle,
  List<IntervalleSilence> pauses = const [],
}) {
  if (debutMs < 0 || finMs < debutMs) {
    throw ArgumentError('Bornes invalides : $debutMs-$finMs ms');
  }
  final jetons = _decouperEnJetons(texte, config.maxCaracteresParLigne);
  if (jetons.isEmpty) {
    return PropositionDecoupage(
        segments: const [],
        debutMs: debutMs,
        finMs: finMs,
        strategie: strategie);
  }

  var groupes = _regrouper(jetons, config);
  final duree = finMs - debutMs;
  if (groupes.length > duree) {
    // Moins d'une milliseconde par segment : on ne découpe pas.
    groupes = [
      [0, jetons.length]
    ];
  }

  final textes = [
    for (final g in groupes)
      _mettreEnLignes(jetons.sublist(g[0], g[1]), config)
  ];
  final longueurs = [
    for (final g in groupes) _longueurGroupe(jetons, g[0], g[1])
  ];

  final repartition = repartirTemps(
    longueurs: longueurs,
    debutMs: debutMs,
    finMs: finMs,
    strategie: strategie,
    pauses: pauses,
  );

  final segments = <SegmentPropose>[];
  for (var i = 0; i < textes.length; i++) {
    final d = repartition.coupes[i];
    final f = repartition.coupes[i + 1];
    segments.add(SegmentPropose(
      texte: textes[i],
      debutMs: d,
      finMs: f,
      alertes:
          analyserLisibilite(texte: textes[i], dureeMs: f - d, config: config),
    ));
  }
  return PropositionDecoupage(
    segments: segments,
    debutMs: debutMs,
    finMs: finMs,
    strategie: repartition.strategie,
  );
}

// ---------------------------------------------------------------------------
// Jetons

enum _Fin { abreviation, mot, clause, phrase }

class _Jeton {
  _Jeton(this.texte, {required this.colle}) : longueur = texte.characters.length;

  final String texte;
  final int longueur;

  /// Pas d'espace avant ce jeton : il prolonge le mot précédent (mot trop
  /// long coupé entre deux graphèmes).
  final bool colle;

  _Fin fin = _Fin.mot;
}

// Espaces où l'on peut couper. Les espaces insécables (U+00A0, U+202F,
// U+2007), utilisées avant « : ; ! ? » en français, n'en font pas partie.
final _espaces = RegExp(
    r'[ \t\n\r\f\v  -  -    　]+');

const _fermants = '»”’"\')]}›';
const _finsPhrase = '.!?…';
const _finsClause = ',;:—–';
const _abreviations = {
  'm', 'mm', 'mme', 'mmes', 'mlle', 'dr', 'pr', 'me', 'st', 'ste', 'bd', 'av',
  'mr', 'mrs', 'ms', 'mt', 'bw', // « Bw. » : bwana
};

_Fin _classerFin(String mot) {
  var s = mot;
  while (s.isNotEmpty && _fermants.contains(s[s.length - 1])) {
    s = s.substring(0, s.length - 1);
  }
  if (s.isEmpty) return _Fin.mot;
  final dernier = s[s.length - 1];
  if (_finsPhrase.contains(dernier)) {
    if (dernier == '.') {
      final radical = s.substring(0, s.length - 1);
      // Initiale (« J. ») ou abréviation courante : pas une fin de phrase.
      if (radical.characters.length == 1 &&
          radical.toLowerCase() != radical.toUpperCase()) {
        return _Fin.abreviation;
      }
      if (_abreviations.contains(radical.toLowerCase())) {
        return _Fin.abreviation;
      }
    }
    return _Fin.phrase;
  }
  if (_finsClause.contains(dernier)) return _Fin.clause;
  return _Fin.mot;
}

List<_Jeton> _decouperEnJetons(String texte, int maxLigne) {
  final jetons = <_Jeton>[];
  for (final brut in texte.split(_espaces)) {
    // Une espace insécable isolée ou en bout de mot ne forme pas un mot.
    final mot = brut.trim();
    if (mot.isEmpty) continue;
    final car = mot.characters;
    if (car.length <= maxLigne) {
      jetons.add(_Jeton(mot, colle: false));
    } else {
      // Mot plus long qu'une ligne : coupure entre graphèmes.
      var morceau = <String>[];
      var premier = true;
      final morceaux = <_Jeton>[];
      for (final g in car) {
        morceau.add(g);
        if (morceau.length == maxLigne) {
          morceaux.add(_Jeton(morceau.join(), colle: !premier));
          premier = false;
          morceau = [];
        }
      }
      if (morceau.isNotEmpty) {
        morceaux.add(_Jeton(morceau.join(), colle: !premier));
      }
      jetons.addAll(morceaux);
    }
    jetons.last.fin = _classerFin(mot);
  }
  // Les coupures internes d'un mot long ne sont ni phrase ni clause.
  for (var i = 0; i + 1 < jetons.length; i++) {
    if (jetons[i + 1].colle) jetons[i].fin = _Fin.mot;
  }
  return jetons;
}

// ---------------------------------------------------------------------------
// Mise en lignes

/// Nombre minimal de lignes pour les jetons [i, j), ou null si cela dépasse
/// [max] lignes (remplissage glouton, optimal pour le nombre de lignes).
int? _lignesNecessaires(List<_Jeton> jetons, int i, int j, int largeur, int max) {
  var lignes = 1;
  var courante = 0;
  for (var k = i; k < j; k++) {
    final t = jetons[k];
    final ajout = courante == 0 ? t.longueur : courante + (t.colle ? 0 : 1) + t.longueur;
    if (ajout <= largeur) {
      courante = ajout;
    } else {
      lignes++;
      if (lignes > max) return null;
      courante = t.longueur;
    }
  }
  return lignes;
}

int _longueurGroupe(List<_Jeton> jetons, int i, int j) {
  var n = 0;
  for (var k = i; k < j; k++) {
    n += jetons[k].longueur;
  }
  return n;
}

/// Répartit les jetons en lignes équilibrées, sur le nombre minimal de lignes.
/// Coût : somme des carrés des longueurs (équilibre), avec une préférence
/// pour couper après une ponctuation.
String _mettreEnLignes(List<_Jeton> jetons, ConfigurationLisibilite config) {
  final largeur = config.maxCaracteresParLigne;
  final n = jetons.length;
  final nbLignes =
      _lignesNecessaires(jetons, 0, n, largeur, config.maxLignes) ?? 1;
  if (nbLignes == 1) return _joindre(jetons, 0, n);

  // Longueur d'une ligne composée des jetons [i, j).
  int longueur(int i, int j) {
    var l = 0;
    for (var k = i; k < j; k++) {
      l += jetons[k].longueur + (k > i && !jetons[k].colle ? 1 : 0);
    }
    return l;
  }

  const inf = 1 << 60;
  // meilleur[l][j] : coût minimal pour couvrir les j premiers jetons en l lignes.
  final meilleur = List.generate(nbLignes + 1, (_) => List<int>.filled(n + 1, inf));
  final origine = List.generate(nbLignes + 1, (_) => List<int>.filled(n + 1, 0));
  meilleur[0][0] = 0;
  for (var l = 1; l <= nbLignes; l++) {
    for (var j = l; j <= n; j++) {
      for (var i = j - 1; i >= l - 1; i--) {
        final len = longueur(i, j);
        if (len > largeur) break;
        if (meilleur[l - 1][i] >= inf) continue;
        var cout = meilleur[l - 1][i] + len * len;
        if (j < n) {
          final fin = jetons[j - 1].fin;
          if (fin == _Fin.phrase) cout -= 60;
          if (fin == _Fin.clause) cout -= 30;
          if (fin == _Fin.abreviation) cout += 200;
          if (jetons[j].colle) cout += 200; // éviter de couper un mot
        }
        if (cout < meilleur[l][j]) {
          meilleur[l][j] = cout;
          origine[l][j] = i;
        }
      }
    }
  }
  final bornes = <int>[n];
  var j = n;
  for (var l = nbLignes; l >= 1; l--) {
    j = origine[l][j];
    bornes.add(j);
  }
  final ordre = bornes.reversed.toList();
  return [
    for (var l = 0; l < nbLignes; l++) _joindre(jetons, ordre[l], ordre[l + 1])
  ].join('\n');
}

String _joindre(List<_Jeton> jetons, int i, int j) {
  final sb = StringBuffer();
  for (var k = i; k < j; k++) {
    if (k > i && !jetons[k].colle) sb.write(' ');
    sb.write(jetons[k].texte);
  }
  return sb.toString();
}

// ---------------------------------------------------------------------------
// Regroupement en sous-titres (programmation dynamique)

const _coutSegment = 60;
const _coutCoupureClause = 25;
const _coutCoupureMot = 150;
const _coutCoupureAbreviation = 400;
const _coutCoupureMotLong = 400;
const _coutOrphelin = 40;
const _seuilOrphelin = 10;

/// Découpe les jetons en groupes [debut, fin) minimisant : nombre de
/// sous-titres, qualité des coupures (phrase < ponctuation < mot), et
/// sous-titres minuscules. Chaque groupe tient dans les limites de lignes.
List<List<int>> _regrouper(List<_Jeton> jetons, ConfigurationLisibilite config) {
  final n = jetons.length;
  const inf = 1 << 60;
  final cout = List<int>.filled(n + 1, inf);
  final avant = List<int>.filled(n + 1, 0);
  cout[0] = 0;
  for (var i = 0; i < n; i++) {
    if (cout[i] >= inf) continue;
    var longueur = 0;
    for (var j = i + 1; j <= n; j++) {
      if (_lignesNecessaires(jetons, i, j, config.maxCaracteresParLigne,
              config.maxLignes) ==
          null) {
        break; // ajouter des jetons ne peut pas redonner de la place
      }
      longueur += jetons[j - 1].longueur;
      var c = cout[i] + _coutSegment;
      if (j < n) {
        if (jetons[j].colle) {
          c += _coutCoupureMotLong;
        } else {
          switch (jetons[j - 1].fin) {
            case _Fin.phrase:
              break;
            case _Fin.clause:
              c += _coutCoupureClause;
            case _Fin.mot:
              c += _coutCoupureMot;
            case _Fin.abreviation:
              c += _coutCoupureAbreviation;
          }
        }
      }
      if (longueur < _seuilOrphelin && !(i == 0 && j == n)) c += _coutOrphelin;
      if (c < cout[j]) {
        cout[j] = c;
        avant[j] = i;
      }
    }
  }
  final groupes = <List<int>>[];
  var j = n;
  while (j > 0) {
    groupes.add([avant[j], j]);
    j = avant[j];
  }
  return groupes.reversed.toList();
}
