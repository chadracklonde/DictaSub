// Processus enfant du test de fermeture forcée : écrit des sous-titres en
// boucle jusqu'à être tué (SIGKILL). Il affiche sur la sortie standard :
//   PRET                          base ouverte
//   I <op> <args...>              intention, AVANT l'opération
//   C <op> <args...>              confirmation, APRÈS la fin de l'opération
// Le test parent ne compte comme « confirmé » que ce qui a une ligne C.
//
// Usage : dart ecrivain.dart <racine> <préfixe>
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:stockage/stockage.dart';

/// Contenu du clip, déterministe pour pouvoir être revérifié par le parent.
Uint8List contenuClip(int graine, int longueur) => Uint8List.fromList(
    List.generate(longueur, (i) => (graine + i * 31) & 0xff));

int longueurClip(int graine) => 500 + (graine * 37) % 20000;

Future<void> main(List<String> args) async {
  final racine = Directory(args[0]);
  final prefixe = args[1];
  final s = await Stockage.ouvrir(racine);
  const projetId = 'projet-crash';
  if (await s.projet(projetId) == null) {
    await s.creerProjet(id: projetId, nom: 'Crash', langueSource: 'fr');
  }
  stdout.writeln('PRET');

  final alea = Random(prefixe.hashCode);
  final limite = DateTime.now().add(const Duration(seconds: 90));
  var seq = 0;
  while (DateTime.now().isBefore(limite)) {
    seq++;
    final id = '$prefixe-s$seq';
    final graine = seq % 251;
    final long = longueurClip(graine);
    final choix = alea.nextInt(10);

    if (choix < 6) {
      // Sous-titre avec clip, puis correction du texte, parfois redictée.
      stdout.writeln('I A $id $graine $long');
      await s.ajouterSousTitre(
        projetId,
        SousTitre(
            id: id, debutMs: seq * 1000, finMs: seq * 1000 + 900, texte: 'v0'),
        clip: contenuClip(graine, long),
      );
      stdout.writeln('C A $id $graine $long');

      if (alea.nextBool()) {
        stdout.writeln('I T $id v1');
        await s.modifierTexte(id, 'v1');
        stdout.writeln('C T $id v1');
      }
      if (alea.nextInt(3) == 0) {
        final g2 = (graine + 100) % 251;
        final l2 = longueurClip(g2);
        stdout.writeln('I R $id $g2 $l2');
        await s.redicter(id, clip: contenuClip(g2, l2));
        stdout.writeln('C R $id $g2 $l2');
      }
    } else if (choix < 9) {
      // Brouillon puis validation.
      stdout.writeln('I B $id $graine $long');
      await s.creerBrouillon(projetId,
          id: id,
          clip: contenuClip(graine, long),
          debutMs: seq * 1000,
          finMs: seq * 1000 + 500);
      stdout.writeln('C B $id $graine $long');
      stdout.writeln('I V $id');
      await s.validerBrouillon(id, texte: 'valide-$id');
      stdout.writeln('C V $id');
    } else {
      // Suppression d'un sous-titre fraîchement ajouté.
      stdout.writeln('I A $id $graine $long');
      await s.ajouterSousTitre(
        projetId,
        SousTitre(
            id: id, debutMs: seq * 1000, finMs: seq * 1000 + 100, texte: 'v0'),
        clip: contenuClip(graine, long),
      );
      stdout.writeln('C A $id $graine $long');
      stdout.writeln('I D $id');
      await s.supprimerSousTitre(id);
      stdout.writeln('C D $id');
    }
  }
  await s.fermer();
}
