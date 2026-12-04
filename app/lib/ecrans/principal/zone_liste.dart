import 'package:material_ui/material_ui.dart';
import 'package:modele/modele.dart';

import '../../onde/format_temps.dart';
import '../../theme/jetons.dart';
import 'controleur_principal.dart';
import 'touche.dart';

/// Zone qui occupe le milieu de l'écran : message, liste des sous-titres ou
/// panneau de correction, et question de la règle d'horodatage.
class ZoneListe extends StatelessWidget {
  const ZoneListe({super.key, required this.controleur, this.surCorrigerComplet});

  /// Ouvre l'écran Corriger complet (découpage, conflits) pour ce sous-titre.
  final void Function(String id)? surCorrigerComplet;

  final ControleurPrincipal controleur;

  @override
  Widget build(BuildContext context) {
    final c = controleur;
    final enEdition = c.idEdition != null && c.document.parId(c.idEdition!) != null;
    final theme = Theme.of(context);
    final avis = _Avis(controleur: c);
    final demande = c.demande;
    if (enEdition) {
      return ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: Jetons.marge,
          vertical: Jetons.marge * 2 / 3,
        ),
        children: [
          if (demande != null) _CarteDecision(demande: demande),
          PanneauCorrection(
            key: ValueKey(c.idEdition),
            controleur: c,
            surCorrigerComplet: surCorrigerComplet,
          ),
        ],
      );
    }
    final sousTitres = c.document.sousTitres;
    final entete = 1 + (demande != null ? 1 : 0);
    return ListView.separated(
      padding: const EdgeInsets.symmetric(
        horizontal: Jetons.marge,
        vertical: Jetons.marge * 2 / 3,
      ),
      itemCount: entete + sousTitres.length,
      separatorBuilder: (_, _) => const SizedBox(height: Jetons.marge / 2),
      itemBuilder: (context, i) {
        if (i == 0) return avis;
        if (demande != null && i == 1) return _CarteDecision(demande: demande);
        final s = sousTitres[i - entete];
        return _CarteSousTitre(
          sousTitre: s,
          actif: s.id == c.idActif,
          enTranscription: c.estEnTranscription(s.id),
          alertes: c.alertesDe(s).map((a) => a.message).toList(),
          surAppui: () => c.ouvrir(s.id),
          theme: theme,
        );
      },
    );
  }
}

class _Avis extends StatelessWidget {
  const _Avis({required this.controleur});

  final ControleurPrincipal controleur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = controleur;
    final type = c.avisType;
    final couleur = switch (type) {
      TypeAvis.erreur => Jetons.dangerTexte,
      _ => Jetons.texteAttenue,
    };
    final style = theme.textTheme.bodySmall!.copyWith(color: couleur);
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (type == TypeAvis.enCours)
            const Padding(
              padding: EdgeInsets.only(right: Jetons.marge / 2, top: 1),
              child: SizedBox(
                width: Jetons.margeLarge - 2,
                height: Jetons.margeLarge - 2,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (type == TypeAvis.erreur)
            Padding(
              padding: const EdgeInsets.only(right: Jetons.marge / 2),
              child: Icon(Icons.error_outline, size: Jetons.margeLarge, color: couleur),
            ),
          Expanded(child: Text(c.avisTexte, style: style)),
        ],
      ),
    );
  }
}

class _CarteSousTitre extends StatelessWidget {
  const _CarteSousTitre({
    required this.sousTitre,
    required this.actif,
    required this.enTranscription,
    required this.alertes,
    required this.surAppui,
    required this.theme,
  });

