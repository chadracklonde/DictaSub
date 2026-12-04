import 'package:dictasub/dictee/machine_bouton.dart' show ModeDictee;
import 'package:lisibilite/lisibilite.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'preferences.dart';

/// Lecture et écriture des préférences non secrètes.
abstract interface class DepotPreferences {
  Future<PreferencesDictaSub> lire();
  Future<void> ecrire(PreferencesDictaSub preferences);
}

/// Préfixe des clés : permet de vérifier dans les tests que rien d'autre
/// (et surtout aucun secret) n'est écrit.
const String prefixePreferences = 'dictasub.pref.';

/// Dépôt basé sur `shared_preferences` (fichier non chiffré : jamais de secret).
class DepotPreferencesLocal implements DepotPreferences {
  DepotPreferencesLocal([SharedPreferencesAsync? magasin])
    : _m = magasin ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _m;

  static const _lignes = '${prefixePreferences}lisibilite.lignes';
  static const _caracteres = '${prefixePreferences}lisibilite.caracteres';
  static const _vitesse = '${prefixePreferences}lisibilite.cps';
  static const _pasCourt = '${prefixePreferences}lecture.pasCourtS';
  static const _pasLong = '${prefixePreferences}lecture.pasLongS';
  static const _rejeu = '${prefixePreferences}lecture.rejeuS';
  static const _mode = '${prefixePreferences}dictee.mode';
  static const _moteur = '${prefixePreferences}transcription.moteur';
  static const _plafond = '${prefixePreferences}transcription.plafond';

  @override
  Future<PreferencesDictaSub> lire() async {
    const d = PreferencesDictaSub();
    final lignes = await _m.getInt(_lignes);
    final car = await _m.getInt(_caracteres);
    final cps = await _m.getDouble(_vitesse);
    final mode = await _m.getString(_mode);
    final moteur = await _m.getString(_moteur);
    return PreferencesDictaSub(
      lisibilite: ConfigurationLisibilite(
        maxLignes: _dans(lignes, BornesReglages.lignes, d.lisibilite.maxLignes),
        maxCaracteresParLigne: _dans(
          car,
          BornesReglages.caracteresParLigne,
          d.lisibilite.maxCaracteresParLigne,
        ),
        maxCaracteresParSeconde: (cps != null && cps > 0)
            ? cps
            : d.lisibilite.maxCaracteresParSeconde,
      ),
      pasCourtS: _dans(
        await _m.getInt(_pasCourt),
        BornesReglages.pasSecondes,
        d.pasCourtS,
      ),
      pasLongS: _dans(
        await _m.getInt(_pasLong),
        BornesReglages.pasSecondes,
        d.pasLongS,
      ),
      rejeuS: _dans(
        await _m.getInt(_rejeu),
        BornesReglages.rejeuSecondes,
        d.rejeuS,
      ),
      modeDicter:
          ModeDictee.values.where((e) => e.name == mode).firstOrNull ??
          d.modeDicter,
      moteur:
          MoteurTranscription.values
              .where((e) => e.name == moteur)
              .firstOrNull ??
          d.moteur,
      plafondDepense: _plafondValide(await _m.getDouble(_plafond)),
    );
  }

  @override
  Future<void> ecrire(PreferencesDictaSub p) async {
    await _m.setInt(_lignes, p.lisibilite.maxLignes);
    await _m.setInt(_caracteres, p.lisibilite.maxCaracteresParLigne);
    await _m.setDouble(_vitesse, p.lisibilite.maxCaracteresParSeconde);
    await _m.setInt(_pasCourt, p.pasCourtS);
    await _m.setInt(_pasLong, p.pasLongS);
    await _m.setInt(_rejeu, p.rejeuS);
    await _m.setString(_mode, p.modeDicter.name);
    await _m.setString(_moteur, p.moteur.name);
    final plafond = p.plafondDepense;
    if (plafond == null) {
      await _m.remove(_plafond);
    } else {
      await _m.setDouble(_plafond, plafond);
    }
  }

  static int _dans(int? v, ({int min, int max}) b, int defaut) =>
      (v == null || v < b.min || v > b.max) ? defaut : v;

  static double? _plafondValide(double? v) =>
      (v == null || v.isNaN || v.isInfinite || v < 0) ? null : v;
}
