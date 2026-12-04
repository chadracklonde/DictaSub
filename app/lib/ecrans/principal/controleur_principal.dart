import 'dart:async';
import 'dart:math' as math;

import 'package:edition/edition.dart';
import 'package:flutter/foundation.dart';
import 'package:horodatage/horodatage.dart';
import 'package:lisibilite/lisibilite.dart';
import 'package:modele/modele.dart';

import '../../dictee/clips.dart';
import '../../dictee/controleur_dictee.dart';
import '../../dictee/machine_bouton.dart';
import '../../lecture/adaptateur_suivi.dart';
import '../../lecture/controleur_lecture.dart';
import '../../onde/boucle.dart';
import '../../onde/calage.dart';
import '../../onde/format_temps.dart';
import '../../onde/source_onde.dart';
import 'transcripteur.dart';

/// Passage de la vidéo, en millisecondes : les bornes affichées et visées.
class Passage {
  const Passage(this.debutMs, this.finMs);

  final int debutMs;
  final int finMs;

  int get dureeMs => finMs - debutMs;

  @override
  bool operator ==(Object other) =>
      other is Passage && other.debutMs == debutMs && other.finMs == finMs;

  @override
  int get hashCode => Object.hash(debutMs, finMs);

  @override
  String toString() => 'Passage($debutMs-$finMs)';
}

/// Nature du message affiché au-dessus de la liste.
enum TypeAvis { info, enCours, erreur }

/// Un choix proposé à l'utilisateur quand la règle d'horodatage ne peut pas
/// décider seule.
class ChoixDecision {
  const ChoixDecision(this.libelle, this.executer, {this.principal = false});

  final String libelle;
  final bool principal;
  final Future<void> Function() executer;
}

/// Question posée à l'utilisateur (confirmation de début étendu,
/// chevauchement, passage à viser). Rien n'est posé tant qu'il n'a pas
/// répondu ; l'audio dicté est déjà sauvegardé.
class DemandeDecision {
  const DemandeDecision(this.titre, this.message, this.choix);

  final String titre;
  final String message;
  final List<ChoixDecision> choix;
}

/// Logique de l'écran principal « Écouter et dicter », sans interface.
///
/// Elle relie la lecture, le suivi d'horodatage, la dictée, la transcription,
/// l'édition (document, annuler), les alertes de lisibilité et la forme
/// d'onde. Règles tenues ici :
///
/// * le sous-titre prend les bornes du passage écouté (jamais celles de la
///   dictée) ; les bornes manuelles priment ;
/// * corriger ou redicter ne change jamais l'horodatage ;
/// * le sous-titre est posé tout de suite, le texte arrive après la
///   transcription : une panne de réseau ne perd ni le segment ni l'audio.
class ControleurPrincipal extends ChangeNotifier {
  ControleurPrincipal({
    required this.titre,
    required this.lecture,
    required this.suivi,
    required ControleurDictee Function(void Function(ClipDictee clip))
    creerDictee,
    required this.transcripteur,
    required this.onde,
    this.connexion,
    Edition? edition,
    this.configLisibilite = const ConfigurationLisibilite(),
    this.langue,
    String Function()? genererId,
    this.surDocument,
    this.delaiSauvegardeTexte = const Duration(milliseconds: 700),
  }) : _edition = edition ?? Edition.vide(),
       _genererId = genererId ?? _idParDefaut {
    dictee = creerDictee(_surClip);
    _synchroniser();
    _adaptateur = AdaptateurSuivi(
      lecture,
      suivi,
      surDeplacement: _surDeplacement,
    );
    lecture.addListener(_surLecture);
    dictee.addListener(_surDictee);
    _abonnementPositions = lecture.positions.listen(_surPosition);
  }

  static int _compteurId = 0;
  static String _idParDefaut() =>
      'st-${DateTime.now().microsecondsSinceEpoch}-${_compteurId++}';

  /// Durée minimale d'un passage réglé à la main (comme la maquette).
  static const int dureeMinPassageMs = 500;

  /// Pas des boutons − / + des bornes.
  static const int pasBorneMs = 100;

  /// Demi-largeur de la zone où l'on cherche un silence pour caler une borne.
  static const int rayonCalageMs = 1500;

