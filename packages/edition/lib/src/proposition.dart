import 'package:modele/modele.dart';

import 'document.dart';
import 'entree_historique.dart';
import 'resultat.dart';

/// Changement demandé, pas encore appliqué : pour chaque identifiant touché,
/// la nouvelle valeur (`null` = supprimé). Interne au paquet.
class Proposition {
  Proposition(this.base, this.type, this.description, this.apres);

  final Document base;
  final TypeOperation type;
  final String description;
  final Map<String, SousTitre?> apres;

  /// Les sous-titres présents après changement parmi les touchés, triés.
  List<SousTitre> get modifies =>
      (apres.values.whereType<SousTitre>().toList()..sort(comparerSousTitres));

  Proposition avec(Map<String, SousTitre?> plus, [String? suffixe]) => Proposition(
        base,
        type,
        suffixe == null ? description : '$description $suffixe',
        {...apres, ...plus},
      );

  EntreeHistorique entree() => EntreeHistorique(
        type: type,
        description: description,
        avant: {for (final id in apres.keys) id: base.parId(id)},
        apres: apres,
      );
}

/// Évalue une proposition : succès, ou conflit avec les sous-titres chevauchés.
Resultat evaluer(Proposition p) {
  final modifies = p.modifies;
  SousTitre? plusLoin; // celui qui finit le plus tard parmi les précédents
  for (final m in modifies) {
    if (plusLoin != null && seChevauchent(plusLoin, m)) {
      return const Invalide(MotifInvalide.chevauchementInterne,
          'Les sous-titres modifiés se chevaucheraient entre eux.');
    }
    if (plusLoin == null || m.finMs >= plusLoin.finMs) plusLoin = m;
  }
  final restants = [
    for (final s in p.base.sousTitres)
      if (!p.apres.containsKey(s.id)) s
  ];
  final concernes = <SousTitre>{};
  for (final m in modifies) {
    // `restants` est trié et sans chevauchement : les fins croissent aussi.
    var bas = 0, haut = restants.length;
    while (bas < haut) {
      final milieu = (bas + haut) >> 1;
      if (restants[milieu].finMs < m.debutMs) {
        bas = milieu + 1;
      } else {
        haut = milieu;
      }
    }
    for (var i = bas; i < restants.length && restants[i].debutMs <= m.finMs; i++) {
      if (seChevauchent(restants[i], m)) concernes.add(restants[i]);
    }
  }
  if (concernes.isEmpty) {
    final entree = p.entree();
    return Succes(p.base.appliquerEntree(entree), entree);
  }
  return Conflit(p.base, (concernes.toList()..sort(comparerSousTitres)), p.description, p);
}

/// Applique une résolution à un conflit.
Resultat resoudreConflit(Conflit conflit, Proposition p, Resolution resolution) {
  switch (resolution) {
    case Resolution.remplacer:
      return evaluer(p.avec(
        {for (final n in conflit.concernes) n.id: null},
        '(en remplaçant ${conflit.concernes.length} sous-titre(s))',
      ));

    case Resolution.ajusterVoisins:
      final changes = <String, SousTitre?>{};
      final irreductibles = <SousTitre>[];
      final modifies = p.modifies;
      for (final voisin in conflit.concernes) {
        var courant = voisin;
        var ok = true;
        for (final m in modifies) {
          if (!seChevauchent(courant, m)) continue;
          if (courant.debutMs < m.debutMs && courant.finMs <= m.finMs) {
            courant = courant.avecTemps(finMs: m.debutMs);
          } else if (courant.debutMs >= m.debutMs && courant.finMs > m.finMs) {
            courant = courant.avecTemps(debutMs: m.finMs);
          } else {
            ok = false; // recouvert en entier, ou coupé en deux
            break;
          }
          if (courant.dureeMs <= 0) {
            ok = false;
            break;
          }
        }
        if (ok) {
          changes[voisin.id] = courant;
        } else {
          irreductibles.add(voisin);
        }
      }
      if (irreductibles.isNotEmpty) {
        return Conflit(conflit.document, conflit.concernes, conflit.description, p,
            irreductibles: irreductibles);
      }
      return evaluer(p.avec(changes, '(en ajustant ${changes.length} voisin(s))'));

    case Resolution.ajusterElement:
      final modifies = p.modifies;
      if (modifies.length != 1) {
        return const Invalide(MotifInvalide.resolutionInapplicable,
            'ajusterElement ne s\'applique qu\'à une opération sur un seul sous-titre.');
      }
      final original = modifies.single;
      var debut = original.debutMs, fin = original.finMs;
      final irreductibles = <SousTitre>[];
      for (final n in conflit.concernes) {
        if (!(n.debutMs < fin && debut < n.finMs) && !(n.debutMs == debut && n.finMs == fin)) {
          continue; // plus en conflit après un ajustement précédent
        }
        if (n.debutMs <= debut) {
          debut = n.finMs > debut ? n.finMs : debut;
        } else if (n.finMs >= fin) {
          fin = n.debutMs;
        } else {
          irreductibles.add(n); // voisin au milieu : il faudrait couper en deux
        }
      }
      if (irreductibles.isNotEmpty || debut >= fin) {
        return Conflit(conflit.document, conflit.concernes, conflit.description, p,
            irreductibles: irreductibles.isEmpty ? conflit.concernes : irreductibles);
      }
      final r = evaluer(
          p.avec({original.id: original.avecTemps(debutMs: debut, finMs: fin)}, '(bornes réduites)'));
      return r is Conflit
          ? Conflit(conflit.document, conflit.concernes, conflit.description, p,
              irreductibles: r.concernes)
          : r;
  }
}
