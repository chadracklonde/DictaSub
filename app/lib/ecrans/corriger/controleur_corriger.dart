import 'dart:async';

import 'package:dictasub/dictee/clips.dart';
import 'package:dictasub/dictee/controleur_dictee.dart';
import 'package:edition/edition.dart';
import 'package:flutter/foundation.dart';
import 'package:lisibilite/lisibilite.dart';
import 'package:modele/modele.dart';

import '../principal/transcripteur.dart' show MoteurNonConfigure;
import 'format_temps.dart';
import 'transcripteur.dart';

/// Ce que l'écran montre pour le sous-titre corrigé.
enum PhaseCorriger {
  /// Le sous-titre existe : bornes, texte, alertes.
  edition,

  /// Le sous-titre vient d'être supprimé (on peut annuler).
  supprime,

  /// Le découpage proposé vient d'être accepté.
  decoupe,

  /// Redictée : en attente d'une dictée, ou transcription en cours.
  redictee,
}

/// Bord d'un sous-titre.
enum Bord { debut, fin }

/// Une action de l'utilisateur = un ou plusieurs enregistrements dans
/// l'historique (le découpage en produit plusieurs, annulés d'un coup).
class _Groupe {
  _Groupe(this.entrees, this.avant, this.apres);
  final int entrees;
  final PhaseCorriger avant;
  final PhaseCorriger apres;
}

/// Logique de l'écran « Corriger un sous-titre » (EF9, EF12, EF13, EF22, EF23,
/// EF25), sans interface.
///
/// Règle centrale : ni la correction ni la redictée ne changent les temps.
/// Seul [ajuster] (EF9) touche aux bornes, et le découpage n'agit qu'à
/// l'intérieur des bornes du passage écouté.
///
/// Les conflits de chevauchement ne sont jamais résolus en silence : [conflit]
/// reste affiché jusqu'à [resoudreConflit] ou [abandonnerConflit].
class ControleurCorriger extends ChangeNotifier {
  ControleurCorriger({
    required Edition edition,
    required this.idSousTitre,
    required this.transcripteur,
    this.dictee,
    this.config = const ConfigurationLisibilite(),
    this.surChangement,
    String Function()? genererId,
  }) : _edition = edition,
       _genererId = genererId ?? _idParDefaut {
    final s = edition.document.parId(idSousTitre);
    if (s == null) {
      throw ArgumentError('Sous-titre inconnu : $idSousTitre');
    }
    _brouillon = s.texte;
    _dernierClipVu = dictee?.dernierClip?.id;
    dictee?.addListener(_surDictee);
  }

  /// Pas d'ajustement des bornes (EF9).
  static const pasMs = 100;

  /// Durée minimale d'un sous-titre (maquette : 0,5 s).
  static const dureeMinimaleMs = 500;

  final String idSousTitre;
  final Transcripteur transcripteur;

  /// Contrôleur de dictée (celui du bouton Dicter), pour la redictée.
  final ControleurDictee? dictee;
  final ConfigurationLisibilite config;

  /// Appelé après chaque changement du document, pour la sauvegarde
  /// automatique par l'appelant.
  final void Function(Edition edition)? surChangement;

  final String Function() _genererId;

  static int _compteurId = 0;
  static String _idParDefaut() =>
      'st-${DateTime.now().microsecondsSinceEpoch}-${_compteurId++}';

  Edition _edition;
  late String _brouillon;
  PhaseCorriger _phase = PhaseCorriger.edition;
  String? _notice;
  bool _noticeErreur = false;
  Conflit? _conflit;
  final List<_Groupe> _pile = [];
  final List<_Groupe> _futur = [];

  // Redictée
  bool _transcription = false;
  ClipDictee? _clipEnAttente;
  String? _erreurRedictee;
  String? _dernierClipVu;
  int _jeton = 0;
  bool _elimine = false;

  // ------------------------------------------------------------------ lecture

  Edition get edition => _edition;
  PhaseCorriger get phase => _phase;

  /// Le sous-titre, ou `null` s'il est supprimé.
  SousTitre? get sousTitre => _edition.document.parId(idSousTitre);

  /// Texte en cours de saisie (pas encore enregistré dans le document).
  String get brouillon => _brouillon;

  /// Message d'état (supprimé, redicté, refus…), à afficher en `status`.
  String? get notice => _notice;
  bool get noticeEstErreur => _noticeErreur;

  /// Conflit de chevauchement en attente de décision, sinon `null`.
  Conflit? get conflit => _conflit;