  final String titre;
  final ControleurLecture lecture;
  final SuiviSegment suivi;
  late final ControleurDictee dictee;
  final Transcripteur transcripteur;
  final SourceOnde onde;

  /// Connexion, pour l'indicateur ; peut être absente.
  final EtatConnexion? connexion;
  final ConfigurationLisibilite configLisibilite;
  final String? langue;
  final String Function() _genererId;

  /// Appelé après chaque changement du document (sauvegarde automatique,
  /// branchée sur le stockage du LOT 7).
  final void Function(Document document)? surDocument;
  final Duration delaiSauvegardeTexte;

  late final AdaptateurSuivi _adaptateur;
  late final StreamSubscription<int> _abonnementPositions;
  Edition _edition;
  bool _elimine = false;

  String? _idEdition;
  String? _idActif;
  String? _brouillon;
  Timer? _minuterieTexte;

  bool _boucle = false;
  bool _ecoutePassage = false;
  bool _actionBoucle = false;
  int _indiceVitesse = indiceVitesseNormale;

  Passage? _manuel;
  bool _manuelParBoucle = false;
  int _segmentDebutVu = 0;

  String _avisTexte = 'Sous-titres';
  TypeAvis _avisType = TypeAvis.info;
  DemandeDecision? _demande;
  final Set<String> _enTranscription = {};
  final List<Future<void>> _transcriptions = [];

  bool _dicteeActive = false;
  bool _clipRecu = false;
  bool _manuelDictee = false;
  String? _cibleDictee;

  // --- État lu par l'écran ---------------------------------------------------

  Document get document => _edition.document;

  /// Édition complète (document et historique), pour l'écran Corriger.
  Edition get edition => _edition;

  /// Reprend l'édition modifiée par l'écran Corriger (historique compris) :
  /// le document est resynchronisé et sauvegardé.
  void adopterEdition(Edition e) {
    if (identical(e, _edition)) return;
    _edition = e;
    _apresChangement();
  }
  bool get peutAnnuler => _edition.peutAnnuler;
  bool get peutRetablir => _edition.peutRetablir;

  /// Sous-titre ouvert dans le panneau de correction, ou `null`.
  String? get idEdition => _idEdition;

  /// Dernier sous-titre posé ou ouvert (mis en évidence dans la liste).
  String? get idActif => _idActif;

  bool get enBoucle => _boucle;
  int get indiceVitesse => _indiceVitesse;
  double get vitesse => vitessesLecture[_indiceVitesse];
  bool get ecoutePassage => _ecoutePassage;
  bool get enRegistrement => dictee.etat == EtatDictee.enregistrement;
  bool get enSauvegarde => dictee.etat == EtatDictee.sauvegarde;

  /// Dictée lancée par « Redicter » : on l'arrête en touchant le bouton, même
  /// en mode « maintenir ».
  bool get dicteeManuelle => _manuelDictee;

  ModeDictee get modeDictee => dictee.mode;
  DemandeDecision? get demande => _demande;
  bool estEnTranscription(String id) => _enTranscription.contains(id);
  bool get transcriptionEnCours => _enTranscription.isNotEmpty;

  /// Message au-dessus de la liste. Une erreur de la dictée passe devant.
  String get avisTexte => dictee.message ?? _avisTexte;
  TypeAvis get avisType =>
      dictee.message != null ? TypeAvis.erreur : _avisType;

  /// Sous-titre visé par « Redicter » et par les boutons de bornes : celui
  /// qu'on corrige, ou le dernier posé tant qu'on n'a rien écouté après lui.
  String? get cible {
    final e = _idEdition;
    if (e != null && document.parId(e) != null) return e;
    final a = _idActif;
    if (a != null && document.parId(a) != null && !suivi.aNouvelleEcoute) {
      return a;
    }
    return null;
  }

  /// Passage affiché (bornes, forme d'onde, bouton Écouter) : les bornes du
  /// sous-titre visé, sinon les bornes réglées à la main, sinon le passage
  /// écouté.
  Passage? get passage {
    final c = cible;
    if (c != null) {
      final s = document.parId(c)!;
      return Passage(s.debutMs, s.finMs);
    }
    final m = _manuel;
    if (m != null) return m;
    if (suivi.finSegmentMs > suivi.debutSegmentMs) {
      return Passage(suivi.debutSegmentMs, suivi.finSegmentMs);
    }
    return null;
  }

