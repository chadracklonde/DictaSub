import 'dart:io';

import 'package:modele/modele.dart' show SousTitre;
import 'package:path/path.dart' as p;

import 'depot_projets.dart' show CodeErreurDepot, ErreurDepot;

/// Opérations élémentaires que chaque dépôt (stockage SQLite, mémoire) fournit
/// au moteur de sauvegarde. Chaque opération est validée tout de suite.
abstract interface class PortSousTitres {
  Future<List<SousTitre>> lireStockes(String projetId);

  /// Dossier de travail de la dictée du projet (clips écrits au fil de l'eau).
  Directory dossierClips(String projetId);

  Future<bool> aBrouillon(String id);

  /// Ajoute un sous-titre. [brouillonId] : valide le brouillon (clip déjà
  /// sur le disque) ; sinon [clip] est copié ; sinon sous-titre sans clip.
  /// Rend le sous-titre tel que stocké (chemin de clip stocké).
  Future<SousTitre> ajouter(
    String projetId,
    SousTitre s, {
    String? brouillonId,
    File? clip,
  });

  Future<void> corrigerTexte(String id, String texte);
  Future<void> ajusterTemps(String id, int debutMs, int finMs);

  /// Remplace le clip (texte facultatif) en gardant les temps. [brouillonId]
  /// est abandonné ensuite (son clip a été copié).
  Future<SousTitre> redicter(
    String id, {
    required File clip,
    String? brouillonId,
    String? texte,
  });

  /// Retire le sous-titre de la base SANS effacer son clip (annulation
  /// possible : voir la corbeille du moteur).
  Future<void> retirer(String id);

  File fichierClip(String projetId, String relatif);
  Future<void> supprimerClip(String projetId, String relatif);
}

/// Identifiant d'une dictée d'après le nom de son fichier de travail
/// (`dictee-123.wav` ou `dictee-123.brut.wav` donnent `dictee-123`).
String idDictee(String nomFichier) => p
    .basename(nomFichier)
    .replaceFirst(RegExp(r'(\.brut)?\.[A-Za-z0-9]+$'), '');

class _EtatProjet {
  _EtatProjet(this.vu, this.stocke);

  /// Dernier document confié au moteur (noms de clips du document).
  final Map<String, SousTitre> vu;

  /// Sous-titres tels que stockés (chemins de clips stockés).
  final Map<String, SousTitre> stocke;

  /// Sous-titres retirés dont le clip est encore sur le disque (annuler).
  final Map<String, SousTitre> corbeille = {};
  Future<void> file = Future<void>.value();
}

/// Moteur de sauvegarde automatique : compare le document de l'écran au
/// dernier état connu et applique ajouts, corrections de texte, bornes,
/// redictées et suppressions, chacun en transaction immédiate.
///
/// Règles : un clip est toujours sur le disque avant la base ; une opération
/// qui échoue n'est pas oubliée (elle sera retentée à la sauvegarde suivante) ;
/// le texte vide d'une dictée non transcrite est enregistré avec son clip.
class MoteurSauvegarde {
  MoteurSauvegarde(this._port);

  final PortSousTitres _port;
  final Map<String, _EtatProjet> _projets = {};

  Future<_EtatProjet> _etat(String projetId) async {
    final connu = _projets[projetId];
    if (connu != null) return connu;
    final stockes = await _port.lireStockes(projetId);
    return _projets[projetId] = _EtatProjet(
      {for (final s in stockes) s.id: s},
      {for (final s in stockes) s.id: s},
    );
  }

  /// Enregistre l'état [voulu] du projet. Les appels sont mis en file par
  /// projet : l'ordre est respecté. Lève [ErreurDepot] si une opération a
  /// échoué (les autres sont faites).
  Future<void> enregistrer(String projetId, List<SousTitre> voulu) {
    final copie = List<SousTitre>.of(voulu);
    return _enFile(projetId, () => _appliquer(projetId, copie));
  }

  /// Supprime les clips des sous-titres retirés pour de bon (fin de session).
  Future<void> purgerCorbeille(String projetId) => _enFile(projetId, () async {
    final e = await _etat(projetId);
    for (final s in e.corbeille.values) {
      final c = s.clipAudio;
      if (c != null) await _port.supprimerClip(projetId, c);
    }
    e.corbeille.clear();
  });

