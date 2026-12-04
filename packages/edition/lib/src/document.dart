import 'package:modele/modele.dart';

import 'entree_historique.dart';
import 'proposition.dart';
import 'resultat.dart';

/// Ordre des sous-titres : début, puis fin, puis identifiant (ordre total, donc
/// reproductible quand on annule).
int comparerSousTitres(SousTitre a, SousTitre b) {
  final d = a.debutMs.compareTo(b.debutMs);
  if (d != 0) return d;
  final f = a.finMs.compareTo(b.finMs);
  return f != 0 ? f : a.id.compareTo(b.id);
}

/// Deux sous-titres se chevauchent quand leurs durées se recoupent. Deux
/// sous-titres qui se touchent (fin de l'un = début de l'autre) ne se
/// chevauchent pas. Deux sous-titres de durée nulle au même instant, si.
bool seChevauchent(SousTitre a, SousTitre b) =>
    (a.debutMs < b.finMs && b.debutMs < a.finMs) ||
    (a.debutMs == b.debutMs && a.finMs == b.finMs);

/// Liste de sous-titres immuable. Invariants, toujours vrais :
/// triée (voir [comparerSousTitres]), sans chevauchement, identifiants uniques,
/// aucun temps négatif.
///
/// Toutes les opérations renvoient un [Resultat] et ne modifient jamais le
/// document : le nouveau document se trouve dans le [Succes].
class Document {
  Document._(List<SousTitre> triee) : sousTitres = List.unmodifiable(triee);

  /// Document sans sous-titre.
  factory Document.vide() => Document._(const []);

  /// Construit un document depuis des sous-titres dans n'importe quel ordre.
  /// Lève [ArgumentError] si deux identifiants sont égaux ou si deux sous-titres
  /// se chevauchent.
  factory Document.depuis(Iterable<SousTitre> sousTitres) {
    final liste = sousTitres.toList()..sort(comparerSousTitres);
    final ids = <String>{};
    for (var i = 0; i < liste.length; i++) {
      if (liste[i].debutMs < 0 || liste[i].finMs < liste[i].debutMs) {
        throw ArgumentError('Temps invalides : ${liste[i]}');
      }
      if (!ids.add(liste[i].id)) {
        throw ArgumentError('Identifiant en double : ${liste[i].id}');
      }
      if (i > 0 && seChevauchent(liste[i - 1], liste[i])) {
        throw ArgumentError('Chevauchement : ${liste[i - 1]} et ${liste[i]}');
      }
    }
    return Document._(liste);
  }

  /// Sous-titres triés par temps, liste non modifiable.
  final List<SousTitre> sousTitres;

  late final Map<String, int> _index = {
    for (var i = 0; i < sousTitres.length; i++) sousTitres[i].id: i,
  };

  int get longueur => sousTitres.length;
  bool get estVide => sousTitres.isEmpty;

  /// Le sous-titre d'identifiant [id], ou `null`.
  SousTitre? parId(String id) {
    final i = _index[id];
    return i == null ? null : sousTitres[i];
  }

  /// Position du sous-titre dans la liste, ou -1.
  int indexDe(String id) => _index[id] ?? -1;