  /// Texte du panneau de correction (brouillon compris).
  String get texteEdition {
    final e = _idEdition;
    if (e == null) return '';
    return _brouillon ?? document.parId(e)?.texte ?? '';
  }

  /// Alertes de lisibilité d'un texte sur une durée.
  List<AlerteLisibilite> alertes(String texte, int dureeMs) =>
      analyserLisibilite(texte: texte, dureeMs: dureeMs, config: configLisibilite);

  List<AlerteLisibilite> alertesDe(SousTitre s) => alertes(s.texte, s.dureeMs);

  /// Alertes du texte en cours de correction.
  List<AlerteLisibilite> get alertesEdition {
    final s = _idEdition == null ? null : document.parId(_idEdition!);
    return s == null ? const [] : alertes(texteEdition, s.dureeMs);
  }

  /// Sous-titre affiché sur la vidéo à la position de lecture (recherche
  /// dichotomique : la liste est triée et sans chevauchement).
  SousTitre? sousTitreA(int ms) {
    final l = document.sousTitres;
    var bas = 0, haut = l.length - 1;
    while (bas <= haut) {
      final m = (bas + haut) >> 1;
      final s = l[m];
      if (ms < s.debutMs) {
        haut = m - 1;
      } else if (ms > s.finMs) {
        bas = m + 1;
      } else {
        return s;
      }
    }
    return null;
  }

  // --- Lecture ---------------------------------------------------------------

  Future<void> basculerLecture() async {
    if (enRegistrement) return;
    if (lecture.enLecture) {
      _ecoutePassage = false;
      await lecture.pause();
    } else {
      await lecture.lire();
    }
  }

  /// Écouter le passage : retour à son début, lecture, pause automatique à
  /// sa fin (EF18).
  Future<void> ecouterPassage() async {
    if (enRegistrement) return;
    final p = passage;
    if (p == null) {
      _definirAvis('Aucun passage à écouter : lancez la lecture d’abord.',
          TypeAvis.info);
      return;
    }
    _ecoutePassage = true;
    notifyListeners();
    await lecture.allerA(p.debutMs);
    await lecture.lire();
  }

  void basculerBoucle() {
    _boucle = !_boucle;
    if (_boucle) {
      // La boucle tourne sur des bornes figées : le passage écouté grandit à
      // mesure qu'on avance, il ne peut pas servir de limite.
      if (_manuel == null && cible == null) {
        final p = passage;
        if (p != null) {
          _manuel = p;
          _manuelParBoucle = true;
          _segmentDebutVu = suivi.debutSegmentMs;
        }
      }
    } else if (_manuelParBoucle) {
      _manuel = null;
      _manuelParBoucle = false;
    }
    notifyListeners();
  }

  Future<void> changerVitesse() async {
    _indiceVitesse = vitesseSuivante(_indiceVitesse);
    notifyListeners();
    await lecture.reglerVitesse(vitesse);
  }

  /// Déplace la lecture (toucher sur la forme d'onde, raccourcis).
  Future<void> allerA(int ms) async {
    if (enRegistrement) return;
    _ecoutePassage = false;
    await lecture.allerA(ms);
  }

  void _surPosition(int pos) {
    if (_actionBoucle || !lecture.enLecture) return;
    final p = passage;
    if (p == null) return;
    final action = actionBoucle(
      positionMs: pos,
      debutMs: p.debutMs,
      finMs: p.finMs,
      boucle: _boucle,
      ecoutePassage: _ecoutePassage,
    );
    switch (action) {
      case ActionBoucle.aucune:
        return;
      case ActionBoucle.revenirAuDebut:
        // Hors du flux des positions : un saut y émet une position, et un
        // flux synchrone ne peut pas être relancé pendant qu'il émet.
        _actionBoucle = true;
        unawaited(
          Future<void>.microtask(
            () => lecture.allerA(p.debutMs),
          ).whenComplete(() => _actionBoucle = false),
        );
      case ActionBoucle.mettreEnPause:
        _ecoutePassage = false;
        _actionBoucle = true;
        unawaited(
          Future<void>.microtask(
            lecture.pause,
          ).whenComplete(() => _actionBoucle = false),
        );
    }
  }

