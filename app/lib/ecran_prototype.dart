import 'dart:io';

import 'package:horodatage/horodatage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'dictee/bouton_dicter.dart';
import 'dictee/clips.dart';
import 'dictee/controleur_dictee.dart';
import 'dictee/enregistreur.dart';
import 'lecture/adaptateur_suivi.dart';
import 'lecture/controleur_lecture.dart';
import 'lecture/ecran_lecture.dart';
import 'lecture/lecteur_media_kit.dart';

/// Prototype Android (étape 2) : importer, écouter, pause, dicter.
///
/// La transcription (LOT 6) n'est pas encore branchée : une dictée produit
/// un clip audio sauvegardé sur l'appareil et le compteur ci-dessous.
class EcranPrototype extends StatefulWidget {
  const EcranPrototype({super.key});

  @override
  State<EcranPrototype> createState() => _EcranPrototypeState();
}

class _EcranPrototypeState extends State<EcranPrototype> {
  late final ControleurLecture _lecture = creerControleurMediaKit();
  late final SuiviSegment _suivi = SuiviSegment();
  AdaptateurSuivi? _adaptateur;
  ControleurDictee? _dictee;
  String _message = 'Préparation du dossier des dictées…';
  int _clips = 0;

  @override
  void initState() {
    super.initState();
    _adaptateur = AdaptateurSuivi(_lecture, _suivi);
    _initialiserDictee();
  }

  Future<void> _initialiserDictee() async {
    final base = await getApplicationDocumentsDirectory();
    final dossier = Directory('${base.path}/dictees');
    await dossier.create(recursive: true);
    final controleur = ControleurDictee(
      enregistreur: EnregistreurRecord(),
      dossier: DossierClips(dossier),
      surClipPret: (clip) {
        if (!mounted) return;
        setState(() {
          _clips++;
          _message = 'Dictée sauvegardée $_clips.';
        });
      },
    );
    // Reprise après fermeture forcée : répare les clips interrompus.
    final repris = await controleur.recupererClips();
    if (!mounted) {
      controleur.dispose();
      return;
    }
    setState(() {
      _dictee = controleur;
      _clips = repris.length;
      _message = 'Prêt. ${repris.length} dictée(s) déjà sauvegardée(s).';
    });
  }

  @override
  void dispose() {
    _adaptateur?.liberer();
    _dictee?.dispose();
    _lecture.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dictee = _dictee;
    return Scaffold(
      body: Column(
        children: [
          Expanded(child: EcranLecture(controleur: _lecture)),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dictee != null) BoutonDicter(controleur: dictee),
                  const SizedBox(height: 8),
                  Text(_message, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
