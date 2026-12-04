import 'package:dictasub/dictee/machine_bouton.dart' show ModeDictee;
import 'package:dictasub/reglages/compteur_depense.dart';
import 'package:dictasub/reglages/preferences.dart';
import 'package:dictasub/reglages/service_reglages.dart';
import 'package:dictasub/theme/jetons.dart';
import 'package:flutter/services.dart';
import 'package:lisibilite/lisibilite.dart';
import 'package:material_ui/material_ui.dart';

/// Gestion du modèle de transcription hors ligne (injectée par l'appelant ;
/// la carte est masquée si elle est absente).
abstract interface class GestionModeleLocal {
  Future<bool> estInstalle();
  Future<void> installer();
  Future<void> retirer();
}

/// Écran « Réglages » : moteur de transcription, clé d'accès, plafond de
/// dépense, modèle hors ligne, bouton Dicter, pas de lecture et rejeu, seuils
/// de lisibilité. Toute la logique passe par [service] ; [onRetour] est branché
/// par l'appelant.
class EcranReglages extends StatefulWidget {
  const EcranReglages({
    super.key,
    required this.service,
    this.onRetour,
    this.modeleLocal,
  });

  final ServiceReglages service;
  final VoidCallback? onRetour;
  final GestionModeleLocal? modeleLocal;

  @override
  State<EcranReglages> createState() => _EtatEcranReglages();
}

class _EtatEcranReglages extends State<EcranReglages> {
  final _saisieCle = TextEditingController();
  final _saisiePlafond = TextEditingController();
  bool _cleVisible = false;
  String? _messageCle;
  bool _messageCleErreur = false;
  String? _messagePlafond;
  bool _messagePlafondErreur = false;
  bool? _modeleInstalle;
  bool _modeleOccupe = false;
  String? _messageModele;

  ServiceReglages get _s => widget.service;
  PreferencesDictaSub get _p => _s.preferences;

  @override
  void initState() {
    super.initState();
    _synchroniserPlafond();
    _s.addListener(_synchroniserPlafond);
    _chargerModele();
  }

  @override
  void dispose() {
    _s.removeListener(_synchroniserPlafond);
    // Ne laisse pas la clé saisie en mémoire du contrôleur.
    _saisieCle.clear();
    _saisieCle.dispose();
    _saisiePlafond.dispose();
    super.dispose();
  }

  String? _plafondAffiche;

  void _synchroniserPlafond() {
    final v = _p.plafondDepense;
    final texte = v == null ? '' : _formaterNombre(v);
    if (texte != _plafondAffiche) {
      _plafondAffiche = texte;
      _saisiePlafond.text = texte;
    }
  }

  Future<void> _chargerModele() async {
    final m = widget.modeleLocal;
    if (m == null) return;
    try {
      final v = await m.estInstalle();
      if (mounted) setState(() => _modeleInstalle = v);
    } on Object {
      if (mounted) {
        setState(() => _messageModele = 'État du modèle indisponible.');
      }
    }
  }

  Future<void> _basculerModele() async {
    final m = widget.modeleLocal;
    if (m == null || _modeleOccupe) return;
    setState(() {
      _modeleOccupe = true;
      _messageModele = null;
    });
    try {
      if (_modeleInstalle ?? false) {
        await m.retirer();
      } else {
        await m.installer();
      }
      final v = await m.estInstalle();
      if (mounted) setState(() => _modeleInstalle = v);
    } on Object {
      if (mounted) {
        setState(
          () => _messageModele = 'Opération impossible. Vérifiez la place et la connexion, puis réessayez.',
        );
      }
    } finally {
      if (mounted) setState(() => _modeleOccupe = false);
    }
  }