  void _surLecture() {
    // Un nouveau segment d'écoute rend caducs les réglages manuels.
    if (_manuel != null && suivi.debutSegmentMs != _segmentDebutVu) {
      _manuel = null;
      _manuelParBoucle = false;
    }
    notifyListeners();
  }

  void _surDeplacement(ResultatDeplacement r) {
    final p = r.passageSansSousTitre;
    if (p != null) {
      _definirAvis(
        'Passage sans sous-titre : ${formaterPlage(p.debutMs, p.finMs)}.',
        TypeAvis.info,
      );
    }
  }

  // --- Bornes ----------------------------------------------------------------

  /// Bouton « − » ou « + » de la borne de début ou de fin (pas de 0,1 s).
  void deplacerBorne({required bool debut, required int deltaMs}) {
    final p = passage ?? _passageVide();
    final nouveau = debut
        ? Passage(p.debutMs + deltaMs, p.finMs)
        : Passage(p.debutMs, p.finMs + deltaMs);
    _poserPassage(nouveau, ancien: p);
  }

  Passage _passageVide() => Passage(
    suivi.debutSegmentMs,
    suivi.debutSegmentMs + dureeMinPassageMs,
  );

  void _poserPassage(Passage nouveau, {required Passage ancien}) {
    final duree = lecture.dureeMs;
    if (nouveau.debutMs < 0 ||
        (duree > 0 && nouveau.finMs > duree) ||
        (nouveau.dureeMs < dureeMinPassageMs &&
            nouveau.dureeMs <= ancien.dureeMs)) {
      _definirAvis(
        nouveau.debutMs < 0 || (duree > 0 && nouveau.finMs > duree)
            ? 'Borne hors de la vidéo.'
            : 'Passage trop court : 0,5 s au minimum.',
        TypeAvis.erreur,
      );
      return;
    }
    final c = cible;
    if (c != null) {
      final r = document.ajusterBornes(
        c,
        debutMs: nouveau.debutMs,
        finMs: nouveau.finMs,
      );
      _appliquer(r, chevauchement: 'Ce réglage chevaucherait un autre sous-titre.');
    } else {
      _manuel = nouveau;
      _manuelParBoucle = false;
      _segmentDebutVu = suivi.debutSegmentMs;
      notifyListeners();
    }
  }

  /// Cale la borne sur le silence le plus proche (EF20).
  Future<void> caler({required bool debut}) async {
    final p = passage;
    if (p == null) return;
    final bord = debut ? p.debutMs : p.finMs;
    const nombre = 60;
    const pas = rayonCalageMs * 2 ~/ nombre;
    final fenetre = math.max(0, bord - rayonCalageMs);
    final nom = debut ? 'Début' : 'Fin';
    try {
      final pics = await onde.pics(
        debutMs: fenetre,
        finMs: fenetre + nombre * pas,
        nombre: nombre,
      );
      final calage = proposerCalage(
        pics: pics,
        debutFenetreMs: fenetre,
        pasMs: pas,
        bordMs: bord,
        rayonMs: rayonCalageMs,
      );
      if (calage == null) {
        _definirAvis(
          '$nom : aucun silence à moins de 1,5 s.',
          TypeAvis.info,
        );
        return;
      }
      _poserPassage(
        debut
            ? Passage(calage.positionMs, p.finMs)
            : Passage(p.debutMs, calage.positionMs),
        ancien: p,
      );
      _definirAvis(
        '$nom calé sur un silence : ${formaterTemps(calage.positionMs)}.',
        TypeAvis.info,
      );
    } catch (e) {
      _definirAvis('Forme d’onde indisponible : $e', TypeAvis.erreur);
    }
  }

  // --- Correction ------------------------------------------------------------

  /// Ouvre le sous-titre [id] : vidéo en pause, lecture placée à son début.
  Future<void> ouvrir(String id) async {
    if (enRegistrement || document.parId(id) == null) return;
    validerBrouillon();
    _ecoutePassage = false;
    _idEdition = id;
    _idActif = id;
    _brouillon = null;
    notifyListeners();
    await lecture.pause();
    await lecture.allerA(document.parId(id)!.debutMs);
  }

