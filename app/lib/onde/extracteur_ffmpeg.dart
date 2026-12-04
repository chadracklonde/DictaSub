import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'accumulateur_cretes.dart';
import 'extracteur_pics.dart';

/// Extracteur de RÉFÉRENCE pour ordinateur et pour les essais : lance
/// `ffmpeg` (à installer à part, jamais embarqué dans l'app) qui décode en
/// PCM mono 8 kHz sur sa sortie, lu en flux. Mémoire constante.
class ExtracteurFfmpeg implements ExtracteurPics {
  const ExtracteurFfmpeg({this.executable = 'ffmpeg'});

  final String executable;

  static const int frequence = 8000;

  @override
  bool get fonctionneDansIsolate => true;

  @override
  Stream<Uint16List> extraire({
    required String source,
    required int fenetreMs,
    required int depuisFenetre,
    required int dureeMs,
  }) {
    Process? processus;
    StreamSubscription<List<int>>? abo;
    late final StreamController<Uint16List> controleur;
    controleur = StreamController<Uint16List>(
      onListen: () async {
        try {
          final acc = AccumulateurCretes(frequence: frequence, fenetreMs: fenetreMs);
          final depuisMs = depuisFenetre * fenetreMs;
          processus = await Process.start(executable, [
            '-v', 'error', '-nostdin',
            if (depuisMs > 0) ...['-ss', (depuisMs / 1000).toStringAsFixed(3)],
            '-i', source,
            '-vn', '-map', '0:a:0', '-ac', '1', '-ar', '$frequence',
            '-f', 's16le', '-',
          ]);
          final erreurs = StringBuffer();
          processus!.stderr
              .transform(const SystemEncoding().decoder)
              .listen((t) {
            if (erreurs.length < 2000) erreurs.write(t);
          });
          abo = processus!.stdout.listen(
            (bloc) {
              final c = acc.ajouter(bloc is Uint8List ? bloc : Uint8List.fromList(bloc));
              if (c.isNotEmpty) controleur.add(c);
            },
            onDone: () async {
              final code = await processus!.exitCode;
              if (code != 0) {
                controleur.addError(
                  ProcessException(executable, const [], erreurs.toString().trim(), code),
                );
              } else {
                final fin = acc.terminer();
                if (fin.isNotEmpty) controleur.add(fin);
              }
              await controleur.close();
            },
            onError: controleur.addError,
          );
        } catch (e, s) {
          controleur.addError(e, s);
          await controleur.close();
        }
      },
      onPause: () => abo?.pause(),
      onResume: () => abo?.resume(),
      onCancel: () async {
        processus?.kill();
        await abo?.cancel();
      },
    );
    return controleur.stream;
  }
}
