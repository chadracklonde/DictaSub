part of '../horodatage.dart';

/// Effet d'un déplacement de la lecture, renvoyé à l'appelant.
class ResultatDeplacement {
  const ResultatDeplacement._({
    required this.nouveauSegment,
    this.passageSansSousTitre,
  });

  const ResultatDeplacement._continu()
      : nouveauSegment = false,
        passageSansSousTitre = null;

  /// Vrai si un saut en avant a ouvert un nouveau segment d'écoute.
  final bool nouveauSegment;

  /// Passage laissé sans sous-titre par un saut en avant ; `null` sinon.
  final Bornes? passageSansSousTitre;

  @override
  String toString() =>
      'ResultatDeplacement(nouveauSegment=$nouveauSegment, passage=$passageSansSousTitre)';
}

/// Suivi du segment d'écoute. Piloté par des événements, sans horloge : le
/// moment et la durée de la dictée n'ont aucune entrée dans l'API, donc aucune
/// influence sur les temps.
///
/// Les temps sont des millisecondes de la position de lecture de la vidéo.
class SuiviSegment {
  SuiviSegment({
    Iterable<SegmentExistant> existants = const [],
    int positionInitialeMs = 0,
  })  : _existants = List.of(existants),
        _position = positionInitialeMs,
        _debut = positionInitialeMs,
        _fin = positionInitialeMs {
    if (positionInitialeMs < 0) {
      throw ArgumentError.value(positionInitialeMs, 'positionInitialeMs');
    }
  }

  List<SegmentExistant> _existants;
  final List<Bornes> _passagesSautes = [];

  int _position;

  /// Début de l'écoute du segment courant.
  int _debut;

  /// Position la plus avancée atteinte dans le segment courant.
  int _fin;

  /// Plus petit point de départ non sous-titré d'une lecture avant [_debut]
  /// (retour en arrière réécouté) ; `null` s'il n'y en a pas.
  int? _etendu;

  bool _enPause = false;
  bool _enDictee = false;

  // --- Lecture de l'état ---------------------------------------------------

  int get positionMs => _position;
  bool get enPause => _enPause;
  bool get enDictee => _enDictee;

  /// Début de l'écoute du segment courant (sans l'extension éventuelle).
  int get debutSegmentMs => _debut;

  /// Position la plus avancée atteinte dans le segment courant.
  int get finSegmentMs => _fin;

  /// Vrai s'il y a eu une écoute depuis le dernier sous-titre posé.
  bool get aNouvelleEcoute => _fin > _debut || _etendu != null;

  List<SegmentExistant> get existants => List.unmodifiable(_existants);

  /// Passages sautes qui n'ont toujours pas de sous-titre.
  List<Bornes> get passagesSansSousTitre {
    final couverts = _existants.map((e) => e.bornes).toList();
    final restes = <Bornes>[];
    for (final p in _passagesSautes) {
      restes.addAll(_soustraire(p, couverts));
    }
    restes.sort((a, b) => a.debutMs.compareTo(b.debutMs));
    return List.unmodifiable(restes);
  }

  // --- Événements de lecture -----------------------------------------------

  /// La lecture est à la position [p]. Un [p] supérieur à la position
  /// précédente est une avance continue ; un [p] inférieur est traité comme
  /// un [saut] et renvoyé comme tel. Ignoré pendant une dictée (la vidéo est
  /// en pause, le segment est figé).
  ResultatDeplacement lecture(int p) {
    _verifierPosition(p);
    if (_enDictee) return const ResultatDeplacement._continu();
    if (p < _position) return saut(p);
    if (p > _position) {
      final depart = _departHorsSousTitres(_position);
      if (depart < _debut && (_etendu == null || depart < _etendu!)) {
        _etendu = depart;
      }
      if (p > _fin) _fin = p;
    }
    _position = p;
    return const ResultatDeplacement._continu();
  }

  /// Pause : aucun effet sur les bornes (pause puis reprise = même segment).
  void pause() => _enPause = true;

  /// Reprise : aucun effet sur les bornes.
  void reprise() => _enPause = false;

  /// Saut de la lecture vers [p].
  ///
  /// * [p] jusqu'à la position la plus avancée du segment : même segment
  ///   (retour en arrière ou saut dans le passage déjà écouté). Un retour
  ///   avant le début ne compte qu'une fois relu : voir [lecture].
  /// * [p] au-delà : nouveau segment qui commence en [p]. Le passage saute
  ///   est renvoyé et mémorisé dans [passagesSansSousTitre].
  /// Lève [StateError] pendant une dictée.
  ResultatDeplacement saut(int p) {
    _verifierPosition(p);
    if (_enDictee) {
      throw StateError('Saut impossible pendant une dictée.');
    }
    if (p <= _fin) {
      _position = p;
      return const ResultatDeplacement._continu();
    }
    final saute = p > _debut ? Bornes(_debut, p) : null;
    if (saute != null) _passagesSautes.add(saute);
    _debut = p;
    _fin = p;
    _etendu = null;
    _position = p;
    return ResultatDeplacement._(
        nouveauSegment: true, passageSansSousTitre: saute);
  }