  /// Ferme le panneau de correction.
  void terminer() {
    validerBrouillon();
    _idEdition = null;
    notifyListeners();
  }

  /// Saisie au clavier : le texte est enregistré après une courte pause de
  /// frappe (sauvegarde automatique), sans toucher à l'horodatage.
  void changerTexte(String texte) {
    if (_idEdition == null) return;
    _brouillon = texte;
    _minuterieTexte?.cancel();
    _minuterieTexte = Timer(delaiSauvegardeTexte, validerBrouillon);
    notifyListeners();
  }

  /// Enregistre tout de suite le texte en cours de saisie.
  void validerBrouillon() {
    _minuterieTexte?.cancel();
    final e = _idEdition, b = _brouillon;
    _brouillon = null;
    if (e == null || b == null) return;
    _appliquer(document.corrigerTexte(e, b));
  }

  /// Bouton « Redicter » du panneau : démarre une dictée sur le sous-titre
  /// ouvert, à arrêter en touchant le bouton Dicter.
  void redicterManuellement() {
    if (_idEdition == null || enRegistrement || enSauvegarde) return;
    validerBrouillon();
    _manuelDictee = true;
    dictee.activationAccessible();
  }

  /// Annule la dernière action d'édition (EF23).
  void annuler() {
    validerBrouillon();
    final e = _edition.annuler();
    if (e == null) return;
    _edition = e;
    _apresChangement();
    _definirAvis('Dernière action annulée.', TypeAvis.info);
  }

  void retablir() {
    final e = _edition.retablir();
    if (e == null) return;
    _edition = e;
    _apresChangement();
    _definirAvis('Action rétablie.', TypeAvis.info);
  }

  // --- Dictée ----------------------------------------------------------------

  void _surDictee() {
    final etat = dictee.etat;
    if (etat == EtatDictee.enregistrement && !_dicteeActive) {
      _dicteeActive = true;
      _clipRecu = false;
      _cibleDictee = cible;
      _ecoutePassage = false;
      unawaited(lecture.pause());
      if (!suivi.enDictee) suivi.debutDictee();
    } else if (_dicteeActive &&
        (etat == EtatDictee.inactif || etat == EtatDictee.erreur)) {
      _dicteeActive = false;
      _manuelDictee = false;
      if (!_clipRecu && suivi.enDictee) suivi.annulerDictee();
    }
    notifyListeners();
  }

  Bornes? get _bornesManuelles {
    final m = _manuel;
    return (m != null && m.finMs > m.debutMs) ? Bornes(m.debutMs, m.finMs) : null;
  }

  void _surClip(ClipDictee clip) {
    _clipRecu = true;
    final id = _cibleDictee;
    if (id != null && document.parId(id) != null) {
      if (suivi.enDictee) suivi.annulerDictee();
      unawaited(_redicter(id, clip));
      return;
    }
    if (!suivi.enDictee) suivi.debutDictee();
    final decision = suivi.finDictee(bornesManuelles: _bornesManuelles);
    unawaited(_resoudre(decision, clip));
  }