  @override
  bool operator ==(Object other) {
    if (other is! Document || other.longueur != longueur) return false;
    for (var i = 0; i < longueur; i++) {
      if (sousTitres[i] != other.sousTitres[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(sousTitres);

  @override
  String toString() => 'Document(${sousTitres.join(', ')})';

  // ---------------------------------------------------------------- historique

  /// Applique (ou rétablit) une entrée d'historique. Lève [StateError] si le
  /// document n'est pas dans l'état attendu par l'entrée.
  Document appliquerEntree(EntreeHistorique entree) =>
      _transformer(entree.avant, entree.apres);

  /// Défait une entrée d'historique. Lève [StateError] si le document n'est pas
  /// dans l'état attendu par l'entrée.
  Document annulerEntree(EntreeHistorique entree) =>
      _transformer(entree.apres, entree.avant);

  Document _transformer(Map<String, SousTitre?> attendu, Map<String, SousTitre?> cible) {
    for (final e in attendu.entries) {
      if (parId(e.key) != e.value) {
        throw StateError('L\'entrée d\'historique ne correspond pas au document (${e.key}).');
      }
    }
    final liste = [
      for (final s in sousTitres)
        if (!cible.containsKey(s.id)) s,
      ...cible.values.whereType<SousTitre>(),
    ]..sort(comparerSousTitres);
    return Document._(liste);
  }

  // ---------------------------------------------------------------- opérations

  Resultat _proposer(TypeOperation type, String description, Map<String, SousTitre?> apres) =>
      evaluer(Proposition(this, type, description, apres));

  static Invalide _inconnu(String id) =>
      Invalide(MotifInvalide.idInconnu, 'Aucun sous-titre « $id ».');

  /// EF9. Change le début et/ou la fin d'un sous-titre ; le texte et le clip
  /// ne bougent pas. Un chevauchement donne un [Conflit].
  Resultat ajusterBornes(String id, {int? debutMs, int? finMs}) {
    final s = parId(id);
    if (s == null) return _inconnu(id);
    final d = debutMs ?? s.debutMs, f = finMs ?? s.finMs;
    if (d < 0 || f < 0) {
      return const Invalide(MotifInvalide.tempsNegatif, 'Un temps ne peut pas être négatif.');
    }
    if (f < d) {
      return const Invalide(MotifInvalide.finAvantDebut, 'La fin ne peut pas précéder le début.');
    }
    if (d == s.debutMs && f == s.finMs) {
      return const Invalide(MotifInvalide.sansEffet, 'Les bornes sont déjà celles-ci.');
    }
    return _proposer(TypeOperation.ajusterBornes, 'Ajuster les bornes',
        {id: s.avecTemps(debutMs: d, finMs: f)});
  }

  /// EF10. Décale les sous-titres d'index `[depuisIndex, jusquaIndex[` (tous par
  /// défaut) de [deltaMs] (positif ou négatif). Les durées sont conservées.
  ///
  /// Un temps négatif est refusé ([MotifInvalide.tempsNegatif]), sauf avec
  /// [borner] : le décalage est alors réduit pour que le premier sous-titre
  /// décalé arrive exactement à 0. Un chevauchement avec un sous-titre non
  /// décalé donne un [Conflit].
  Resultat decaler(int deltaMs, {int depuisIndex = 0, int? jusquaIndex, bool borner = false}) {
    final fin = jusquaIndex ?? longueur;
    if (depuisIndex < 0 || fin > longueur || depuisIndex > fin) {
      return Invalide(MotifInvalide.indexHorsLimites,
          'Plage d\'index [$depuisIndex, $fin[ hors de la liste ($longueur).');
    }
    return _decalerSelection(sousTitres.sublist(depuisIndex, fin), deltaMs, borner);
  }

  /// EF10, par temps. Décale les sous-titres dont le début est dans
  /// `[depuisMs, jusquaMs[` (sans borne si `null`). Voir [decaler].
  Resultat decalerParTemps(int deltaMs, {int? depuisMs, int? jusquaMs, bool borner = false}) {
    final selection = [
      for (final s in sousTitres)
        if ((depuisMs == null || s.debutMs >= depuisMs) &&
            (jusquaMs == null || s.debutMs < jusquaMs))
          s
    ];
    return _decalerSelection(selection, deltaMs, borner);
  }

  Resultat _decalerSelection(List<SousTitre> selection, int deltaMs, bool borner) {
    if (selection.isEmpty) {
      return const Invalide(MotifInvalide.selectionVide, 'Aucun sous-titre à décaler.');
    }
    var delta = deltaMs;
    if (delta < 0) {
      final minDebut = selection.map((s) => s.debutMs).reduce((a, b) => a < b ? a : b);
      if (minDebut + delta < 0) {
        if (!borner) {
          return Invalide(MotifInvalide.tempsNegatif,
              'Le décalage de $deltaMs ms donnerait un temps négatif (maximum : -$minDebut ms).');
        }
        delta = -minDebut;
      }
    }
    if (delta == 0) {
      return const Invalide(MotifInvalide.sansEffet, 'Le décalage ne changerait rien.');
    }
    return _proposer(
      TypeOperation.decaler,
      'Décaler ${selection.length} sous-titre(s) de $delta ms',
      {
        for (final s in selection)
          s.id: s.avecTemps(debutMs: s.debutMs + delta, finMs: s.finMs + delta),
      },
    );
  }

  /// EF12. Change le texte ; les temps, l'identifiant et le clip sont gardés.
  /// Ne peut jamais produire de [Conflit].
  Resultat corrigerTexte(String id, String texte) {
    final s = parId(id);
    if (s == null) return _inconnu(id);
    if (s.texte == texte) {
      return const Invalide(MotifInvalide.sansEffet, 'Le texte est déjà celui-ci.');
    }
    return _proposer(TypeOperation.corrigerTexte, 'Corriger le texte', {id: s.avecTexte(texte)});
  }

  /// EF13. Remplace le texte et le clip audio ; les temps sont gardés (le texte
  /// redicté prend les bornes du sous-titre, pas celles de la nouvelle dictée).
  /// [clipAudio] est le nouveau clip, ou `null` pour n'en garder aucun.
  /// Ne peut jamais produire de [Conflit].
  Resultat redicter(String id, {required String texte, required String? clipAudio}) {
    final s = parId(id);
    if (s == null) return _inconnu(id);
    if (s.texte == texte && s.clipAudio == clipAudio) {
      return const Invalide(MotifInvalide.sansEffet, 'Texte et clip sont déjà ceux-ci.');
    }
    return _proposer(TypeOperation.redicter, 'Redicter',
        {id: s.avecTexte(texte).avecClip(clipAudio)});
  }

  /// EF23. Supprime un sous-titre.
  Resultat supprimer(String id) {
    if (parId(id) == null) return _inconnu(id);
    return _proposer(TypeOperation.supprimer, 'Supprimer un sous-titre', {id: null});
  }

  /// Insère un sous-titre à sa place dans la liste (selon ses temps). Un
  /// chevauchement donne un [Conflit].
  Resultat inserer(SousTitre sousTitre) {
    if (sousTitre.debutMs < 0 || sousTitre.finMs < 0) {
      return const Invalide(MotifInvalide.tempsNegatif, 'Un temps ne peut pas être négatif.');
    }
    if (sousTitre.finMs < sousTitre.debutMs) {
      return const Invalide(MotifInvalide.finAvantDebut, 'La fin ne peut pas précéder le début.');
    }
    if (parId(sousTitre.id) != null) {
      return Invalide(MotifInvalide.idDejaPresent, 'Le sous-titre « ${sousTitre.id} » existe déjà.');
    }
    return _proposer(TypeOperation.inserer, 'Insérer un sous-titre', {sousTitre.id: sousTitre});
  }
}
