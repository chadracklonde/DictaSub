import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'clips.dart';
import 'enregistreur.dart';
import 'machine_bouton.dart';
import 'wav.dart';

enum EtatDictee { inactif, enregistrement, sauvegarde, erreur }

/// Contrôleur de la dictée : relie la machine à états du bouton, l'enregistreur
/// et le dossier de clips.
///
/// Règle centrale : l'audio est écrit sur le disque au fil de l'eau, avant
/// toute transcription ou tout envoi. Tout arrêt (relâchement, perte de
/// focus, appel entrant, permission retirée, fermeture du contrôleur) passe
/// par la même sauvegarde propre.
class ControleurDictee extends ChangeNotifier {
  ControleurDictee({
    required Enregistreur enregistreur,
    required DossierClips dossier,
    ModeDictee mode = ModeDictee.maintenir,
    this.dureeMinimale = const Duration(milliseconds: 300),
    this.delaiFinFlux = const Duration(seconds: 3),
    MachineBoutonDicter? machine,
    this.surClipPret,
  }) : _enregistreur = enregistreur,
       // ignore: prefer_initializing_formals
       _dossier = dossier,
       _machine = machine ?? MachineBoutonDicter(mode: mode) {
    _abonnementInterruptions = enregistreur.interruptions.listen(_interrompre);
  }

  final Enregistreur _enregistreur;
  final DossierClips _dossier;
  final MachineBoutonDicter _machine;

  /// Un clip plus court que cela, issu d'un appui ou d'un relâchement, est
  /// écarté (appui involontaire). Un clip interrompu de l'extérieur est
  /// toujours gardé.
  final Duration dureeMinimale;

  /// Attente maximale de la fin du flux audio après la demande d'arrêt.
  final Duration delaiFinFlux;

  /// Appelé quand un clip complet est sur le disque. C'est seulement ici que
  /// la transcription ou l'envoi réseau peuvent commencer.
  final void Function(ClipDictee clip)? surClipPret;

  StreamSubscription<InterruptionEnregistreur>? _abonnementInterruptions;
  Future<void> _file = Future<void>.value();
  ClipEnCours? _clip;
  Future<void>? _ecoute;
  Object? _problemeCapture;
  bool _elimine = false;

  EtatDictee _etat = EtatDictee.inactif;
  Duration _duree = Duration.zero;
  double _niveau = 0;
  String? _message;
  ClipDictee? _dernierClip;

  EtatDictee get etat => _etat;
  ModeDictee get mode => _machine.mode;

  /// Durée audio déjà écrite sur le disque.
  Duration get duree => _duree;

  /// Niveau sonore lissé entre 0 et 1, pour l'affichage.
  double get niveau => _niveau;

  /// Message à afficher (erreur ou information), en français.
  String? get message => _message;

  ClipDictee? get dernierClip => _dernierClip;

  /// Termine toutes les actions en cours (utile aux tests et à la fermeture).
  Future<void> attendreFin() => _file;

  bool changerMode(ModeDictee mode) {
    final ok = _machine.changerMode(mode);
    if (ok) notifyListeners();
    return ok;
  }

  // --- Événements du bouton -------------------------------------------------

  void appuiDebut() => _appliquer(_machine.appuiDebut());
  void appuiFin() => _appliquer(_machine.appuiFin());
  void appuiAnnule() => _appliquer(_machine.appuiAnnule());
  void activationAccessible() => _appliquer(_machine.activationAccessible());
  void perteFocus() => _appliquer(_machine.perteFocus());

  void effacerMessage() {
    if (_etat == EtatDictee.erreur) _etat = EtatDictee.inactif;
    _message = null;
    notifyListeners();
  }

  /// À appeler au lancement : retrouve les clips d'une fermeture forcée.
  Future<List<ClipDictee>> recupererClips() => _dossier.recuperer();

  // --- Interne --------------------------------------------------------------

  void _interrompre(InterruptionEnregistreur interruption) {
    final action = _machine.interruption(interruption.raison);
    if (action == ActionBouton.arreter) {
      _message = switch (interruption.raison) {
        RaisonArret.appelEntrant =>
          'Enregistrement interrompu (appel ou autre application). '
              "L'audio déjà capté est conservé.",
        RaisonArret.permissionRetiree =>
          "Autorisation du micro retirée. L'audio déjà capté est conservé.",
        RaisonArret.peripheriqueRetire =>
          "Micro débranché. L'audio déjà capté est conservé.",
        _ => "L'enregistrement s'est arrêté. L'audio déjà capté est conservé.",
      };
      _appliquer(action);
    }
  }

  void _appliquer(ActionBouton action) {
    switch (action) {
      case ActionBouton.aucune:
        return;
      case ActionBouton.demarrer:
        _etat = EtatDictee.enregistrement;
        _duree = Duration.zero;
        _niveau = 0;
        _message = null;
        _problemeCapture = null;
        notifyListeners();
        _file = _file.then((_) => _executerDemarrage());
      case ActionBouton.arreter:
        final raison = _machine.derniereRaison ?? RaisonArret.erreur;
        _file = _file.then((_) => _executerArret(raison));
    }
  }