  Future<void> _resoudre(DecisionDictee d, ClipDictee clip) async {
    switch (d) {
      case BornesProposees():
        _demande = null;
        _poser(d, clip);
      case BornesRedictee():
        _demande = null;
        await _redicter(d.id, clip);
      case ConfirmationRequise():
        _demander(
          DemandeDecision(
            'Étendre le début du sous-titre ?',
            'Vous avez réécouté un passage avant le début du segment, à partir '
                'de ${formaterTemps(d.bornesEtendues.debutMs)}. '
                'Le sous-titre doit-il commencer là ?',
            [
              ChoixDecision(
                'Étendre le début',
                () => _resoudre(d.etendre(), clip),
                principal: true,
              ),
              if (d.bornesSansExtension != null)
                ChoixDecision(
                  'Garder le début',
                  () => _resoudre(d.garder(), clip),
                ),
              ChoixDecision('Annuler', () async => _abandonner(clip)),
            ],
          ),
        );
      case ChevauchementDetecte():
        final n = d.conflits.length;
        _demander(
          DemandeDecision(
            'Chevauchement',
            n == 1
                ? 'Le passage recouvre un sous-titre existant.'
                : 'Le passage recouvre $n sous-titres existants.',
            [
              if (d.ajustementPossible)
                ChoixDecision(
                  'Ajuster au passage libre',
                  () => _resoudre(d.ajuster(), clip),
                  principal: true,
                ),
              ChoixDecision(
                n == 1 ? 'Remplacer le sous-titre' : 'Remplacer les sous-titres',
                () => _resoudre(d.remplacer(), clip),
              ),
              ChoixDecision('Annuler', () async => _abandonner(clip)),
            ],
          ),
        );
      case ChoixPassageRequis():
        final dernier = d.dernierSousTitre;
        _demander(
          DemandeDecision(
            'Quel passage viser ?',
            'Vous n’avez rien écouté depuis le dernier sous-titre. '
                'Écoutez un passage, ou redictez le dernier sous-titre.',
            [
              if (dernier != null)
                ChoixDecision(
                  'Redicter le dernier sous-titre',
                  () => _resoudre(suivi.redicter(dernier.id), clip),
                  principal: true,
                ),
              ChoixDecision('Annuler', () async => _abandonner(clip)),
            ],
          ),
        );
      case Annulation():
        _abandonner(clip);
    }
  }

  void _demander(DemandeDecision d) {
    _demande = DemandeDecision(d.titre, d.message, [
      for (final c in d.choix)
        ChoixDecision(
          c.libelle,
          () async {
            _demande = null;
            notifyListeners();
            await c.executer();
          },
          principal: c.principal,
        ),
    ]);
    _definirAvis('Choisissez comment placer la dictée.', TypeAvis.info);
  }

  void _abandonner(ClipDictee clip) {
    _demande = null;
    _definirAvis(
      'Dictée annulée. L’audio reste sauvegardé sur l’appareil.',
      TypeAvis.info,
    );
  }

  String? _nomClip(ClipDictee clip) {
    final chemin = clip.cheminUtile;
    final i = chemin.lastIndexOf(RegExp(r'[/\\]'));
    return i < 0 ? chemin : chemin.substring(i + 1);
  }

  /// Pose un nouveau sous-titre aux bornes décidées par la règle
  /// d'horodatage, texte vide, puis lance la transcription.
  void _poser(BornesProposees p, ClipDictee clip) {
    final id = _genererId();
    final nouveau = SousTitre(
      id: id,
      debutMs: p.bornes.debutMs,
      finMs: p.bornes.finMs,
      texte: '',
      clipAudio: _nomClip(clip),
    );
    var r = document.inserer(nouveau);
    if (r is Conflit && p.idsARemplacer.isNotEmpty) {
      r = r.resoudre(Resolution.remplacer);
    }
    if (r is! Succes) {
      _appliquer(r, chevauchement: 'Placement impossible : chevauchement.');
      _definirAvis(
        'Le sous-titre n’a pas pu être placé. L’audio reste sauvegardé.',
        TypeAvis.erreur,
      );
      return;
    }
    // Le suivi enregistre la pose avant la synchronisation du document :
    // il refuse un identifiant déjà connu.
    suivi.valider(p, id: id);
    _appliquer(r);
    _manuel = null;
    _manuelParBoucle = false;
    _idActif = id;
    if (_idEdition != null) _idEdition = null;
    _transcrire(id, clip, redictee: false);
    notifyListeners();
  }

  Future<void> _redicter(String id, ClipDictee clip) async {
    // Le texte change, jamais les bornes.
    _idActif = id;
    _transcrire(id, clip, redictee: true);
    notifyListeners();
  }

  void _transcrire(String id, ClipDictee clip, {required bool redictee}) {
    _enTranscription.add(id);
    _definirAvis('Transcription en cours…', TypeAvis.enCours);
    final tache = _executerTranscription(id, clip, redictee: redictee);
    _transcriptions.add(tache);
    unawaited(tache.whenComplete(() => _transcriptions.remove(tache)));
  }

