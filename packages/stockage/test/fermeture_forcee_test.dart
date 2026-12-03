// Test décisif (EF15) : un processus enfant écrit des sous-titres en boucle puis
// est tué brutalement (SIGKILL) à des instants variés. À chaque réouverture, tout
// ce dont l'écriture avait été confirmée est présent et la base est cohérente.
@TestOn('linux || mac-os')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:stockage/stockage.dart';
import 'package:test/test.dart';

import 'outils/ecrivain.dart' show contenuClip;

/// État possible d'un identifiant : sous-titre (texte, graine, longueur du
/// clip) et/ou brouillon (graine, longueur), `null` si absent.
typedef Etat = ({
  (String, int, int)? sous,
  (int, int)? brouillon,
});

Etat? appliquer(Etat e, List<String> op, String id) {
  switch (op[0]) {
    case 'A':
      if (e.sous != null || e.brouillon != null) return null;
      return (
        sous: ('v0', int.parse(op[1]), int.parse(op[2])),
        brouillon: null
      );
    case 'T':
      final s = e.sous;
      if (s == null) return null;
      return (sous: (op[1], s.$2, s.$3), brouillon: null);
    case 'R':
      final s = e.sous;
      if (s == null) return null;
      return (
        sous: (s.$1, int.parse(op[1]), int.parse(op[2])),
        brouillon: null
      );
    case 'B':
      return (sous: null, brouillon: (int.parse(op[1]), int.parse(op[2])));
    case 'V':
      final b = e.brouillon;
      if (b == null) return null;
      return (sous: ('valide-$id', b.$1, b.$2), brouillon: null);
    case 'D':
      if (e.sous == null) return null;
      return (sous: null, brouillon: null);
  }
  throw StateError('Opération inconnue : $op');
}

/// Modèle de ce que le disque peut contenir pour chaque identifiant.
class Modele {
  final Map<String, Set<Etat>> candidats = {};
  final Map<String, Set<Etat>> avant = {};
  final Set<String> confirmes = {}; // opérations C vues (« op id »)

  static const Etat vide = (sous: null, brouillon: null);

  void intention(String id, List<String> op) {
    final cur = candidats.putIfAbsent(id, () => {vide});
    final copie = {...cur};
    avant[id] = copie;
    for (final e in copie) {
      final n = appliquer(e, op, id);
      if (n != null) cur.add(n);
    }
  }

  void confirmation(String id, List<String> op) {
    final res = <Etat>{};
    for (final e in avant[id]!) {
      final n = appliquer(e, op, id);
      if (n != null) res.add(n);
    }
    candidats[id] = res;
    confirmes.add('${op[0]} $id');
  }
}

