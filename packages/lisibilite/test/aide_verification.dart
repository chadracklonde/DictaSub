import 'package:characters/characters.dart';
import 'package:lisibilite/lisibilite.dart';
import 'package:test/test.dart';

final _blancs = RegExp(r'\s+');

String sansBlancs(String s) => s.replaceAll(_blancs, '');

/// Vérifie tout ce qu'une proposition doit garantir, quel que soit le texte.
void verifierProposition(
  PropositionDecoupage p,
  String texte,
  int debutMs,
  int finMs,
  ConfigurationLisibilite config,
) {
  final segs = p.segments;
  if (sansBlancs(texte).isEmpty) {
    expect(segs, isEmpty);
    return;
  }
  expect(segs, isNotEmpty);
  // Bornes et jointure : aucun trou, aucun chevauchement.
  expect(segs.first.debutMs, debutMs);
  expect(segs.last.finMs, finMs);
  for (var i = 0; i < segs.length; i++) {
    expect(segs[i].debutMs, greaterThanOrEqualTo(debutMs));
    expect(segs[i].finMs, lessThanOrEqualTo(finMs));
    expect(segs[i].dureeMs, greaterThanOrEqualTo(1 > finMs - debutMs ? 0 : 1),
        reason: 'segment $i vide');
    if (i > 0) expect(segs[i].debutMs, segs[i - 1].finMs);
  }
  // La somme des durées couvre le passage.
  expect(segs.fold<int>(0, (a, s) => a + s.dureeMs), finMs - debutMs);
  // Aucun texte perdu ni ajouté, ordre conservé.
  expect(sansBlancs(segs.map((s) => s.texte).join()), sansBlancs(texte));
  // Passage de moins de 1 ms par segment : repli documenté sur un seul
  // segment, dont les alertes disent alors ce qui ne va pas.
  final ideal = proposerDecoupage(
      texte: texte,
      debutMs: debutMs,
      finMs: debutMs + 1000000000,
      config: config)
      .segments
      .length;
  if (finMs - debutMs < ideal) {
    expect(segs, hasLength(1));
    expect(segs.single.alertes,
        analyserLisibilite(
            texte: segs.single.texte,
            dureeMs: segs.single.dureeMs,
            config: config));
    return;
  }
  // Limites de lignes respectées dans chaque segment.
  for (final s in segs) {
    final lignes = s.texte.split('\n');
    expect(lignes.length, lessThanOrEqualTo(config.maxLignes));
    for (final l in lignes) {
      expect(l.characters.length, lessThanOrEqualTo(config.maxCaracteresParLigne));
      expect(l.trim(), isNotEmpty);
    }
    // Les alertes déclarées sont celles de l'analyseur.
    expect(
        s.alertes,
        analyserLisibilite(
            texte: s.texte, dureeMs: s.dureeMs, config: config));
    // Aucune alerte de forme (lignes) : seule la vitesse peut rester.
    expect(
        s.alertes.where((a) => a.type != TypeAlerte.vitesseDeLecture), isEmpty);
  }
}

