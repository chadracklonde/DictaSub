import 'dart:io';

import 'package:dictasub/dictee/clips.dart';
import 'package:dictasub/dictee/controleur_dictee.dart';
import 'package:dictasub/dictee/machine_bouton.dart';
import 'package:dictasub/ecrans/principal/controleur_principal.dart';
import 'package:dictasub/ecrans/principal/transcripteur.dart';
import 'package:dictasub/lecture/controleur_lecture.dart';
import 'package:dictasub/lecture/lecteur_simule.dart';
import 'package:dictasub/onde/source_onde_simulee.dart';
import 'package:edition/edition.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horodatage/horodatage.dart';
import 'package:lisibilite/lisibilite.dart';
import 'package:modele/modele.dart';

import '../../dictee/aides.dart' as aides;

/// Les deux sous-titres de la maquette (temps en ms).
const sousTitresMaquette = [
  SousTitre(id: 'a', debutMs: 2000, finMs: 5500, texte: 'Bonjour et bienvenue dans cet exemple.'),
  SousTitre(
    id: 'b',
    debutMs: 6100,
    finMs: 9000,
    texte: 'Voici une phrase fictive volontairement beaucoup trop longue pour être lue sans peine.',
  ),
];

/// Tout l'écran principal, avec des composants simulés : lecteur, micro,
/// transcription, connexion et onde.
class Banc {
  Banc._();

  late final Directory tmp;
  late final LecteurSimule lecteur;
  late final ControleurLecture lecture;
  late final SuiviSegment suivi;
  late final aides.EnregistreurSimule micro;
  late final TranscripteurFactice transcripteur;
  late final ConnexionSimulee connexion;
  late final ControleurPrincipal c;
  final List<Document> sauvegardes = [];
  var _n = 0;

  static Future<Banc> creer({
    List<SousTitre> sousTitres = const [],
    List<String> textes = const ['Ceci est la traduction dictée du passage.'],
    Duration delaiTranscription = Duration.zero,
    int dureeMs = 90000,
    ConfigurationLisibilite config = const ConfigurationLisibilite(),
  }) async {
    final b = Banc._();
    b.tmp = Directory.systemTemp.createTempSync('dictasub_principal');
    b.lecteur = LecteurSimule(dureeInitialeMs: dureeMs);
    b.lecture = ControleurLecture(b.lecteur);
    b.suivi = SuiviSegment();
    b.micro = aides.EnregistreurSimule();
    b.transcripteur = TranscripteurFactice(textes: textes, delai: delaiTranscription);
    b.connexion = ConnexionSimulee();
    var compteurClip = 0;
    b.c = ControleurPrincipal(
      titre: 'Vidéo exemple',
      lecture: b.lecture,
      suivi: b.suivi,
      creerDictee: (surClip) => ControleurDictee(
        enregistreur: b.micro,
        dossier: DossierClips(
          Directory('${b.tmp.path}/clips'),
          genererId: () => 'clip${++compteurClip}',
        ),
        machine: MachineBoutonDicter(antiRebond: Duration.zero),
        surClipPret: surClip,
      ),
      transcripteur: b.transcripteur,
      onde: const SourceOndeSimulee(),
      configLisibilite: config,
      connexion: b.connexion,
      edition: Edition(Document.depuis(sousTitres)),
      genererId: () => 'n${++b._n}',
      surDocument: b.sauvegardes.add,
      delaiSauvegardeTexte: const Duration(milliseconds: 50),
    );
    await b.lecture.ouvrir('/video/exemple.mp4');
    return b;
  }

  void liberer() {
    c.dispose();
    lecture.dispose();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  }

  /// Écoute le passage `[debutMs, finMs]` comme un utilisateur : saut au
  /// début, lecture, positions successives, pause.
  Future<void> ecouter(int debutMs, int finMs, {int pasMs = 200}) async {
    await lecture.allerA(debutMs);
    await lecture.lire();
    for (var t = debutMs + pasMs; t < finMs; t += pasMs) {
      lecteur.emettrePosition(t);
    }
    lecteur.emettrePosition(finMs);
    await lecture.pause();
  }

  /// Dictée d'une seconde en mode « maintenir » : appui, voix, relâchement,
  /// puis attente de la sauvegarde du clip (entrées-sorties réelles).
  /// [attente] laisse tourner les vraies entrées-sorties (voir `runAsync`
  /// dans les tests de widgets).
  Future<void> dicter({Future<void> Function(Duration)? attente}) async {
    final voix = aides.genererSignal([const aides.Passage.voix(1)]);
    c.dictee.appuiDebut();
    await _attendre(() => micro.demarrages > 0 && c.enRegistrement, attente);
    micro.emettre(aides.enOctets(voix));
    await _attendre(() => c.dictee.duree >= const Duration(seconds: 1), attente);
    c.dictee.appuiFin();
    await _attendre(() => !c.enRegistrement && !c.enSauvegarde, attente);
  }

  /// Attend que la condition soit vraie (5 s au plus).
  Future<void> attendre(
    bool Function() condition, {
    Future<void> Function(Duration)? attente,
  }) => _attendre(condition, attente);

  Future<void> _attendre(
    bool Function() condition,
    Future<void> Function(Duration)? attente,
  ) async {
    const delai = Duration(milliseconds: 20);
    for (var i = 0; i < 250 && !condition(); i++) {
      await (attente ?? Future<void>.delayed)(delai);
    }
    expect(condition(), isTrue, reason: 'condition non atteinte à temps');
  }
}