  final SousTitre sousTitre;
  final bool actif;
  final bool enTranscription;
  final List<String> alertes;
  final VoidCallback surAppui;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final s = sousTitre;
    final plage = formaterPlage(s.debutMs, s.finMs);
    final texte = s.texte.isEmpty
        ? (enTranscription ? 'Transcription en cours…' : 'Texte vide : touchez pour écrire')
        : s.texte;
    final libelle = 'Sous-titre de ${formaterTemps(s.debutMs)} à '
        '${formaterTemps(s.finMs)} : $texte'
        '${alertes.isEmpty ? '' : '. Lisibilité : ${alertes.join(', ')}'}';
    return Semantics(
      button: true,
      selected: actif,
      label: libelle,
      hint: 'Ouvrir pour corriger',
      excludeSemantics: true,
      child: Material(
        color: Jetons.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Jetons.rayonBouton),
          side: BorderSide(
            color: actif ? Jetons.accent : Jetons.bordureDouce,
            width: actif ? 2 : 1,
          ),
        ),
        child: InkWell(
          key: ValueKey('sous-titre-${s.id}'),
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Jetons.rayonBouton),
          ),
          onTap: surAppui,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Jetons.boutonPrincipal),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Jetons.marge,
                vertical: Jetons.marge * 7 / 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    plage,
                    style: theme.textTheme.bodySmall!.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: Jetons.marge / 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (enTranscription)
                        const Padding(
                          padding: EdgeInsets.only(right: Jetons.marge / 2, top: 2),
                          child: SizedBox(
                            width: Jetons.margeLarge - 2,
                            height: Jetons.margeLarge - 2,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      Expanded(
                        child: Text(
                          texte,
                          style: theme.textTheme.bodyMedium!.copyWith(
                            fontStyle: s.texte.isEmpty ? FontStyle.italic : null,
                            color: s.texte.isEmpty ? Jetons.texteAttenue : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (alertes.isNotEmpty) ...[
                    const SizedBox(height: Jetons.marge / 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(right: Jetons.marge / 3, top: 1),
                          child: Icon(
                            Icons.warning_amber_rounded,
                            size: Jetons.margeLarge,
                            color: Jetons.alerte,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Lisibilité : ${alertes.join(' · ')}',
                            style: theme.textTheme.bodySmall!.copyWith(
                              color: Jetons.alerte,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Question de la règle d'horodatage : l'utilisateur choisit, rien n'est posé
/// avant sa réponse.
class _CarteDecision extends StatelessWidget {
  const _CarteDecision({required this.demande});

  final DemandeDecision demande;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      label: '${demande.titre}. ${demande.message}',
      child: Container(
        key: const ValueKey('carte-decision'),
        margin: const EdgeInsets.only(bottom: Jetons.marge / 2),
        padding: const EdgeInsets.all(Jetons.marge),
        decoration: BoxDecoration(
          color: Jetons.surface,
          borderRadius: BorderRadius.circular(Jetons.rayonCarte),
          border: Border.all(color: Jetons.alerte, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.help_outline, size: Jetons.margeLarge + 4, color: Jetons.alerte),
                const SizedBox(width: Jetons.marge / 2),
                Expanded(
                  child: Text(
                    demande.titre,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Jetons.marge / 3),
            Text(demande.message, style: theme.textTheme.bodyMedium),
            const SizedBox(height: Jetons.marge / 2),
            for (final choix in demande.choix) ...[
              Touche(
                libelle: choix.libelle,
                hauteur: Jetons.boutonPrincipal,
                fond: choix.principal ? Jetons.accent : null,
                couleurBord: choix.principal ? Jetons.accent : Jetons.bordure,
                surAppui: () => choix.executer(),
                enfant: Text(
                  choix.libelle,
                  style: theme.textTheme.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w700,
                    color: choix.principal ? Jetons.surAccent : Jetons.texte,
                  ),
                ),
              ),
              const SizedBox(height: Jetons.marge / 2),
            ],
          ],
        ),
      ),
    );
  }
}

/// Panneau de correction d'un sous-titre (EF12, EF13) : le texte change, les
/// bornes jamais.
class PanneauCorrection extends StatefulWidget {
  const PanneauCorrection({
    super.key,
    required this.controleur,
    this.surCorrigerComplet,
  });

  final void Function(String id)? surCorrigerComplet;

  final ControleurPrincipal controleur;

  @override
  State<PanneauCorrection> createState() => _EtatPanneauCorrection();
}

class _EtatPanneauCorrection extends State<PanneauCorrection> {
  late final TextEditingController _champ;
  late final FocusNode _focus;

  ControleurPrincipal get c => widget.controleur;

  @override
  void initState() {
    super.initState();
    _champ = TextEditingController(text: c.texteEdition);
    _focus = FocusNode();
    _focus.addListener(() {
      if (!_focus.hasFocus) c.validerBrouillon();
    });
    c.addListener(_synchroniser);
  }

  /// Le texte peut changer sans frappe (transcription, annulation) : le champ
  /// suit, sauf pendant que l'utilisateur tape.
  void _synchroniser() {
    final voulu = c.texteEdition;
    if (voulu != _champ.text && !_focus.hasFocus) {
      _champ.value = TextEditingValue(
        text: voulu,
        selection: TextSelection.collapsed(offset: voulu.length),
      );
    }
  }

  @override
  void dispose() {
    c.removeListener(_synchroniser);
    _champ.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = c.document.parId(c.idEdition!)!;
    final alertes = c.alertesEdition;
    final bordure = OutlineInputBorder(
      borderRadius: BorderRadius.circular(Jetons.rayonChamp),
      borderSide: const BorderSide(color: Jetons.accent, width: 2),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Texte du sous-titre · ${formaterPlage(s.debutMs, s.finMs)}',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: Jetons.marge / 3),
        SizedBox(
          height: 72,
          child: Semantics(
            textField: true,
            label: 'Texte du sous-titre',
            child: TextField(
              key: const ValueKey('champ-texte'),
              controller: _champ,
              focusNode: _focus,
              minLines: null,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              keyboardType: TextInputType.multiline,
              style: theme.textTheme.bodyMedium,
              onChanged: c.changerTexte,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: Jetons.rayonChamp,
                  vertical: Jetons.marge * 2 / 3,
                ),
                enabledBorder: bordure,
                focusedBorder: bordure,
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Jetons.marge / 3),
            child: Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: Jetons.marge / 3),
                    child: Icon(
                      alertes.isEmpty
                          ? Icons.check_circle_outline
                          : Icons.warning_amber_rounded,
                      size: Jetons.margeLarge,
                      color: alertes.isEmpty ? Jetons.texteAttenue : Jetons.alerte,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      alertes.isEmpty
                          ? 'Lisibilité correcte. Corriger le texte ne change pas l’horodatage.'
                          : 'Alerte de lisibilité : ${alertes.map((a) => a.message).join(' · ')}.',
                      key: const ValueKey('aide-lisibilite'),
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: alertes.isEmpty ? Jetons.texteAttenue : Jetons.alerte,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Touche(
                libelle: 'Redicter',
                hauteur: Jetons.boutonPrincipal,
                surAppui: c.enRegistrement || c.enSauvegarde
                    ? null
                    : c.redicterManuellement,
                enfant: Text(
                  'Redicter',
                  style: theme.textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(width: Jetons.marge * 2 / 3),
            Expanded(
              child: Touche(
                libelle: 'Terminé',
                hauteur: Jetons.boutonPrincipal,
                fond: Jetons.accent,
                couleurBord: Jetons.accent,
                surAppui: c.terminer,
                enfant: Text(
                  'Terminé',
                  style: theme.textTheme.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Jetons.surAccent,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (widget.surCorrigerComplet != null) ...[
          const SizedBox(height: Jetons.marge / 3),
          Touche(
            libelle: 'Régler en détail : découper, bornes, conflits',
            hauteur: Jetons.cibleMin,
            couleurBord: Colors.transparent,
            surAppui: c.enRegistrement || c.enSauvegarde
                ? null
                : () {
                    c.validerBrouillon();
                    widget.surCorrigerComplet!(s.id);
                  },
            enfant: Text(
              'Régler en détail : découper, bornes, conflits',
              style: theme.textTheme.bodySmall!.copyWith(color: Jetons.accent),
            ),
          ),
        ],
      ],
    );
  }
}
