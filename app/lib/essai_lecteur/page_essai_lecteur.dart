import 'dart:io';

import 'package:android_file_picker/android_file_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'banc_essai.dart';

/// Chemin d'une vidéo à ouvrir et à tester automatiquement au démarrage,
/// donné par la variable d'environnement `ESSAI_CHEMIN` (bureau) ou par
/// `--dart-define=ESSAI_CHEMIN=...`. Vide par défaut : mode manuel.
final String _cheminAuto = const String.fromEnvironment('ESSAI_CHEMIN').isNotEmpty
    ? const String.fromEnvironment('ESSAI_CHEMIN')
    : (Platform.environment['ESSAI_CHEMIN'] ?? '');

/// Si `ESSAI_QUITTER=1`, l'application se ferme à la fin du banc d'essai.
final bool _quitterApresEssai = Platform.environment['ESSAI_QUITTER'] == '1';

/// Formate une durée en hh:mm:ss.
String formaterDuree(Duration d) {
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${deux(d.inHours)}:${deux(d.inMinutes % 60)}:${deux(d.inSeconds % 60)}';
}

/// Page d'essai du lecteur (LOT 2) : choisir une vidéo locale, lire, pause,
/// avancer, reculer, afficher position et durée. La vidéo est lue par chemin :
/// elle n'est jamais chargée en mémoire.
class PageEssaiLecteur extends StatefulWidget {
  const PageEssaiLecteur({super.key});

  @override
  State<PageEssaiLecteur> createState() => _EtatPageEssaiLecteur();
}

class _EtatPageEssaiLecteur extends State<PageEssaiLecteur> {
  late final Player _lecteur = Player();
  late final VideoController _video = VideoController(_lecteur);

  String? _fichier;
  Duration _position = Duration.zero;
  Duration _duree = Duration.zero;
  bool _enLecture = false;
  double? _rss;
  bool _copierDansCache = false;
  final List<String> _journal = [];

  @override
  void initState() {
    super.initState();
    _lecteur.stream.position.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _lecteur.stream.duration.listen((d) {
      if (mounted) setState(() => _duree = d);
    });
    _lecteur.stream.playing.listen((v) {
      if (mounted) setState(() => _enLecture = v);
    });
    _lecteur.stream.error.listen((e) => _noter('Erreur : $e'));
    if (_cheminAuto.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _lancerBanc(_cheminAuto));
    }
  }

  @override
  void dispose() {
    _lecteur.dispose();
    super.dispose();
  }

  void _noter(String m) {
    if (!mounted) return;
    setState(() => _journal.insert(0, m));
  }

  Future<void> _choisir() async {
    // On ne lit jamais le contenu : seulement le chemin (ou l'URI content://
    // sur Android). Par défaut, le sélecteur Android copie le fichier dans le
    // cache de l'appli : pour une vidéo de plus d'une heure, c'est des Go
    // dupliqués. Avec copyToCache: false, on reçoit l'URI d'origine.
    final res = await FilePicker.pickFiles(
      type: FileType.video,
      androidOptions: FilePickerAndroidOptions(
        safOptions: AndroidSAFOptions(
          copyToCache: _copierDansCache,
          grant: AndroidSAFGrant.lifetime,
        ),
      ),
    );
    if (res.isEmpty) return;
    final source = res.first.path ?? res.first.uri.toString();
    setState(() => _fichier = source);
    _noter('Ouverture : $source');
    await _lecteur.open(Media(source), play: false);
  }

  Future<void> _lancerBanc(String chemin) async {
    setState(() => _fichier = chemin);
    _noter("Banc d'essai lancé sur $chemin");
    try {
      await BancEssai(_lecteur).executer(chemin);
      _noter("Banc d'essai terminé");
    } catch (e) {
      // ignore: avoid_print
      print('ESSAI {"etape":"erreur","message":"$e"}');
      _noter("Banc d'essai en échec : $e");
    }
    if (_quitterApresEssai) exit(0);
  }

  Future<void> _saut(Duration delta) async {
    var cible = _position + delta;
    if (cible < Duration.zero) cible = Duration.zero;
    if (_duree > Duration.zero && cible > _duree) cible = _duree;
    await _lecteur.seek(cible);
  }

  @override
  Widget build(BuildContext context) {
    final max = _duree.inMilliseconds.toDouble();
    final valeur = _position.inMilliseconds.toDouble().clamp(0.0, max > 0 ? max : 1.0);
    return Scaffold(
      appBar: AppBar(title: const Text('DictaSub – essai du lecteur')),
      body: SafeArea(
        child: Column(
          children: [
            AspectRatio(aspectRatio: 16 / 9, child: Video(controller: _video)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                Text(formaterDuree(_position)),
                Expanded(
                  child: Slider(
                    value: valeur,
                    max: max > 0 ? max : 1,
                    onChanged: max > 0
                        ? (v) => _lecteur.seek(Duration(milliseconds: v.round()))
                        : null,
                  ),
                ),
                Text(formaterDuree(_duree)),
              ]),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _choisir,
                  icon: const Icon(Icons.video_file),
                  label: const Text('Choisir une vidéo'),
                ),
                IconButton.filledTonal(
                  tooltip: 'Reculer de 10 s',
                  onPressed: _fichier == null ? null : () => _saut(const Duration(seconds: -10)),
                  icon: const Icon(Icons.replay_10),
                ),
                IconButton.filled(
                  tooltip: _enLecture ? 'Pause' : 'Lecture',
                  onPressed: _fichier == null ? null : _lecteur.playOrPause,
                  icon: Icon(_enLecture ? Icons.pause : Icons.play_arrow),
                ),
                IconButton.filledTonal(
                  tooltip: 'Avancer de 10 s',
                  onPressed: _fichier == null ? null : () => _saut(const Duration(seconds: 10)),
                  icon: const Icon(Icons.forward_10),
                ),
                OutlinedButton(
                  onPressed: () => setState(() => _rss = memoireResidenteMo()),
                  child: Text(_rss == null
                      ? 'Mesurer la mémoire'
                      : 'Mémoire : ${_rss!.toStringAsFixed(0)} Mo'),
                ),
              ],
            ),
            SwitchListTile(
              dense: true,
              title: const Text('Android : copier la vidéo dans le cache'),
              subtitle: const Text('Désactivé : lecture directe (URI content://)'),
              value: _copierDansCache,
              onChanged: (v) => setState(() => _copierDansCache = v),
            ),
            if (_fichier != null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(_fichier!, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            const Divider(),
            Expanded(
              child: ListView(
                children: [for (final l in _journal) ListTile(dense: true, title: Text(l))],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