  Future<void> _executerDemarrage() async {
    try {
      if (!await _enregistreur.permissionAccordee()) {
        throw const _EchecDemarrage(
          "Autorisation du micro refusée. Activez-la dans les réglages de l'appareil.",
        );
      }
      final clip = await _dossier.ouvrir();
      _clip = clip;
      final Stream<Uint8List> flux;
      try {
        flux = await _enregistreur.demarrer();
      } catch (e) {
        _clip = null;
        await clip.ecarter();
        rethrow;
      }
      _ecoute = _consommer(clip, flux);
    } on _EchecDemarrage catch (e) {
      _echecDemarrage(e.message);
    } catch (e) {
      _echecDemarrage("Impossible de démarrer l'enregistrement : $e");
    }
  }

  void _echecDemarrage(String message) {
    _machine.arretTermine();
    _etat = EtatDictee.erreur;
    _message = message;
    notifyListeners();
  }

  Future<void> _consommer(ClipEnCours clip, Stream<Uint8List> flux) async {
    try {
      await for (final bloc in flux) {
        if (_problemeCapture == null) {
          try {
            await clip.ecrire(bloc);
          } catch (e) {
            _problemeCapture = e;
            unawaited(_enregistreur.arreter());
            continue;
          }
        }
        _duree = clip.duree;
        _niveau = _lisser(_niveau, _niveauBloc(bloc));
        notifyListeners();
      }
    } catch (e) {
      // Erreur du flux : ce qui est déjà sur le disque est conservé.
      _problemeCapture ??= e;
    }
  }

  Future<void> _executerArret(RaisonArret raison) async {
    final clip = _clip;
    if (clip == null) {
      // Le démarrage a échoué : l'état d'erreur est déjà affiché.
      _machine.arretTermine();
      return;
    }
    _etat = EtatDictee.sauvegarde;
    notifyListeners();
    try {
      await _enregistreur.arreter();
      await _ecoute?.timeout(delaiFinFlux, onTimeout: () {});
      _clip = null;
      _ecoute = null;
      _niveau = 0;

      final volontaire =
          raison == RaisonArret.relachement ||
          raison == RaisonArret.appuiAnnule ||
          raison == RaisonArret.secondAppui;
      if (clip.duree == Duration.zero ||
          (volontaire && clip.duree < dureeMinimale)) {
        await clip.ecarter();
        _message = modeEstMaintien
            ? 'Appui trop court : maintenez le bouton pour dicter.'
            : 'Dictée trop courte, rien enregistré.';
        _etat = EtatDictee.inactif;
      } else {
        final pret = await clip.terminer();
        _dernierClip = pret;
        _duree = pret.dureeOriginale;
        if (_problemeCapture != null) {
          _etat = EtatDictee.erreur;
          _message =
              "L'enregistrement a rencontré un problème ; "
              "l'audio capté jusque-là est conservé.";
        } else {
          _etat = EtatDictee.inactif;
        }
        surClipPret?.call(pret);
      }
    } catch (e) {
      // Le fichier .partiel reste sur le disque : il sera récupéré au
      // prochain lancement.
      _clip = null;
      _ecoute = null;
      _etat = EtatDictee.erreur;
      _message =
          "La sauvegarde du clip a échoué : $e. "
          "L'audio reste récupérable au prochain lancement.";
    } finally {
      _machine.arretTermine();
      notifyListeners();
    }
  }

  bool get modeEstMaintien => _machine.mode == ModeDictee.maintenir;

  static double _niveauBloc(Uint8List bloc) {
    final n = bloc.length ~/ octetsParEchantillon;
    if (n == 0) return 0;
    final vue = ByteData.sublistView(bloc);
    var somme = 0.0;
    for (var i = 0; i < n; i++) {
      final v = vue.getInt16(i * 2, Endian.little) / 32768.0;
      somme += v * v;
    }
    final rms = math.sqrt(somme / n);
    if (rms <= 1e-6) return 0;
    final db = 20 * math.log(rms) / math.ln10;
    return ((db + 60) / 60).clamp(0.0, 1.0);
  }

  /// Montée rapide, descente lente : lecture agréable du niveau.
  static double _lisser(double ancien, double nouveau) =>
      nouveau > ancien ? nouveau : ancien * 0.8 + nouveau * 0.2;

  @override
  void notifyListeners() {
    if (!_elimine) super.notifyListeners();
  }

  @override
  void dispose() {
    // Fermer pendant une dictée ne doit rien perdre : arrêt propre d'abord.
    if (_machine.enregistre) {
      _appliquer(_machine.perteFocus());
    }
    _elimine = true;
    unawaited(_abonnementInterruptions?.cancel());
    super.dispose();
  }
}

class _EchecDemarrage implements Exception {
  const _EchecDemarrage(this.message);
  final String message;
}
