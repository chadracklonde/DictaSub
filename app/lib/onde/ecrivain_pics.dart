/// Écriture atomique et reprenable du fichier de pics. Dart pur.
///
/// - Pendant l'extraction, tout s'écrit dans `<final>.partiel`.
/// - Des points de contrôle (données vidées sur disque, PUIS compteur de
///   fenêtres prêtes mis à jour dans l'en-tête) permettent de reprendre après
///   une coupure : on perd au plus l'intervalle entre deux points.
/// - À la fin, le fichier est complété, marqué « complet », puis RENOMMÉ en
///   `<final>` : un fichier final est toujours entier.
/// - Si la vidéo a changé (taille ou durée), le cache est jeté.
library;

import 'dart:io';
import 'dart:typed_data';

import 'format_pics.dart';

class EcrivainPics {
  EcrivainPics._(this._fichier, this._entete, this._chemin, this._intervalle);

  final RandomAccessFile? _fichier;
  EntetePics _entete;
  final String _chemin;
  final int _intervalle;
  int _depuisPointDeControle = 0;
  bool _ferme = false;

  /// Vrai si le fichier final existait déjà, complet et à jour : rien à faire.
  bool get dejaComplet => _fichier == null;

  /// Nombre de fenêtres déjà prêtes (point de départ d'une reprise).
  int get nombrePrets => _entete.nombrePrets;

  EntetePics get entete => _entete;

  /// Ouvre l'écrivain pour [cheminFinal] : reprend un fichier partiel valide,
  /// reconnaît un fichier final à jour, ou repart de zéro.
  ///
  /// [pointDeControleFenetres] : nombre de fenêtres entre deux points de
  /// contrôle (250 = 5 s d'audio à 20 ms).
  static EcrivainPics ouvrir({
    required String cheminFinal,
    required EntetePics attendu,
    int pointDeControleFenetres = 250,
  }) {
    final fin = File(cheminFinal);
    final partiel = File(cheminPartiel(cheminFinal));

    final existant = _lireEntete(fin);
    if (existant != null) {
      if (existant.complet && existant.memeContenuQue(attendu)) {
        return EcrivainPics._(null, existant, cheminFinal, pointDeControleFenetres);
      }
      fin.deleteSync(); // périmé : autre vidéo, autre format
    } else if (fin.existsSync()) {
      fin.deleteSync(); // illisible
    }

    if (partiel.existsSync()) {
      final e = _lireEntete(partiel);
      if (e != null && !e.complet && e.memeContenuQue(attendu)) {
        final f = partiel.openSync(mode: FileMode.append);
        // On ne fait confiance qu'aux fenêtres réellement présentes.
        final presentes = f.lengthSync() - tailleEntetePics;
        final prets = presentes < e.nombrePrets
            ? (presentes < 0 ? 0 : presentes)
            : e.nombrePrets;
        f.truncateSync(tailleEntetePics + prets);
        f.setPositionSync(tailleEntetePics + prets);
        return EcrivainPics._(
          f,
          e.avec(nombrePrets: prets),
          cheminFinal,
          pointDeControleFenetres,
        );
      }
      partiel.deleteSync();
    }

    final f = partiel.openSync(mode: FileMode.write);
    f.writeFromSync(attendu.encoder());
    f.flushSync();
    return EcrivainPics._(f, attendu, cheminFinal, pointDeControleFenetres);
  }

  /// Ajoute des pics (octets quantifiés) à la suite. Ce qui dépasse le nombre
  /// total de fenêtres est ignoré.
  void ajouter(Uint8List pics) {
    final f = _fichier;
    if (f == null || _ferme || pics.isEmpty) return;
    final place = _entete.nombreTotal - _entete.nombrePrets;
    final n = pics.length < place ? pics.length : place;
    if (n <= 0) return;
    f.writeFromSync(pics, 0, n);
    _entete = _entete.avec(nombrePrets: _entete.nombrePrets + n);
    _depuisPointDeControle += n;
    if (_depuisPointDeControle >= _intervalle) pointDeControle();
  }

  /// Vide les données sur disque, puis met à jour le compteur de l'en-tête.
  void pointDeControle() {
    final f = _fichier;
    if (f == null || _ferme) return;
    f.flushSync();
    final fin = f.positionSync();
    f.setPositionSync(0);
    f.writeFromSync(_entete.encoder());
    f.flushSync();
    f.setPositionSync(fin);
    _depuisPointDeControle = 0;
  }

  /// Complète avec du silence (l'audio peut finir avant la durée annoncée),
  /// marque le fichier complet et le renomme en fichier final.
  void terminer() {
    final f = _fichier;
    if (f == null || _ferme) return;
    final manque = _entete.nombreTotal - _entete.nombrePrets;
    if (manque > 0) {
      f.writeFromSync(Uint8List(manque));
      _entete = _entete.avec(nombrePrets: _entete.nombreTotal);
    }
    _entete = _entete.avec(complet: true);
    pointDeControle();
    f.closeSync();
    _ferme = true;
    _renommer();
  }

  /// Arrête sans finir (annulation, erreur) : le partiel est gardé pour une
  /// reprise.
  void fermer() {
    final f = _fichier;
    if (f == null || _ferme) return;
    pointDeControle();
    f.closeSync();
    _ferme = true;
  }

  void _renommer() {
    final partiel = File(cheminPartiel(_chemin));
    // Sous Windows, un lecteur qui a le fichier ouvert à cet instant peut
    // faire échouer le renommage : on réessaie un court instant.
    for (var essai = 0;; essai++) {
      try {
        partiel.renameSync(_chemin);
        return;
      } on FileSystemException {
        if (essai >= 20) rethrow;
        sleep(const Duration(milliseconds: 50));
      }
    }
  }

  static EntetePics? _lireEntete(File fichier) {
    if (!fichier.existsSync()) return null;
    RandomAccessFile? f;
    try {
      f = fichier.openSync();
      return EntetePics.decoder(f.readSync(tailleEntetePics));
    } on FileSystemException {
      return null;
    } finally {
      f?.closeSync();
    }
  }
}
