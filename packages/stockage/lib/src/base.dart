import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

part 'base.g.dart';

/// Projets. Aucune colonne pour une clé d'API : elle ne doit jamais être
/// stockée ici (elle vit dans le stockage sécurisé de l'appareil).
@DataClassName('LigneProjet')
class Projets extends Table {
  TextColumn get id => text()();
  TextColumn get nom => text()();
  TextColumn get langueSource => text()();
  TextColumn get langueCible => text().nullable()();

  /// Chemin de la vidéo sur l'appareil. Référencée, jamais copiée.
  TextColumn get cheminVideo => text().nullable()();

  /// Position de reprise de la lecture, en millisecondes.
  IntColumn get positionReprisMs => integer().withDefault(const Constant(0))();
  IntColumn get creeLeMs => integer()();
  IntColumn get modifieLeMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('LigneSousTitre')
class SousTitres extends Table {
  TextColumn get id => text()();
  TextColumn get projetId => text()
      .customConstraint('NOT NULL REFERENCES projets (id) ON DELETE CASCADE')();
  IntColumn get debutMs => integer()();
  IntColumn get finMs => integer()();
  TextColumn get texte => text()();

  /// Chemin du clip audio, relatif au dossier du projet (ex. `clips/abc.wav`).
  TextColumn get clipAudio => text().nullable()();
  IntColumn get modifieLeMs => integer()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
        'CHECK (debut_ms >= 0)',
        'CHECK (fin_ms >= debut_ms)',
      ];
}

/// Dictées dont le clip est sur le disque mais dont le sous-titre n'est pas
/// encore validé (transcription en cours, coupure réseau, fermeture forcée).
@DataClassName('LigneBrouillon')
class Brouillons extends Table {
  TextColumn get id => text()();
  TextColumn get projetId => text()
      .customConstraint('NOT NULL REFERENCES projets (id) ON DELETE CASCADE')();
  TextColumn get clipAudio => text()();
  IntColumn get debutMs => integer().nullable()();
  IntColumn get finMs => integer().nullable()();

  /// Texte déjà obtenu (transcription partielle), s'il y en a un.
  TextColumn get texte => text().nullable()();
  IntColumn get creeLeMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Version actuelle du schéma. À incrémenter avec une étape dans
/// [etapesMigration] à chaque changement de table.
const int versionSchema = 1;

/// `etapesMigration[n]` fait passer le schéma de la version `n + 1` à `n + 2`.
/// Vide tant que la version 1 est la seule publiée.
final List<EtapeMigration> etapesMigration = [];

typedef EtapeMigration = Future<void> Function(Migrator m, BaseDictaSub base);

@DriftDatabase(tables: [Projets, SousTitres, Brouillons])
class BaseDictaSub extends _$BaseDictaSub {
  BaseDictaSub(super.e,
      {this.versionCible = versionSchema, List<EtapeMigration>? etapes})
      : etapes = etapes ?? etapesMigration;

  /// Ouvre (ou crée) la base SQLite en mode WAL.
  factory BaseDictaSub.fichier(File fichier,
      {int versionCible = versionSchema, List<EtapeMigration>? etapes}) {
    return BaseDictaSub(
        NativeDatabase(
          fichier,
          setup: (db) {
            // WAL : une écriture validée survit à une fermeture brutale.
            db.execute('PRAGMA journal_mode = WAL;');
            // FULL : chaque transaction est synchronisée sur le disque.
            db.execute('PRAGMA synchronous = FULL;');
            db.execute('PRAGMA foreign_keys = ON;');
            db.execute('PRAGMA busy_timeout = 5000;');
          },
        ),
        versionCible: versionCible,
        etapes: etapes);
  }

  /// Version visée ; ne diffère de [versionSchema] que dans les tests.
  final int versionCible;

  /// Étapes de migration (celles de [etapesMigration] sauf dans les tests).
  final List<EtapeMigration> etapes;

  @override
  int get schemaVersion => versionCible;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, de, vers) async {
          if (de > vers) {
            throw StateError(
                'La base (version $de) est plus récente que l\'application '
                '(version $vers) : mettez l\'application à jour.');
          }
          for (var v = de; v < vers; v++) {
            final etape = v - 1 < etapes.length ? etapes[v - 1] : null;
            if (etape == null) {
              throw StateError('Migration $v -> ${v + 1} non définie.');
            }
            await etape(m, this);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON;');
        },
      );
}
