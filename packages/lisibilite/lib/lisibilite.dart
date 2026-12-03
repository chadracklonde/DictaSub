/// Lisibilité des sous-titres : alertes (EF22) et proposition de découpage
/// d'une dictée trop longue (EF25).
library;

export 'src/alertes.dart'
    show
        AlerteLisibilite,
        TypeAlerte,
        analyserLisibilite,
        compterCaracteres,
        lignesDuTexte;
export 'src/configuration.dart' show ConfigurationLisibilite;
export 'src/decoupage.dart'
    show PropositionDecoupage, SegmentPropose, proposerDecoupage;
export 'src/repartition.dart' show IntervalleSilence, StrategieRepartition;