void main() {
  const repetitions = 25;

  test(
      '$repetitions fermetures forcées (SIGKILL) : aucun sous-titre confirmé '
      'perdu, base cohérente',
      timeout: const Timeout(Duration(minutes: 10)), () async {
    final racine = await Directory.systemTemp.createTemp('stockage_kill_');
    addTearDown(() => racine.delete(recursive: true));
    final modele = Modele();
    final alea = Random(42);
    var totalConfirmes = 0;
    var tuesEnPleineEcriture = 0;
    var tmpRestants = 0;
    var orphelins = 0;

    for (var rep = 1; rep <= repetitions; rep++) {
      final enfant = await Process.start(
        Platform.resolvedExecutable,
        ['test/outils/ecrivain.dart', racine.path, 'r$rep'],
      );
      final lignes = <String>[];
      final pret = Completer<void>();
      final fin = Completer<void>();
      enfant.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((l) {
        if (l == 'PRET') {
          if (!pret.isCompleted) pret.complete();
        } else {
          lignes.add(l);
        }
      }, onDone: fin.complete);
      final erreurs = StringBuffer();
      enfant.stderr.transform(utf8.decoder).listen(erreurs.write);

      await pret.future.timeout(const Duration(seconds: 60),
          onTimeout: () => fail('Enfant non démarré : $erreurs'));
      // Instant de la mort : de 5 ms à ~1,2 s après l'ouverture.
      await Future<void>.delayed(
          Duration(milliseconds: 5 + alea.nextInt(1200)));
      enfant.kill(ProcessSignal.sigkill);
      final code = await enfant.exitCode;
      await fin.future;
      expect(code, -9,
          reason: 'L\'enfant devait être tué par SIGKILL ($erreurs)');

      // Rejoue le journal de l'enfant dans le modèle.
      for (final l in lignes) {
        final m = l.split(' ');
        final type = m[0];
        final op = m.sublist(1);
        final id = op[1];
        if (type == 'I') {
          modele.intention(id, [op[0], ...op.sublist(2)]);
        } else {
          modele.confirmation(id, [op[0], ...op.sublist(2)]);
          totalConfirmes++;
        }
      }
      if (lignes.isNotEmpty && lignes.last.startsWith('I ')) {
        tuesEnPleineEcriture++;
      }

      // Réouverture après le crash (reprise automatique dans `ouvrir`).
      final s = await Stockage.ouvrir(racine);
      try {
        final r = s.rapportReprise;
        expect(r.integriteOk, isTrue, reason: 'rep $rep : integrity_check');
        expect(await s.verifierCoherence(), isTrue, reason: 'rep $rep');
        expect(r.clipsManquants, isEmpty,
            reason: 'rep $rep : sous-titre dont le clip manque');
        tmpRestants += r.temporairesSupprimes.length;
        orphelins = r.clipsOrphelins.length;

        final sousTitres = {
          for (final st in await s.sousTitres('projet-crash')) st.id: st
        };
        final brouillons = {
          for (final b in await s.brouillons(projetId: 'projet-crash')) b.id: b
        };
        for (final id in {...sousTitres.keys, ...brouillons.keys}) {
          expect(modele.candidats.containsKey(id), isTrue,
              reason: 'rep $rep : $id n\'a jamais été écrit par l\'enfant');
        }

        for (final entree in modele.candidats.entries) {
          final id = entree.key;
          final st = sousTitres[id];
          final br = brouillons[id];
          final ok = entree.value.any((c) {
            if ((c.sous != null) != (st != null)) return false;
            if ((c.brouillon != null) != (br != null)) return false;
            if (st != null) {
              final (texte, g, l) = c.sous!;
              if (st.texte != texte) return false;
              final f = s.fichierClip('projet-crash', st.clipAudio!);
              if (!f.existsSync()) return false;
              if (!_egal(f.readAsBytesSync(), contenuClip(g, l))) return false;
              // Les temps ne viennent que du passage écouté : jamais modifiés.
              if (st.debutMs % 1000 != 0) return false;
            }
            if (br != null) {
              final (g, l) = c.brouillon!;
              final f = s.fichierClip('projet-crash', br.clipAudio);
              if (!f.existsSync()) return false;
              if (!_egal(f.readAsBytesSync(), contenuClip(g, l))) return false;
            }
            return true;
          });
          expect(ok, isTrue,
              reason: 'rep $rep : état de $id incohérent. Réel : sous-titre '
                  '$st, brouillon ${br?.id}. Autorisés : ${entree.value}');
        }
      } finally {
        await s.fermer();
      }
    }

    // Sanité du test lui-même : il a bien écrit et tué en pleine activité.
    // ignore: avoid_print
    print('Fermetures forcées : $repetitions, opérations confirmées : '
        '$totalConfirmes, tués pendant une opération : $tuesEnPleineEcriture, '
        'fichiers .tmp nettoyés : $tmpRestants, clips orphelins (dernière '
        'reprise) : $orphelins');
    expect(totalConfirmes, greaterThan(repetitions * 5));
    expect(modele.confirmes.where((c) => c.startsWith('A ')), isNotEmpty);
  });
}

bool _egal(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