  /// Oublie l'état mémorisé (le prochain appel relit le stockage).
  void oublier(String projetId) => _projets.remove(projetId);

  Future<void> _enFile(String projetId, Future<void> Function() tache) async {
    final e = await _etat(projetId);
    final suite = e.file.then((_) => tache());
    // La file continue même si la tâche échoue.
    e.file = suite.then((_) {}, onError: (_) {});
    return suite;
  }

  Future<void> _appliquer(String projetId, List<SousTitre> voulu) async {
    final e = await _etat(projetId);
    final echecs = <String>[];
    final ids = {for (final s in voulu) s.id};

    for (final s in voulu) {
      final avant = e.vu[s.id];
      try {
        if (avant == null) {
          await _ajouter(projetId, e, s);
        } else if (avant != s) {
          await _modifier(projetId, e, avant, s);
        }
      } catch (err) {
        echecs.add('${s.id} ($err)');
      }
    }
    for (final id in e.vu.keys.toList()) {
      if (ids.contains(id)) continue;
      try {
        await _port.retirer(id);
        final st = e.stocke.remove(id);
        if (st != null && st.clipAudio != null) e.corbeille[id] = st;
        e.vu.remove(id);
      } catch (err) {
        echecs.add('$id ($err)');
      }
    }
    if (echecs.isNotEmpty) {
      throw ErreurDepot(
        CodeErreurDepot.ecriture,
        'La sauvegarde de ${echecs.length} sous-titre(s) a échoué ; '
        'elle sera retentée : ${echecs.join(', ')}',
      );
    }
  }

  File? _fichierDictee(String projetId, String nom) {
    final f = File(p.join(_port.dossierClips(projetId).path, p.basename(nom)));
    return f.existsSync() ? f : null;
  }

  Future<void> _ajouter(String projetId, _EtatProjet e, SousTitre s) async {
    File? clip;
    String? brouillon;
    String? aEffacer;
    final nom = s.clipAudio;
    if (nom != null) {
      final enCorbeille = e.corbeille[s.id];
      if (enCorbeille != null && enCorbeille.clipAudio != null) {
        // Annulation d'une suppression : on remet le clip gardé.
        final f = _port.fichierClip(projetId, enCorbeille.clipAudio!);
        if (f.existsSync()) {
          clip = f;
          aEffacer = enCorbeille.clipAudio;
        }
      }
      if (clip == null) {
        clip = _fichierDictee(projetId, nom);
        final id = idDictee(nom);
        if (clip != null && await _port.aBrouillon(id)) brouillon = id;
      }
    }
    final stocke = await _port.ajouter(
      projetId,
      SousTitre(id: s.id, debutMs: s.debutMs, finMs: s.finMs, texte: s.texte),
      brouillonId: brouillon,
      clip: clip,
    );
    e.stocke[s.id] = stocke;
    e.vu[s.id] = s;
    if (aEffacer != null) {
      e.corbeille.remove(s.id);
      await _port.supprimerClip(projetId, aEffacer);
    }
  }

  Future<void> _modifier(
    String projetId,
    _EtatProjet e,
    SousTitre avant,
    SousTitre s,
  ) async {
    if (avant.debutMs != s.debutMs || avant.finMs != s.finMs) {
      await _port.ajusterTemps(s.id, s.debutMs, s.finMs);
    }
    var texteFait = false;
    if (avant.clipAudio != s.clipAudio && s.clipAudio != null) {
      final f = _fichierDictee(projetId, s.clipAudio!);
      if (f != null) {
        final id = idDictee(s.clipAudio!);
        final b = await _port.aBrouillon(id) ? id : null;
        e.stocke[s.id] = await _port.redicter(
          s.id,
          clip: f,
          brouillonId: b,
          texte: s.texte,
        );
        texteFait = true;
      }
    }
    if (!texteFait && avant.texte != s.texte) {
      await _port.corrigerTexte(s.id, s.texte);
    }
    e.vu[s.id] = s;
  }
}
