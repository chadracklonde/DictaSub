import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../dictee/enregistreur.dart';
import '../ecrans/exporter/ecriture_export.dart';
import '../ecrans/exporter/preparation_export.dart';
import '../onde/source_onde.dart';
import '../theme/jetons.dart';

/// Forme d'onde pas encore branchée (elle viendra du travail sur
/// `app/lib/onde/`). Chaque demande échoue avec un message clair : l'écran
/// principal l'affiche sans bloquer le reste, et le calage sur les silences
/// annonce qu'il est indisponible.
class SourceOndeNonBranchee implements SourceOnde {
  const SourceOndeNonBranchee();

  @override
  Future<List<double>> pics({
    required int debutMs,
    required int finMs,
    required int nombre,
  }) async => throw StateError('La forme d\'onde n\'est pas encore disponible.');
}

/// Décore un enregistreur : avant la première demande d'autorisation du micro,
/// explique pourquoi (au bon moment, quand l'utilisateur veut dicter).
class EnregistreurExplique implements Enregistreur {
  EnregistreurExplique(this._interne, {this.expliquer});

  final Enregistreur _interne;

  /// Rend vrai si l'utilisateur accepte de continuer.
  final Future<bool> Function()? expliquer;

  @override
  Future<bool> permissionAccordee({bool demander = true}) async {
    if (await _interne.permissionAccordee(demander: false)) return true;
    if (!demander) return false;
    final e = expliquer;
    if (e != null && !await e()) return false;
    return _interne.permissionAccordee(demander: true);
  }

  @override
  Future<Stream<Uint8List>> demarrer() => _interne.demarrer();

  @override
  Future<void> arreter() => _interne.arreter();

  @override
  Stream<InterruptionEnregistreur> get interruptions =>
      _interne.interruptions;

  @override
  Future<void> liberer() => _interne.liberer();
}

/// Écriture d'export qui note l'export réussi (état « exporté »).
class EcritureMarqueExporte implements EcritureExport {
  EcritureMarqueExporte(this._interne, this._surEcrit);

  final EcritureExport _interne;
  final Future<void> Function() _surEcrit;

  Future<ResultatEcriture> _noter(ResultatEcriture r) async {
    if (r is Ecrit) {
      try {
        await _surEcrit();
      } catch (_) {
        // Le fichier est écrit ; l'état « exporté » n'est qu'indicatif.
      }
    }
    return r;
  }

  @override
  Future<ResultatEcriture> enregistrer(FichierExport f) async =>
      _noter(await _interne.enregistrer(f));

  @override
  Future<ResultatEcriture> partager(FichierExport f) async =>
      _noter(await _interne.partager(f));
}

/// Explication affichée avant la demande d'autorisation du micro.
Future<bool> expliquerMicroParDefaut(BuildContext contexte) async {
  final r = await showDialog<bool>(
    context: contexte,
    builder: (ctx) => AlertDialog(
      backgroundColor: Jetons.surface,
      title: const Text('Autoriser le micro ?'),
      content: const Text(
        'DictaSub enregistre votre voix pour chaque sous-titre. L\'audio '
        'reste sur cet appareil ; seul l\'audio dicté peut être envoyé en '
        'ligne pour être transcrit, et seulement si vous l\'autorisez dans '
        'les Réglages. La vidéo n\'est jamais envoyée.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Pas maintenant'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Continuer'),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Transition de page courte ; sans animation si l'appareil demande de
/// réduire les animations.
class TransitionCourte extends PageTransitionsBuilder {
  const TransitionCourte();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 180);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 150);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return FadeTransition(opacity: animation, child: child);
  }
}