  Future<void> _enregistrerCle() async {
    final r = await _s.enregistrerCle(_saisieCle.text);
    if (!mounted) return;
    setState(() {
      _messageCleErreur = r != ResultatCle.enregistree;
      _messageCle = switch (r) {
        ResultatCle.enregistree =>
          'Clé enregistrée dans le stockage sécurisé de l’appareil.',
        ResultatCle.vide => 'Collez d’abord la clé dans le champ.',
        ResultatCle.caracteresInvalides =>
          'La clé contient des espaces ou des caractères non valides. '
              'Collez-la de nouveau, sans rien ajouter.',
        ResultatCle.echecStockage =>
          'Le stockage sécurisé de l’appareil n’a pas répondu. Réessayez.',
      };
      if (r == ResultatCle.enregistree) {
        _saisieCle.clear();
        _cleVisible = false;
      }
    });
  }

  Future<void> _effacerCle() async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Jetons.surface,
        title: const Text('Effacer la clé d’accès ?'),
        content: const Text(
          'La transcription en ligne ne fonctionnera plus tant qu’une clé '
          'n’est pas saisie de nouveau. Le mode local reste disponible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text(
              'Effacer la clé',
              style: TextStyle(color: Jetons.dangerTexte),
            ),
          ),
        ],
      ),
    );
    if (confirme != true) return;
    final ok = await _s.effacerCle();
    if (!mounted) return;
    setState(() {
      _messageCleErreur = !ok;
      _messageCle = ok
          ? 'Clé effacée de cet appareil.'
          : 'La clé n’a pas pu être effacée. Réessayez.';
    });
  }

  Future<void> _enregistrerPlafond() async {
    final texte = _saisiePlafond.text.trim();
    if (texte.isEmpty) {
      await _s.modifier(_p.copieAvec(sansPlafond: true));
      if (!mounted) return;
      setState(() {
        _messagePlafondErreur = false;
        _messagePlafond = 'Plafond retiré : aucune limite de dépense.';
      });
      return;
    }
    final v = double.tryParse(texte.replaceAll(',', '.'));
    if (v == null || v.isNaN || v.isInfinite || v <= 0) {
      setState(() {
        _messagePlafondErreur = true;
        _messagePlafond =
            'Saisissez un montant supérieur à 0, par exemple 10 '
            'ou 7,5.';
      });
      return;
    }
    await _s.modifier(_p.copieAvec(plafondDepense: v));
    if (!mounted) return;
    setState(() {
      _messagePlafondErreur = false;
      _messagePlafond = 'Plafond enregistré : ${_avecUnite(v)}.';
    });
  }

  String _avecUnite(double v) {
    final u = _s.unite;
    return u.isEmpty ? _formaterNombre(v) : '${_formaterNombre(v)} $u';
  }

  void _maj(PreferencesDictaSub p) => _s.modifier(p);

  void _majLisibilite({int? lignes, int? car, double? cps}) => _maj(
    _p.copieAvec(
      lisibilite: _p.lisibilite.copieAvec(
        maxLignes: lignes,
        maxCaracteresParLigne: car,
        maxCaracteresParSeconde: cps,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Jetons.fond,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 60,
              child: Row(
                children: [
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Retour',
                    onPressed: widget.onRetour,
                    constraints: const BoxConstraints(
                      minWidth: Jetons.cibleMin,
                      minHeight: Jetons.cibleMin,
                    ),
                    icon: const Icon(Icons.arrow_back, color: Jetons.texte),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Réglages',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _s,
                builder: (context, _) => ListView(
                  padding: const EdgeInsets.fromLTRB(
                    Jetons.margeLarge,
                    4,
                    Jetons.margeLarge,
                    Jetons.margeLarge,
                  ),
                  children: [
                    _sectionTranscription(context),
                    const SizedBox(height: Jetons.margeLarge),
                    _sectionCle(context),
                    const SizedBox(height: Jetons.margeLarge),
                    _sectionPlafond(context),
                    if (widget.modeleLocal != null) ...[
                      const SizedBox(height: Jetons.margeLarge),
                      _carteModele(context),
                    ],
                    const SizedBox(height: Jetons.margeLarge),
                    _sectionDicter(context),
                    const SizedBox(height: Jetons.margeLarge),
                    _sectionLecture(context),
                    const SizedBox(height: Jetons.margeLarge),
                    _sectionLisibilite(context),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTranscription(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final indice = switch (_p.moteur) {
      MoteurTranscription.automatique => 'En ligne s’il y a Internet, sinon sur l’appareil. Seul l’audio dicté est envoyé.',
      MoteurTranscription.enLigne =>
        'Toujours en ligne : la transcription échoue sans Internet, sans clé '
            'ou si le plafond est atteint. Seul l’audio dicté est envoyé.',
      MoteurTranscription.localImpose =>
        'Rien n’est envoyé : tout est transcrit sur l’appareil.',
    };
    return _Section(
      titre: 'Transcription',
      children: [
        _Segments<MoteurTranscription>(
          etiquetteGroupe: 'Mode de transcription',
          valeur: _p.moteur,
          options: const [
            (MoteurTranscription.automatique, 'Automatique'),
            (MoteurTranscription.enLigne, 'En ligne'),
            (MoteurTranscription.localImpose, 'Local seul'),
          ],
          onChange: (m) => _maj(_p.copieAvec(moteur: m)),
        ),
        Text(indice, style: t.bodySmall?.copyWith(height: 17 / 12)),
      ],
    );
  }

  Widget _sectionCle(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return _Section(
      titre: null,
      children: [
        Text(
          'Clé d’accès en ligne',
          style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Semantics(
                label: 'Clé d’accès en ligne',
                textField: true,
                obscured: !_cleVisible,
                child: TextField(
                  controller: _saisieCle,
                  obscureText: !_cleVisible,
                  autocorrect: false,
                  enableSuggestions: false,
                  enableIMEPersonalizedLearning: false,
                  autofillHints: null,
                  keyboardType: TextInputType.visiblePassword,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _enregistrerCle(),
                  inputFormatters: [
                    FilteringTextInputFormatter.deny(RegExp(r'\s')),
                  ],
                  decoration: InputDecoration(
                    hintText: 'Coller la clé ici',
                    hintStyle: const TextStyle(color: Jetons.texteAttenue),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    suffixIcon: IconButton(
                      tooltip: _cleVisible
                          ? 'Masquer la clé'
                          : 'Afficher la clé',
                      constraints: const BoxConstraints(
                        minWidth: Jetons.cibleMin,
                        minHeight: Jetons.cibleMin,
                      ),
                      onPressed: () =>
                          setState(() => _cleVisible = !_cleVisible),
                      icon: Icon(
                        _cleVisible ? Icons.visibility_off : Icons.visibility,
                        color: Jetons.texteAttenue,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _enregistrerCle,
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Jetons.rayonChamp),
                  ),
                ),
                child: const Text('Enregistrer'),
              ),
            ),
          ],
        ),
        Semantics(
          container: true,
          child: Row(
            children: [
              Icon(
                _s.aCle ? Icons.check_circle : Icons.key_off,
                size: 18,
                color: _s.aCle ? Jetons.accent : Jetons.texteAttenue,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _s.aCle
                      ? 'Une clé est enregistrée dans le stockage sécurisé.'
                      : 'Aucune clé enregistrée : seul le mode local fonctionne.',
                  style: t.bodyMedium,
                ),
              ),
            ],
          ),
        ),
        if (_s.aCle)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _effacerCle,
              icon: const Icon(
                Icons.delete_outline,
                size: 20,
                color: Jetons.dangerTexte,
              ),
              label: const Text(
                'Effacer la clé',
                style: TextStyle(color: Jetons.dangerTexte),
              ),
            ),
          ),
        if (_messageCle != null)
          _Retour(texte: _messageCle!, erreur: _messageCleErreur),
        Text(
          'Gardée sur cet appareil uniquement, jamais dans un fichier projet. '
          'Fixez aussi un plafond de dépense sur le compte du service.',
          style: t.bodySmall?.copyWith(height: 17 / 12),
        ),
      ],
    );
  }

  Widget _sectionPlafond(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final unite = _s.unite;
    final plafond = _p.plafondDepense;
    final etat = _s.etatPlafond;
    return _Section(
      titre: null,
      children: [
        Text(
          unite.isEmpty ? 'Plafond de dépense' : 'Plafond de dépense ($unite)',
          style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Semantics(
                label: unite.isEmpty
                    ? 'Plafond de dépense'
                    : 'Plafond de dépense en $unite',
                textField: true,
                child: TextField(
                  controller: _saisiePlafond,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _enregistrerPlafond(),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  decoration: const InputDecoration(
                    hintText: 'Aucun plafond',
                    hintStyle: TextStyle(color: Jetons.texteAttenue),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _enregistrerPlafond,
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Jetons.rayonChamp),
                  ),
                ),
                child: const Text('Enregistrer'),
              ),
            ),
          ],
        ),
        if (_messagePlafond != null)
          _Retour(texte: _messagePlafond!, erreur: _messagePlafondErreur),
        if (plafond != null && _s.depense != null)
          Semantics(
            container: true,
            label: 'Dépense en ligne',
            value: '${_avecUnite(_s.depense!)} sur ${_avecUnite(plafond)}',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dépense actuelle : ${_avecUnite(_s.depense!)} sur ${_avecUnite(plafond)}',
                  style: t.bodyMedium,
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(Jetons.rayonPetit),
                  child: LinearProgressIndicator(
                    value: (_s.depense! / plafond).clamp(0.0, 1.0),
                    minHeight: 8,
                    color: etat == EtatPlafond.atteint
                        ? Jetons.alerte
                        : Jetons.accent,
                    backgroundColor: Jetons.surfaceHaute,
                  ),
                ),
              ],
            ),
          ),
        if (etat == EtatPlafond.atteint)
          const _Bandeau(
            texte:
                'Plafond atteint : la transcription en ligne est suspendue. '
                'Le mode local reste disponible ; relevez le plafond pour '
                'reprendre en ligne.',
          ),
        if (etat == EtatPlafond.illisible)
          _Bandeau(
            texte: _s.compteurBranche
                ? 'Dépense illisible pour le moment : par prudence, la '
                      'transcription en ligne est suspendue.'
                : 'Aucun suivi de dépense n’est branché : par prudence, la '
                      'transcription en ligne reste suspendue tant qu’un '
                      'plafond est fixé.',
          ),
        Text(
          plafond == null
              ? 'Sans plafond, aucune limite n’est appliquée par l’application.'
              : 'L’envoi en ligne s’arrête dès que la dépense atteint le plafond.',
          style: t.bodySmall?.copyWith(height: 17 / 12),
        ),
      ],
    );
  }

  Widget _carteModele(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final installe = _modeleInstalle;
    return Container(
      padding: const EdgeInsets.all(Jetons.marge),
      decoration: BoxDecoration(
        color: Jetons.surface,
        borderRadius: BorderRadius.circular(Jetons.rayonBouton),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Modèle hors ligne',
                      style: t.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      installe == null
                          ? 'Vérification…'
                          : installe
                          ? 'Installé'
                          : 'Non installé · nécessaire sans Internet',
                      style: t.bodySmall,
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: (installe == null || _modeleOccupe)
                    ? null
                    : _basculerModele,
                child: Text(
                  _modeleOccupe
                      ? 'En cours…'
                      : (installe ?? false)
                      ? 'Retirer'
                      : 'Télécharger',
                ),
              ),
            ],
          ),
          if (_messageModele != null) ...[
            const SizedBox(height: 8),
            _Retour(texte: _messageModele!, erreur: true),
          ],
        ],
      ),
    );
  }

  Widget _sectionDicter(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return _Section(
      titre: 'Bouton Dicter',
      children: [
        _Segments<ModeDictee>(
          etiquetteGroupe: 'Mode du bouton Dicter par défaut',
          valeur: _p.modeDicter,
          options: const [
            (ModeDictee.maintenir, 'Maintenir'),
            (ModeDictee.basculer, 'Appuyer, réappuyer'),
          ],
          onChange: (m) => _maj(_p.copieAvec(modeDicter: m)),
        ),
        Text(
          _p.modeDicter == ModeDictee.maintenir
              ? 'Parlez tant que vous maintenez le bouton.'
              : 'Un appui démarre la dictée, un second appui l’arrête.',
          style: t.bodySmall?.copyWith(height: 17 / 12),
        ),
      ],
    );
  }

  Widget _sectionLecture(BuildContext context) {
    return _Section(
      titre: 'Lecture',
      children: [
        _LigneNombre(
          nom: 'Pas court (secondes)',
          valeur: _p.pasCourtS,
          min: BornesReglages.pasSecondes.min,
          max: BornesReglages.pasSecondes.max,
          onChange: (v) => _maj(_p.copieAvec(pasCourtS: v)),
        ),
        _LigneNombre(
          nom: 'Pas long (secondes)',
          valeur: _p.pasLongS,
          min: BornesReglages.pasSecondes.min,
          max: BornesReglages.pasSecondes.max,
          onChange: (v) => _maj(_p.copieAvec(pasLongS: v)),
        ),
        _LigneNombre(
          nom: 'Rejeu du dernier passage (secondes)',
          valeur: _p.rejeuS,
          min: BornesReglages.rejeuSecondes.min,
          max: BornesReglages.rejeuSecondes.max,
          onChange: (v) => _maj(_p.copieAvec(rejeuS: v)),
        ),
      ],
    );
  }

  Widget _sectionLisibilite(BuildContext context) {
    final l = _p.lisibilite;
    return _Section(
      titre: 'Lisibilité',
      children: [
        _LigneNombre(
          nom: 'Lignes au plus',
          valeur: l.maxLignes,
          min: BornesReglages.lignes.min,
          max: BornesReglages.lignes.max,
          onChange: (v) => _majLisibilite(lignes: v),
        ),
        _LigneNombre(
          nom: 'Caractères par ligne',
          valeur: l.maxCaracteresParLigne,
          min: BornesReglages.caracteresParLigne.min,
          max: BornesReglages.caracteresParLigne.max,
          onChange: (v) => _majLisibilite(car: v),
        ),
        _LigneNombre(
          nom: 'Caractères par seconde',
          valeur: l.maxCaracteresParSeconde.round(),
          min: BornesReglages.caracteresParSeconde.min,
          max: BornesReglages.caracteresParSeconde.max,
          onChange: (v) => _majLisibilite(cps: v.toDouble()),
        ),
        SizedBox(
          height: Jetons.cibleMin,
          child: OutlinedButton(
            onPressed: () =>
                _maj(_p.copieAvec(lisibilite: const ConfigurationLisibilite())),
            child: const Text(
              'Revenir aux valeurs standard',
              style: TextStyle(fontSize: 13),
            ),
          ),
        ),
      ],
    );
  }
}