  /// Annulation possible : seulement les actions faites depuis l'ouverture de
  /// l'écran (l'historique plus ancien appartient aux autres écrans).
  bool get peutAnnuler => _pile.isNotEmpty;
  bool get peutRetablir => _futur.isNotEmpty;

  bool get transcriptionEnCours => _transcription;

  /// Clip dicté conservé dont la transcription a échoué.
  ClipDictee? get clipEnAttente => _clipEnAttente;
  String? get erreurRedictee => _erreurRedictee;

  int get debutMs => sousTitre?.debutMs ?? 0;
  int get finMs => sousTitre?.finMs ?? 0;
  int get dureeMs => finMs - debutMs;

  int get caracteres => compterCaracteres(_brouillon);

  /// Caractères par seconde du brouillon sur la durée du passage.
  double get caracteresParSeconde {
    final chars = lignesDuTexte(
      _brouillon,
    ).fold<int>(0, (n, l) => n + compterCaracteres(l));
    if (dureeMs <= 0) return chars > 0 ? double.infinity : 0;
    return chars * 1000 / dureeMs;
  }

  /// Alertes de lisibilité du brouillon (EF22).
  List<AlerteLisibilite> get alertes => sousTitre == null
      ? const []
      : analyserLisibilite(texte: _brouillon, dureeMs: dureeMs, config: config);

  /// Découpage proposé si le brouillon est trop long (EF25), sinon `null`.
  /// C'est une valeur : rien n'est appliqué avant [accepterDecoupage].
  PropositionDecoupage? get proposition {
    if (_phase != PhaseCorriger.edition || sousTitre == null) return null;
    final p = proposerDecoupage(
      texte: _brouillon,
      debutMs: debutMs,
      finMs: finMs,
      config: config,
    );
    return p.decoupageNecessaire ? p : null;
  }

  // ------------------------------------------------------------------- texte

  void modifierBrouillon(String texte) {
    if (texte == _brouillon) return;
    _brouillon = texte;
    _notice = null;
    _notifier();
  }

  /// Enregistre le brouillon dans le document (EF12) : temps inchangés.
  /// Appelé à la fin de la saisie et avant toute autre action.
  void validerBrouillon({bool silencieux = false}) {
    final s = sousTitre;
    if (s == null || _brouillon == s.texte) return;
    final r = _edition.document.corrigerTexte(idSousTitre, _brouillon);
    if (r is Succes) {
      _enregistrer([r], _phase, _phase);
    }
    if (!silencieux) _notifier();
  }

  // ------------------------------------------------------------------- bornes

  /// Déplace un bord de [deltaMs] (±[pasMs]) (EF9). Un chevauchement produit
  /// un [conflit] à trancher ; rien n'est appliqué d'office.
  void ajuster(Bord bord, int deltaMs) {
    final s = sousTitre;
    if (s == null || _phase != PhaseCorriger.edition) return;
    validerBrouillon(silencieux: true);
    _conflit = null;
    final debut = bord == Bord.debut ? s.debutMs + deltaMs : s.debutMs;
    final fin = bord == Bord.fin ? s.finMs + deltaMs : s.finMs;
    if (debut < 0) {
      return _refus('Le début ne peut pas passer avant 00:00,0.');
    }
    if (fin - debut < dureeMinimaleMs) {
      return _refus('Durée minimale d’un sous-titre : 0,5 s.');
    }
    _traiter(_edition.document.ajusterBornes(idSousTitre, debutMs: debut, finMs: fin));
  }

  // ----------------------------------------------------------------- conflits

  /// Tranche un conflit : remplacer, ajuster les voisins, ajuster ce
  /// sous-titre. Si la solution choisie ne suffit pas, le conflit reste
  /// affiché avec la raison.
  void resoudreConflit(Resolution resolution) {
    final c = _conflit;
    if (c == null) return;
    final r = c.resoudre(resolution);
    switch (r) {
      case Succes():
        _conflit = null;
        _appliquerSucces(r);
      case Conflit():
        _conflit = r;
        _notice =
            'Cette solution ne suffit pas : certains sous-titres seraient '
            'recouverts en entier ou coupés en deux. Choisissez une autre '
            'solution ou annulez.';
        _noticeErreur = true;
      case Invalide():
        _notice = r.message;
        _noticeErreur = true;
    }
    _notifier();
  }

  /// Renonce à l'opération en conflit ; le document n'a pas changé.
  void abandonnerConflit() {
    if (_conflit == null) return;
    _conflit = null;
    _notice = 'Opération annulée : rien n’a changé.';
    _noticeErreur = false;
    _notifier();
  }

  // -------------------------------------------------------------- suppression

