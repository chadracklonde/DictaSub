import 'package:dictasub/dictee/machine_bouton.dart' show ModeDictee;
import 'package:lisibilite/lisibilite.dart';

/// Moteur de transcription choisi par l'utilisateur (EF7).
enum MoteurTranscription {
  /// En ligne s'il y a Internet, sinon sur l'appareil.
  automatique,

  /// En ligne uniquement (échoue sans réseau, sans clé ou au plafond).
  enLigne,

  /// Local imposé : aucun audio n'est envoyé.
  localImpose,
}

/// Bornes des réglages numériques (partagées par l'écran et la validation).
abstract final class BornesReglages {
  static const lignes = (min: 1, max: 3);
  static const caracteresParLigne = (min: 20, max: 50);
  static const caracteresParSeconde = (min: 10, max: 25);
  static const pasSecondes = (min: 1, max: 60);
  static const rejeuSecondes = (min: 1, max: 30);
}

/// Préférences NON secrètes. La clé d'accès n'y figure jamais : elle vit dans
/// le stockage sécurisé (voir `CoffreCle`).
class PreferencesDictaSub {
  const PreferencesDictaSub({
    this.lisibilite = const ConfigurationLisibilite(),
    this.pasCourtS = 5,
    this.pasLongS = 10,
    this.rejeuS = 5,
    this.modeDicter = ModeDictee.maintenir,
    this.moteur = MoteurTranscription.automatique,
    this.plafondDepense,
  });

  final ConfigurationLisibilite lisibilite;
  final int pasCourtS;
  final int pasLongS;
  final int rejeuS;

  /// Mode du bouton Dicter proposé par défaut.
  final ModeDictee modeDicter;
  final MoteurTranscription moteur;

  /// Plafond de dépense en ligne, dans l'unité du `CompteurDepense`.
  /// `null` : aucun plafond fixé.
  final double? plafondDepense;

  PreferencesDictaSub copieAvec({
    ConfigurationLisibilite? lisibilite,
    int? pasCourtS,
    int? pasLongS,
    int? rejeuS,
    ModeDictee? modeDicter,
    MoteurTranscription? moteur,
    double? plafondDepense,
    bool sansPlafond = false,
  }) =>
      PreferencesDictaSub(
        lisibilite: lisibilite ?? this.lisibilite,
        pasCourtS: pasCourtS ?? this.pasCourtS,
        pasLongS: pasLongS ?? this.pasLongS,
        rejeuS: rejeuS ?? this.rejeuS,
        modeDicter: modeDicter ?? this.modeDicter,
        moteur: moteur ?? this.moteur,
        plafondDepense:
            sansPlafond ? null : (plafondDepense ?? this.plafondDepense),
      );

  @override
  bool operator ==(Object other) =>
      other is PreferencesDictaSub &&
      other.lisibilite == lisibilite &&
      other.pasCourtS == pasCourtS &&
      other.pasLongS == pasLongS &&
      other.rejeuS == rejeuS &&
      other.modeDicter == modeDicter &&
      other.moteur == moteur &&
      other.plafondDepense == plafondDepense;

  @override
  int get hashCode => Object.hash(lisibilite, pasCourtS, pasLongS, rejeuS,
      modeDicter, moteur, plafondDepense);
}