String _formaterNombre(double v) {
  final s = v == v.roundToDouble()
      ? v.round().toString()
      : v.toStringAsFixed(2);
  return s.contains('.')
      ? s.replaceAll(RegExp(r'0+$'), '').replaceAll('.', ',')
      : s;
}

/// Bloc titré : titre facultatif puis éléments espacés de 8 dp.
class _Section extends StatelessWidget {
  const _Section({required this.titre, required this.children});
  final String? titre;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (titre != null) ...[
          Semantics(
            header: true,
            child: Text(
              titre!,
              style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 8),
        ],
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          children[i],
        ],
      ],
    );
  }
}

/// Sélecteur à segments (maquette : fond surfaceHaute, segment actif en accent).
class _Segments<T> extends StatelessWidget {
  const _Segments({
    required this.etiquetteGroupe,
    required this.valeur,
    required this.options,
    required this.onChange,
  });

  final String etiquetteGroupe;
  final T valeur;
  final List<(T, String)> options;
  final ValueChanged<T> onChange;

  @override
  Widget build(BuildContext context) {
    final duree = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Jetons.dureeCourte;
    return Semantics(
      container: true,
      label: etiquetteGroupe,
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Jetons.surfaceHaute,
          borderRadius: BorderRadius.circular(Jetons.rayonBouton),
        ),
        child: Row(
          children: [
            for (final (v, nom) in options)
              Expanded(
                child: Semantics(
                  button: true,
                  inMutuallyExclusiveGroup: true,
                  checked: v == valeur,
                  label: nom,
                  excludeSemantics: true,
                  onTap: () => onChange(v),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(Jetons.rayonChamp),
                    onTap: () => onChange(v),
                    child: AnimatedContainer(
                      duration: duree,
                      height: Jetons.cibleMin,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: v == valeur ? Jetons.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(Jetons.rayonChamp),
                      ),
                      child: Text(
                        nom,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: v == valeur ? Jetons.surAccent : Jetons.texte,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Ligne « nom − valeur + » (maquette : fond surface, boutons 44 × 48).
class _LigneNombre extends StatelessWidget {
  const _LigneNombre({
    required this.nom,
    required this.valeur,
    required this.min,
    required this.max,
    required this.onChange,
  });

  final String nom;
  final int valeur;
  final int min;
  final int max;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(
          color: Jetons.surface,
          borderRadius: BorderRadius.circular(Jetons.rayonChamp),
        ),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(nom, style: t.bodyMedium?.copyWith(fontSize: 13)),
              ),
            ),
            _BoutonPlusMoins(
              symbole: '−',
              etiquette: 'Diminuer : $nom',
              onTap: valeur > min ? () => onChange(valeur - 1) : null,
            ),
            Semantics(
              label: nom,
              value: '$valeur',
              liveRegion: true,
              excludeSemantics: true,
              child: SizedBox(
                width: 36,
                child: Text(
                  '$valeur',
                  textAlign: TextAlign.center,
                  style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            _BoutonPlusMoins(
              symbole: '+',
              etiquette: 'Augmenter : $nom',
              onTap: valeur < max ? () => onChange(valeur + 1) : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _BoutonPlusMoins extends StatelessWidget {
  const _BoutonPlusMoins({
    required this.symbole,
    required this.etiquette,
    this.onTap,
  });
  final String symbole;
  final String etiquette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: etiquette,
      excludeSemantics: true,
      onTap: onTap,
      child: SizedBox(
        width: Jetons.cibleMin,
        height: 48,
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            foregroundColor: Jetons.texte,
            disabledForegroundColor: Jetons.texteAttenue,
          ),
          child: Text(symbole, style: const TextStyle(fontSize: 20)),
        ),
      ),
    );
  }
}

/// Retour d'action : icône et texte (jamais la couleur seule), annoncé aux
/// lecteurs d'écran.
class _Retour extends StatelessWidget {
  const _Retour({required this.texte, required this.erreur});
  final String texte;
  final bool erreur;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            erreur ? Icons.error_outline : Icons.check_circle,
            size: 18,
            color: erreur ? Jetons.dangerTexte : Jetons.accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texte,
              style: t.bodyMedium?.copyWith(
                height: 19 / 14,
                color: erreur ? Jetons.dangerTexte : Jetons.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bandeau d'avertissement durable (plafond atteint, suivi indisponible).
class _Bandeau extends StatelessWidget {
  const _Bandeau({required this.texte});
  final String texte;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Jetons.rayonBouton),
          border: Border.all(color: Jetons.alerte),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              size: 20,
              color: Jetons.alerte,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                texte,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(height: 19 / 14, color: Jetons.alerte),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
