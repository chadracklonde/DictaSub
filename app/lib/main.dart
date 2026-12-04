import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'dictee/enregistreur.dart';
import 'donnees/depot_projets.dart';
import 'donnees/selecteurs_reels.dart';
import 'ecrans/exporter/ecriture_export.dart';
import 'lecture/lecteur_media_kit.dart';
import 'navigation/application.dart';
import 'navigation/composants_navigation.dart';
import 'navigation/dependances.dart';
import 'reglages/coffre_cle.dart';
import 'reglages/depot_preferences.dart';
import 'reglages/service_reglages.dart';
import 'onde/onde_du_projet.dart';
import 'theme/theme_dictasub.dart';
import 'transcription/fournisseur_moteur.dart';
import 'transcription/moteur_scribe.dart';

/// Assemble les vraies implémentations. La clé d'API n'est lue nulle part
/// ici : elle est saisie dans les Réglages (stockage sécurisé) et ne sera
/// demandée au service que par un futur moteur en ligne (LOT 6).
Future<DependancesApp> assembler() async {
  final DepotProjets depot = await ouvrirDepotParDefaut();
  final reglages = ServiceReglages(
    depot: DepotPreferencesLocal(),
    coffre: const CoffreCleSecurise(),
  );
  await reglages.charger();
  return DependancesApp(
    depot: depot,
    analyseur: const AnalyseurVideoReel(
      SelecteurVideoFilePicker(),
      SondeDureeMediaKit(),
    ),
    selecteurDocument: const SelecteurDocumentFilePicker(),
    reglages: reglages,
    ecriture: const EcritureExportAppareil(),
    // Moteur en ligne : Scribe (clé saisie dans les Réglages). Pas encore de
    // moteur local : sans clé ni réseau, le texte s'écrit au clavier.
    transcripteur: TranscripteurSelonReglages(
      reglages: reglages,
      enLigne: MoteurScribe(reglages: reglages),
    ),
    creerLecture: creerControleurMediaKit,
    creerEnregistreur: EnregistreurRecord.new,
    // Forme d'onde réelle : extraction en tâche de fond, cache dans le projet.
    creerOnde: (source) => OndeDuProjet(source: source),
    expliquerMicro: expliquerMicroParDefaut,
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Initialise les bibliothèques natives de media_kit (libmpv).
  MediaKit.ensureInitialized();
  try {
    runApp(DictaSubApp(deps: await assembler()));
  } catch (e) {
    runApp(const _ErreurDemarrage());
  }
}

class _ErreurDemarrage extends StatelessWidget {
  const _ErreurDemarrage();

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: themeDictaSub(),
    home: const Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'DictaSub n\'a pas pu ouvrir ses données sur cet appareil. '
              'Vos projets ne sont pas effacés. Fermez l\'application puis '
              'relancez-la ; si le problème persiste, libérez de l\'espace de '
              'stockage.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    ),
  );
}