  /// EF23. Supprime le sous-titre ; [annuler] le ramène.
  void supprimer() {
    if (sousTitre == null || _phase != PhaseCorriger.edition) return;
    validerBrouillon(silencieux: true);
    _conflit = null;
    final r = _edition.document.supprimer(idSousTitre);
    if (r is Succes) {
      _enregistrer([r], PhaseCorriger.edition, PhaseCorriger.supprime);
      _phase = PhaseCorriger.supprime;
      _notice =
          'Sous-titre supprimé. Touchez « Annuler l’action » pour le retrouver.';
      _noticeErreur = false;
    } else {
      _signaler(r);
    }
    _notifier();
  }

  // ---------------------------------------------------------------- découpage

  /// EF25. Applique la proposition de découpage, validée par l'utilisateur.
  /// Les nouveaux sous-titres couvrent exactement le passage écouté ; le
  /// premier garde l'identifiant (et le clip audio) de l'original.
  void accepterDecoupage() {
    if (_phase != PhaseCorriger.edition || sousTitre == null) return;
    validerBrouillon(silencieux: true);
    final p = proposition;
    if (p == null) return;
    _conflit = null;
    final avant = _edition;
    final resultats = <Succes>[];
    Edition courant = _edition;
    Resultat etape(Resultat r) {
      if (r is Succes) {
        courant = courant.appliquer(r);
        resultats.add(r);
      }
      return r;
    }

    final premier = p.segments.first;
    var ok = true;
    if (premier.texte != sousTitre!.texte) {
      ok = etape(courant.document.corrigerTexte(idSousTitre, premier.texte)) is Succes;
    }
    ok =
        ok &&
        etape(
              courant.document.ajusterBornes(
                idSousTitre,
                debutMs: premier.debutMs,
                finMs: premier.finMs,
              ),
            )
            is Succes;
    for (final seg in p.segments.skip(1)) {
      if (!ok) break;
      ok = etape(
            courant.document.inserer(
              SousTitre(
                id: _genererId(),
                debutMs: seg.debutMs,
                finMs: seg.finMs,
                texte: seg.texte,
              ),
            ),
          )
          is Succes;
    }
    if (!ok) {
      // Aucun état intermédiaire n'est gardé.
      _edition = avant;
      _notice = 'Le découpage n’a pas pu être appliqué : rien n’a changé.';
      _noticeErreur = true;
      _notifier();
      return;
    }
    _edition = courant;
    _pile.add(_Groupe(resultats.length, PhaseCorriger.edition, PhaseCorriger.decoupe));
    _futur.clear();
    _phase = PhaseCorriger.decoupe;
    _brouillon = sousTitre!.texte;
    _notice =
        'Le passage contient maintenant ${p.segments.length} sous-titres. '
        'Touchez « Annuler l’action » pour revenir au texte d’origine.';
    _noticeErreur = false;
    surChangement?.call(_edition);
    _notifier();
  }

  // ----------------------------------------------------------------- redictée

  /// EF13. Passe en attente de dictée : le bouton Dicter apparaît, les bornes
  /// du sous-titre ne bougent pas.
  void commencerRedictee() {
    if (_phase != PhaseCorriger.edition || sousTitre == null) return;
    validerBrouillon(silencieux: true);
    _conflit = null;
    _phase = PhaseCorriger.redictee;
    _notice = null;
    _clipEnAttente = null;
    _erreurRedictee = null;
    _dernierClipVu = dictee?.dernierClip?.id;
    _notifier();
  }

  /// Renonce à la redictée ; le clip éventuel reste sur le disque.
  void annulerRedictee() {
    if (_phase != PhaseCorriger.redictee) return;
    _jeton++;
    _transcription = false;
    _clipEnAttente = null;
    _erreurRedictee = null;
    _phase = PhaseCorriger.edition;
    _notifier();
  }

  void _surDictee() {
    final clip = dictee?.dernierClip;
    if (clip == null || clip.id == _dernierClipVu) return;
    _dernierClipVu = clip.id;
    if (_phase == PhaseCorriger.redictee && !_transcription) {
      unawaited(traiterClip(clip));
    }
  }