  Future<void> _executerTranscription(
    String id,
    ClipDictee clip, {
    required bool redictee,
  }) async {
    try {
      final r = await transcripteur.transcrire(
        cheminAudio: clip.cheminUtile,
        duree: clip.dureeUtile,
        langue: langue,
      );
      final texte = r.texte.trim();
      final s = document.parId(id);
      if (s == null) {
        _definirAvis(
          'Sous-titre supprimé pendant la transcription. L’audio est gardé.',
          TypeAvis.info,
        );
      } else if (texte.isEmpty) {
        _definirAvis(
          'Aucune parole reconnue. Redictez, ou écrivez le texte au clavier.',
          TypeAvis.erreur,
        );
      } else if (!redictee && s.texte.isNotEmpty) {
        _definirAvis(
          'Le texte a déjà été écrit : la transcription n’a pas été appliquée.',
          TypeAvis.info,
        );
      } else {
        if (_idEdition == id) _brouillon = null;
        final ok = _appliquer(
          document.redicter(id, texte: texte, clipAudio: _nomClip(clip)),
        );
        if (ok) {
          _definirAvis(
            redictee
                ? 'Texte redicté · horodatage conservé'
                : 'Texte transcrit · horodatage du passage écouté',
            TypeAvis.info,
          );
        }
      }
    } on MoteurNonConfigure catch (e) {
      _definirAvis(
        '${e.message} Le sous-titre est posé avec votre audio : écrivez le '
        'texte au clavier.',
        TypeAvis.info,
      );
    } on ErreurTranscription catch (e) {
      _definirAvis(
        'Transcription impossible : ${e.message} La dictée est conservée ; '
        'écrivez le texte ou redictez.',
        TypeAvis.erreur,
      );
    } catch (e) {
      _definirAvis(
        'Transcription impossible : $e. La dictée est conservée.',
        TypeAvis.erreur,
      );
    } finally {
      _enTranscription.remove(id);
      notifyListeners();
    }
  }

  /// Attend la fin des transcriptions en cours (tests, fermeture).
  Future<void> attendreTranscriptions() async {
    while (_transcriptions.isNotEmpty) {
      await Future.wait(List.of(_transcriptions));
    }
  }

  // --- Interne ---------------------------------------------------------------

  /// Applique un résultat d'édition ; faux (avec message) en cas de refus.
  bool _appliquer(Resultat r, {String? chevauchement}) {
    switch (r) {
      case Succes():
        _edition = _edition.appliquer(r);
        _apresChangement();
        return true;
      case Conflit():
        _definirAvis(
          chevauchement ?? 'Cette action chevaucherait un autre sous-titre.',
          TypeAvis.erreur,
        );
        return false;
      case Invalide():
        if (r.motif != MotifInvalide.sansEffet) {
          _definirAvis(r.message, TypeAvis.erreur);
        }
        return false;
    }
  }

  void _apresChangement() {
    if (_idEdition != null && document.parId(_idEdition!) == null) {
      _idEdition = null;
    }
    _synchroniser();
    surDocument?.call(document);
    notifyListeners();
  }

  void _synchroniser() {
    suivi.synchroniserExistants([
      for (final s in document.sousTitres)
        if (s.finMs > s.debutMs)
          SegmentExistant(s.id, Bornes(s.debutMs, s.finMs)),
    ]);
  }

  void _definirAvis(String texte, TypeAvis type) {
    _avisTexte = texte;
    _avisType = type;
    notifyListeners();
  }

  /// Signale un problème venu de l'extérieur (sauvegarde en échec, par
  /// exemple), affiché comme une erreur au-dessus de la liste.
  void annoncerErreur(String texte) => _definirAvis(texte, TypeAvis.erreur);

  /// Règle l'avis depuis l'extérieur (export simulé, par exemple).
  void annoncer(String texte) => _definirAvis(texte, TypeAvis.info);

  @override
  void notifyListeners() {
    if (!_elimine) super.notifyListeners();
  }

  @override
  void dispose() {
    if (_elimine) return;
    validerBrouillon();
    _elimine = true;
    _minuterieTexte?.cancel();
    lecture.removeListener(_surLecture);
    dictee.removeListener(_surDictee);
    unawaited(_abonnementPositions.cancel());
    unawaited(_adaptateur.liberer());
    dictee.dispose();
    super.dispose();
  }
}
