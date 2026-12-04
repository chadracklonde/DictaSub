import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

import 'machine_bouton.dart';
import 'wav.dart';

/// Interruption subie pendant l'enregistrement (non demandée par l'utilisateur).
class InterruptionEnregistreur {
  const InterruptionEnregistreur(this.raison, [this.detail]);

  final RaisonArret raison;
  final String? detail;
}

/// Enregistreur audio abstrait, pour pouvoir le simuler dans les tests.
///
/// Il fournit de l'audio PCM 16 bits, mono, 16 kHz, par blocs, sans écrire
/// lui-même de fichier : c'est l'application qui écrit sur le disque au fil
/// de l'eau.
abstract class Enregistreur {
  /// Vrai si le micro est autorisé ; [demander] permet d'ouvrir la fenêtre
  /// d'autorisation du système.
  Future<bool> permissionAccordee({bool demander = true});

  /// Démarre la capture. Le flux se termine quand [arreter] est appelé ou
  /// quand la capture s'arrête d'elle-même.
  Future<Stream<Uint8List>> demarrer();

  /// Arrête la capture (idempotent).
  Future<void> arreter();

  /// Interruptions externes : appel entrant, permission retirée, micro
  /// débranché, erreur.
  Stream<InterruptionEnregistreur> get interruptions;

  Future<void> liberer();
}

/// Implémentation réelle avec le paquet `record` : flux PCM 16 bits mono
/// 16 kHz.
///
/// Non vérifiée sur appareil dans ce dépôt (aucun micro en environnement de
/// développement) : les correspondances d'interruption ci-dessous suivent la
/// documentation du paquet et restent à essayer sur Android.
class EnregistreurRecord implements Enregistreur {
  EnregistreurRecord({AudioRecorder? recorder})
    : _recorder = recorder ?? AudioRecorder();

  final AudioRecorder _recorder;
  final _interruptions = StreamController<InterruptionEnregistreur>.broadcast();
  StreamSubscription<RecordState>? _abonnementEtat;
  StreamSubscription<RecordStop>? _abonnementArret;
  bool _arretDemande = false;

  static const configuration = RecordConfig(
    encoder: AudioEncoder.pcm16bits,
    sampleRate: frequenceClip,
    numChannels: canauxClip,
    // Mise en pause automatique lors d'un appel : on la détecte et on
    // arrête proprement en gardant l'audio déjà capté.
    audioInterruption: AudioInterruptionMode.pause,
  );

  @override
  Stream<InterruptionEnregistreur> get interruptions => _interruptions.stream;

  @override
  Future<bool> permissionAccordee({bool demander = true}) =>
      _recorder.hasPermission(request: demander);

  @override
  Future<Stream<Uint8List>> demarrer() async {
    _arretDemande = false;
    await _abonnementEtat?.cancel();
    await _abonnementArret?.cancel();
    // L'abonnement à l'état se fait avant le démarrage pour ne rien rater.
    _abonnementEtat = _recorder.onStateChanged().listen((etat) {
      // Nous ne mettons jamais en pause nous-mêmes : une pause est donc
      // une interruption (appel entrant, perte du focus audio).
      if (etat == RecordState.pause && !_arretDemande) {
        _interruptions.add(
          const InterruptionEnregistreur(RaisonArret.appelEntrant),
        );
      }
    });
    _abonnementArret = _recorder.onStopped().listen((arret) {
      if (_arretDemande) return;
      switch (arret.reason) {
        case RecordStopReason.stop:
          break;
        case RecordStopReason.interruption:
          _interruptions.add(
            const InterruptionEnregistreur(RaisonArret.appelEntrant),
          );
        case RecordStopReason.routeChange:
          _interruptions.add(
            const InterruptionEnregistreur(RaisonArret.peripheriqueRetire),
          );
        case RecordStopReason.error:
          _interruptions.add(
            InterruptionEnregistreur(RaisonArret.erreur, arret.error),
          );
      }
    });
    return _recorder.startStream(configuration);
  }

  @override
  Future<void> arreter() async {
    _arretDemande = true;
    // Selon l'état de l'enregistreur, stop() peut lever : on veut un arrêt
    // idempotent, l'audio déjà reçu étant déjà sur disque.
    try {
      await _recorder.stop();
    } catch (_) {}
  }

  @override
  Future<void> liberer() async {
    await _abonnementEtat?.cancel();
    await _abonnementArret?.cancel();
    await _interruptions.close();
    await _recorder.dispose();
  }
}