  /// Transcrit [clip] et remplace le texte en gardant les bornes (EF13).
  /// En cas d'échec, le clip est conservé et [reessayerTranscription] est
  /// possible.
  Future<void> traiterClip(ClipDictee clip) async {
    if (_phase != PhaseCorriger.redictee || sousTitre == null) return;
    if (!clip.voixDetectee) {
      _clipEnAttente = null;
      _erreurRedictee = 'Aucune voix détectée. Dictez de nouveau.';
      _notifier();
      return;
    }
    final jeton = ++_jeton;
    _transcription = true;
    _clipEnAttente = clip;
    _erreurRedictee = null;
    _notifier();
    String texte;
    try {
      texte = (await transcripteur.transcrire(clip)).trim();
    } catch (e) {
      if (jeton != _jeton || _elimine) return;
      _transcription = false;
      _erreurRedictee = e is MoteurNonConfigure
          ? 'Aucun moteur de transcription n\'est configuré. Votre dictée '
                'est conservée : écrivez le texte au clavier.'
          : 'La transcription a échoué. Votre dictée est conservée : '
                'réessayez, ou dictez de nouveau.';
      _notifier();
      return;
    }
    if (jeton != _jeton || _elimine) return;
    _transcription = false;
    if (texte.isEmpty) {
      _clipEnAttente = null;
      _erreurRedictee = 'Aucun texte reconnu. Dictez de nouveau.';
      _notifier();
      return;
    }
    final r = _edition.document.redicter(
      idSousTitre,
      texte: texte,
      clipAudio: clip.cheminUtile,
    );
    if (r is Succes) {
      _enregistrer([r], PhaseCorriger.redictee, PhaseCorriger.edition);
      _phase = PhaseCorriger.edition;
      _brouillon = texte;
      _clipEnAttente = null;
      _notice =
          'Texte redicté. Le sous-titre garde son passage : '
          '${formaterPassage(debutMs, finMs)}.';
      _noticeErreur = false;
    } else {
      _erreurRedictee = r is Invalide ? r.message : 'Redictée impossible.';
    }
    _notifier();
  }

  Future<void> reessayerTranscription() async {
    final clip = _clipEnAttente;
    if (clip == null || _transcription) return;
    await traiterClip(clip);
  }

  // ----------------------------------------------------- annuler / rétablir

  /// Annule la dernière action faite sur cet écran (EF23).
  void annuler() {
    if (_pile.isEmpty || _transcription) return;
    final g = _pile.last;
    Edition? e = _edition;
    for (var i = 0; i < g.entrees && e != null; i++) {
      e = e.annuler();
    }
    if (e == null) return;
    _pile.removeLast();
    _futur.add(g);
    _edition = e;
    _apresHistorique(g.avant, 'Action annulée.');
  }

  void retablir() {
    if (_futur.isEmpty || _transcription) return;
    final g = _futur.last;
    Edition? e = _edition;
    for (var i = 0; i < g.entrees && e != null; i++) {
      e = e.retablir();
    }
    if (e == null) return;
    _futur.removeLast();
    _pile.add(g);
    _edition = e;
    _apresHistorique(g.apres, 'Action rétablie.');
  }

  void _apresHistorique(PhaseCorriger cible, String message) {
    _conflit = null;
    _clipEnAttente = null;
    _erreurRedictee = null;
    _noticeErreur = false;
    final s = sousTitre;
    if (s == null) {
      _phase = PhaseCorriger.supprime;
      _notice =
          'Sous-titre supprimé. Touchez « Annuler l’action » pour le retrouver.';
    } else {
      _brouillon = s.texte;
      // On ne revient jamais dans l'attente d'une dictée ni sur « supprimé ».
      _phase = cible == PhaseCorriger.decoupe
          ? PhaseCorriger.decoupe
          : PhaseCorriger.edition;
      _notice = message;
    }
    surChangement?.call(_edition);
    _notifier();
  }

  // ------------------------------------------------------------------ interne

  void _traiter(Resultat r) {
    switch (r) {
      case Succes():
        _appliquerSucces(r);
      case Conflit():
        _conflit = r;
        _notice = null;
      case Invalide():
        _signaler(r);
    }
    _notifier();
  }

  void _appliquerSucces(Succes r) {
    _enregistrer([r], _phase, _phase);
    _notice = null;
    _noticeErreur = false;
  }

  void _signaler(Resultat r) {
    _notice = r is Invalide ? r.message : 'Action impossible.';
    _noticeErreur = true;
  }

  void _refus(String message) {
    _notice = message;
    _noticeErreur = true;
    _notifier();
  }

  void _enregistrer(List<Succes> r, PhaseCorriger avant, PhaseCorriger apres) {
    for (final s in r) {
      _edition = _edition.appliquer(s);
    }
    _pile.add(_Groupe(r.length, avant, apres));
    _futur.clear();
    surChangement?.call(_edition);
  }

  void _notifier() {
    if (!_elimine) notifyListeners();
  }

  @override
  void dispose() {
    _elimine = true;
    dictee?.removeListener(_surDictee);
    super.dispose();
  }
}