  // --- Dictée --------------------------------------------------------------

  /// La dictée commence. Le segment d'écoute est figé jusqu'à [finDictee]
  /// ou [annulerDictee].
  void debutDictee() {
    if (_enDictee) throw StateError('Une dictée est déjà en cours.');
    _enDictee = true;
  }

  /// La dictée est terminée : renvoie la décision sur les bornes. Ne dépend
  /// que du passage écouté, jamais du moment ni de la durée de la dictée.
  ///
  /// [bornesManuelles] priment sur le calcul (le chevauchement reste
  /// vérifié). La décision n'est appliquée qu'après [valider].
  DecisionDictee finDictee({Bornes? bornesManuelles}) {
    if (!_enDictee) throw StateError('Aucune dictée en cours.');
    _enDictee = false;
    return apercu(bornesManuelles: bornesManuelles);
  }

  /// Abandon de la dictée (échec, annulation) : rien n'est posé, l'écoute est
  /// conservée.
  void annulerDictee() {
    if (!_enDictee) throw StateError('Aucune dictée en cours.');
    _enDictee = false;
  }

  /// Décision calculée sur l'état actuel, sans rien changer. Sert à afficher
  /// les bornes du segment écouté (EF3).
  DecisionDictee apercu({Bornes? bornesManuelles}) {
    final contexte = _Contexte(List.of(_existants), passagesSansSousTitre);
    if (bornesManuelles != null) {
      return contexte.evaluerChevauchement(bornesManuelles);
    }
    if (!aNouvelleEcoute) {
      return ChoixPassageRequis._(
          _position, _existants.isEmpty ? null : _existants.last, contexte);
    }
    final etendu = _etendu;
    if (etendu != null) {
      return ConfirmationRequise._(
        Bornes(etendu, _fin),
        _fin > _debut ? Bornes(_debut, _fin) : null,
        contexte,
      );
    }
    return contexte.evaluerChevauchement(Bornes(_debut, _fin));
  }

  /// Redictée du sous-titre [id] : le texte change, les bornes restent. Ne
  /// touche pas au segment d'écoute en cours et ne demande pas de validation.
  BornesRedictee redicter(String id) {
    final e = _existants.where((e) => e.id == id);
    if (e.isEmpty) throw ArgumentError.value(id, 'id', 'sous-titre inconnu');
    return BornesRedictee._(id, e.first.bornes);
  }

  /// Enregistre la pose du sous-titre [id] avec les bornes décidées : retire
  /// les sous-titres remplacés, ajoute le nouveau et ouvre le segment suivant
  /// à la fin des bornes posées.
  void valider(BornesProposees decision, {required String id}) {
    if (_enDictee) throw StateError('Dictée en cours : appeler finDictee.');
    if (_existants
        .any((e) => e.id == id && !decision.idsARemplacer.contains(id))) {
      throw ArgumentError.value(id, 'id', 'identifiant déjà utilisé');
    }
    _existants = [
      for (final e in _existants)
        if (!decision.idsARemplacer.contains(e.id)) e,
      SegmentExistant(id, decision.bornes),
    ]..sort((a, b) => a.bornes.debutMs.compareTo(b.bornes.debutMs));
    _debut = decision.bornes.finMs;
    _fin = _position > _debut ? _position : _debut;
    _etendu = null;
  }

  // --- Synchronisation avec le modèle --------------------------------------

  /// Remplace la liste des sous-titres connus (après une édition, une
  /// suppression, un décalage en bloc, une annulation, un import). Les bornes
  /// saisies à la main priment : l'appelant fournit ici les bornes finales.
  void synchroniserExistants(Iterable<SegmentExistant> existants) {
    _existants = List.of(existants)
      ..sort((a, b) => a.bornes.debutMs.compareTo(b.bornes.debutMs));
  }

  /// Point de départ d'une lecture ramené à la première partie non sous-titrée :
  /// relire un sous-titre déjà posé n'étend pas le début du segment.
  int _departHorsSousTitres(int q) {
    var depart = q;
    var change = true;
    while (change) {
      change = false;
      for (final e in _existants) {
        if (e.bornes.debutMs <= depart && depart < e.bornes.finMs) {
          depart = e.bornes.finMs;
          change = true;
        }
      }
    }
    return depart;
  }

  void _verifierPosition(int p) {
    if (p < 0) throw ArgumentError.value(p, 'p', 'position négative');
  }
}
