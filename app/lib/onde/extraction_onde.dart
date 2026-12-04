import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'ecrivain_pics.dart';
import 'extracteur_pics.dart';
import 'format_pics.dart';

/// Issue d'une extraction.
enum ResultatExtraction { termine, annule }

/// Extraction (reprise comprise) des pics d'une vidéo vers [cheminPics].
/// Fonction du travail lui-même, sans isolate : voir [ExtractionOnde.lancer]
/// pour l'exécution hors du fil principal.
Future<ResultatExtraction> extraireVersFichier({
  required String source,
  required String cheminPics,
  required int tailleOctets,
  required int dureeMs,
  required ExtracteurPics extracteur,
  int fenetreMs = fenetrePicsMsDefaut,
  void Function(int pretJusqueMs)? progression,
  Future<void>? annulation,
}) async {
  final ecrivain = EcrivainPics.ouvrir(
    cheminFinal: cheminPics,
    attendu: EntetePics.neuf(
      dureeMs: dureeMs,
      tailleOctets: tailleOctets,
      fenetreMs: fenetreMs,
    ),
  );
  if (ecrivain.dejaComplet) {
    progression?.call(dureeMs);
    return ResultatExtraction.termine;
  }
  final fini = Completer<ResultatExtraction>();
  progression?.call(ecrivain.entete.pretJusqueMs);
  late StreamSubscription<Uint16List> abo;
  abo = extracteur
      .extraire(
        source: source,
        fenetreMs: fenetreMs,
        depuisFenetre: ecrivain.nombrePrets,
        dureeMs: dureeMs,
      )
      .listen(
    (cretes) {
      final octets = Uint8List(cretes.length);
      for (var i = 0; i < cretes.length; i++) {
        octets[i] = quantifierCrete(cretes[i]);
      }
      ecrivain.ajouter(octets);
      progression?.call(ecrivain.entete.pretJusqueMs);
    },
    onError: (Object e, StackTrace s) {
      ecrivain.fermer(); // le partiel reste pour une reprise
      if (!fini.isCompleted) fini.completeError(e, s);
    },
    onDone: () {
      if (fini.isCompleted) return;
      try {
        ecrivain.terminer();
        progression?.call(dureeMs);
        fini.complete(ResultatExtraction.termine);
      } catch (e, s) {
        fini.completeError(e, s);
      }
    },
    cancelOnError: true,
  );
  annulation?.then((_) async {
    if (fini.isCompleted) return;
    await abo.cancel();
    ecrivain.fermer();
    if (!fini.isCompleted) fini.complete(ResultatExtraction.annule);
  });
  return fini.future;
}

/// Extraction lancée en tâche de fond, avec progression et annulation.
class ExtractionOnde {
  ExtractionOnde._(this._progression, this._terminee, this._annuler);

  final Stream<int> _progression;
  final Future<ResultatExtraction> _terminee;
  final void Function() _annuler;

  /// Instants (ms) jusqu'où les pics sont prêts, à mesure que l'extraction
  /// avance. Se ferme à la fin.
  Stream<int> get progression => _progression;

  /// Se termine à la fin (ou à l'annulation) ; échoue si l'extraction échoue
  /// (le fichier partiel est gardé pour une reprise).
  Future<ResultatExtraction> get terminee => _terminee;

  /// Demande l'arrêt : le fichier partiel est gardé, relancer reprend.
  void annuler() => _annuler();

  /// Lance l'extraction. Si [extracteur] le permet, tout le travail (lecture
  /// du flux, calcul des pics, écriture) se fait dans un isolate : le fil de
  /// l'interface ne fait que recevoir des nombres de progression.
  static ExtractionOnde lancer({
    required String source,
    required String cheminPics,
    required int tailleOctets,
    required int dureeMs,
    required ExtracteurPics extracteur,
    int fenetreMs = fenetrePicsMsDefaut,
  }) {
    final progression = StreamController<int>.broadcast();
    final terminee = Completer<ResultatExtraction>();

    if (!extracteur.fonctionneDansIsolate) {
      final annulation = Completer<void>();
      extraireVersFichier(
        source: source,
        cheminPics: cheminPics,
        tailleOctets: tailleOctets,
        dureeMs: dureeMs,
        extracteur: extracteur,
        fenetreMs: fenetreMs,
        progression: progression.add,
        annulation: annulation.future,
      ).then(terminee.complete, onError: terminee.completeError).whenComplete(
            progression.close,
          );
      return ExtractionOnde._(progression.stream, terminee.future, () {
        if (!annulation.isCompleted) annulation.complete();
      });
    }

    final recu = ReceivePort();
    SendPort? commande;
    var annuleAvantDepart = false;
    Isolate? isolat;
    recu.listen((m) {
      if (m is SendPort) {
        commande = m;
        if (annuleAvantDepart) m.send('annuler');
      } else if (m is int) {
        progression.add(m);
      } else if (m is String && m == 'termine') {
        terminee.complete(ResultatExtraction.termine);
      } else if (m is String && m == 'annule') {
        terminee.complete(ResultatExtraction.annule);
      } else if (m is List) {
        terminee.completeError(StateError('${m[0]}'), StackTrace.fromString('${m[1]}'));
      }
      if (terminee.isCompleted) {
        recu.close();
        progression.close();
        isolat?.kill();
      }
    });
    Isolate.spawn(_pointEntree, <Object?>[
      recu.sendPort,
      source,
      cheminPics,
      tailleOctets,
      dureeMs,
      extracteur,
      fenetreMs,
    ]).then((i) => isolat = i, onError: (Object e, StackTrace s) {
      if (!terminee.isCompleted) terminee.completeError(e, s);
      recu.close();
      progression.close();
    });
    return ExtractionOnde._(progression.stream, terminee.future, () {
      final c = commande;
      if (c != null) {
        c.send('annuler');
      } else {
        annuleAvantDepart = true;
      }
    });
  }

  static Future<void> _pointEntree(List<Object?> m) async {
    final sortie = m[0] as SendPort;
    final commandes = ReceivePort();
    final annulation = Completer<void>();
    commandes.listen((c) {
      if (c == 'annuler' && !annulation.isCompleted) annulation.complete();
    });
    sortie.send(commandes.sendPort);
    var dernier = -1;
    try {
      final r = await extraireVersFichier(
        source: m[1] as String,
        cheminPics: m[2] as String,
        tailleOctets: m[3] as int,
        dureeMs: m[4] as int,
        extracteur: m[5] as ExtracteurPics,
        fenetreMs: m[6] as int,
        progression: (ms) {
          // Au plus un message par seconde de média : pas d'inondation.
          if (ms - dernier >= 1000 || ms >= (m[4] as int)) {
            dernier = ms;
            sortie.send(ms);
          }
        },
        annulation: annulation.future,
      );
      sortie.send(r == ResultatExtraction.termine ? 'termine' : 'annule');
    } catch (e, s) {
      sortie.send(<String>['$e', '$s']);
    } finally {
      commandes.close();
    }
  }
}
