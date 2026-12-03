// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'base.dart';

// ignore_for_file: type=lint
class $ProjetsTable extends Projets with TableInfo<$ProjetsTable, LigneProjet> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProjetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nomMeta = const VerificationMeta('nom');
  @override
  late final GeneratedColumn<String> nom = GeneratedColumn<String>(
      'nom', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _langueSourceMeta =
      const VerificationMeta('langueSource');
  @override
  late final GeneratedColumn<String> langueSource = GeneratedColumn<String>(
      'langue_source', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _langueCibleMeta =
      const VerificationMeta('langueCible');
  @override
  late final GeneratedColumn<String> langueCible = GeneratedColumn<String>(
      'langue_cible', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _cheminVideoMeta =
      const VerificationMeta('cheminVideo');
  @override
  late final GeneratedColumn<String> cheminVideo = GeneratedColumn<String>(
      'chemin_video', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _positionReprisMsMeta =
      const VerificationMeta('positionReprisMs');
  @override
  late final GeneratedColumn<int> positionReprisMs = GeneratedColumn<int>(
      'position_repris_ms', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _creeLeMsMeta =
      const VerificationMeta('creeLeMs');
  @override
  late final GeneratedColumn<int> creeLeMs = GeneratedColumn<int>(
      'cree_le_ms', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _modifieLeMsMeta =
      const VerificationMeta('modifieLeMs');
  @override
  late final GeneratedColumn<int> modifieLeMs = GeneratedColumn<int>(
      'modifie_le_ms', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        nom,
        langueSource,
        langueCible,
        cheminVideo,
        positionReprisMs,
        creeLeMs,
        modifieLeMs
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'projets';
  @override
  VerificationContext validateIntegrity(Insertable<LigneProjet> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('nom')) {
      context.handle(
          _nomMeta, nom.isAcceptableOrUnknown(data['nom']!, _nomMeta));
    } else if (isInserting) {
      context.missing(_nomMeta);
    }
    if (data.containsKey('langue_source')) {
      context.handle(
          _langueSourceMeta,
          langueSource.isAcceptableOrUnknown(
              data['langue_source']!, _langueSourceMeta));
    } else if (isInserting) {
      context.missing(_langueSourceMeta);
    }
    if (data.containsKey('langue_cible')) {
      context.handle(
          _langueCibleMeta,
          langueCible.isAcceptableOrUnknown(
              data['langue_cible']!, _langueCibleMeta));
    }
    if (data.containsKey('chemin_video')) {
      context.handle(
          _cheminVideoMeta,
          cheminVideo.isAcceptableOrUnknown(
              data['chemin_video']!, _cheminVideoMeta));
    }
    if (data.containsKey('position_repris_ms')) {
      context.handle(
          _positionReprisMsMeta,
          positionReprisMs.isAcceptableOrUnknown(
              data['position_repris_ms']!, _positionReprisMsMeta));
    }
    if (data.containsKey('cree_le_ms')) {
      context.handle(_creeLeMsMeta,
          creeLeMs.isAcceptableOrUnknown(data['cree_le_ms']!, _creeLeMsMeta));
    } else if (isInserting) {
      context.missing(_creeLeMsMeta);
    }
    if (data.containsKey('modifie_le_ms')) {
      context.handle(
          _modifieLeMsMeta,
          modifieLeMs.isAcceptableOrUnknown(
              data['modifie_le_ms']!, _modifieLeMsMeta));
    } else if (isInserting) {
      context.missing(_modifieLeMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LigneProjet map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LigneProjet(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      nom: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}nom'])!,
      langueSource: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}langue_source'])!,
      langueCible: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}langue_cible']),
      cheminVideo: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}chemin_video']),
      positionReprisMs: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}position_repris_ms'])!,
      creeLeMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}cree_le_ms'])!,
      modifieLeMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}modifie_le_ms'])!,
    );
  }

  @override
  $ProjetsTable createAlias(String alias) {
    return $ProjetsTable(attachedDatabase, alias);
  }
}

class LigneProjet extends DataClass implements Insertable<LigneProjet> {
  final String id;
  final String nom;
  final String langueSource;
  final String? langueCible;

  /// Chemin de la vidéo sur l'appareil. Référencée, jamais copiée.
  final String? cheminVideo;

  /// Position de reprise de la lecture, en millisecondes.
  final int positionReprisMs;
  final int creeLeMs;
  final int modifieLeMs;
  const LigneProjet(
      {required this.id,
      required this.nom,
      required this.langueSource,
      this.langueCible,
      this.cheminVideo,
      required this.positionReprisMs,
      required this.creeLeMs,
      required this.modifieLeMs});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['nom'] = Variable<String>(nom);
    map['langue_source'] = Variable<String>(langueSource);
    if (!nullToAbsent || langueCible != null) {
      map['langue_cible'] = Variable<String>(langueCible);
    }
    if (!nullToAbsent || cheminVideo != null) {
      map['chemin_video'] = Variable<String>(cheminVideo);
    }
    map['position_repris_ms'] = Variable<int>(positionReprisMs);
    map['cree_le_ms'] = Variable<int>(creeLeMs);
    map['modifie_le_ms'] = Variable<int>(modifieLeMs);
    return map;
  }

  ProjetsCompanion toCompanion(bool nullToAbsent) {
    return ProjetsCompanion(
      id: Value(id),
      nom: Value(nom),
      langueSource: Value(langueSource),
      langueCible: langueCible == null && nullToAbsent
          ? const Value.absent()
          : Value(langueCible),
      cheminVideo: cheminVideo == null && nullToAbsent
          ? const Value.absent()
          : Value(cheminVideo),
      positionReprisMs: Value(positionReprisMs),
      creeLeMs: Value(creeLeMs),
      modifieLeMs: Value(modifieLeMs),
    );
  }

  factory LigneProjet.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LigneProjet(
      id: serializer.fromJson<String>(json['id']),
      nom: serializer.fromJson<String>(json['nom']),
      langueSource: serializer.fromJson<String>(json['langueSource']),
      langueCible: serializer.fromJson<String?>(json['langueCible']),
      cheminVideo: serializer.fromJson<String?>(json['cheminVideo']),
      positionReprisMs: serializer.fromJson<int>(json['positionReprisMs']),
      creeLeMs: serializer.fromJson<int>(json['creeLeMs']),
      modifieLeMs: serializer.fromJson<int>(json['modifieLeMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'nom': serializer.toJson<String>(nom),
      'langueSource': serializer.toJson<String>(langueSource),
      'langueCible': serializer.toJson<String?>(langueCible),
      'cheminVideo': serializer.toJson<String?>(cheminVideo),
      'positionReprisMs': serializer.toJson<int>(positionReprisMs),
      'creeLeMs': serializer.toJson<int>(creeLeMs),
      'modifieLeMs': serializer.toJson<int>(modifieLeMs),
    };
  }

  LigneProjet copyWith(
          {String? id,
          String? nom,
          String? langueSource,
          Value<String?> langueCible = const Value.absent(),
          Value<String?> cheminVideo = const Value.absent(),
          int? positionReprisMs,
          int? creeLeMs,
          int? modifieLeMs}) =>
      LigneProjet(
        id: id ?? this.id,
        nom: nom ?? this.nom,
        langueSource: langueSource ?? this.langueSource,
        langueCible: langueCible.present ? langueCible.value : this.langueCible,
        cheminVideo: cheminVideo.present ? cheminVideo.value : this.cheminVideo,
        positionReprisMs: positionReprisMs ?? this.positionReprisMs,
        creeLeMs: creeLeMs ?? this.creeLeMs,
        modifieLeMs: modifieLeMs ?? this.modifieLeMs,
      );
  LigneProjet copyWithCompanion(ProjetsCompanion data) {
    return LigneProjet(
      id: data.id.present ? data.id.value : this.id,
      nom: data.nom.present ? data.nom.value : this.nom,
      langueSource: data.langueSource.present
          ? data.langueSource.value
          : this.langueSource,
      langueCible:
          data.langueCible.present ? data.langueCible.value : this.langueCible,
      cheminVideo:
          data.cheminVideo.present ? data.cheminVideo.value : this.cheminVideo,
      positionReprisMs: data.positionReprisMs.present
          ? data.positionReprisMs.value
          : this.positionReprisMs,
      creeLeMs: data.creeLeMs.present ? data.creeLeMs.value : this.creeLeMs,
      modifieLeMs:
          data.modifieLeMs.present ? data.modifieLeMs.value : this.modifieLeMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LigneProjet(')
          ..write('id: $id, ')
          ..write('nom: $nom, ')
          ..write('langueSource: $langueSource, ')
          ..write('langueCible: $langueCible, ')
          ..write('cheminVideo: $cheminVideo, ')
          ..write('positionReprisMs: $positionReprisMs, ')
          ..write('creeLeMs: $creeLeMs, ')
          ..write('modifieLeMs: $modifieLeMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, nom, langueSource, langueCible,
      cheminVideo, positionReprisMs, creeLeMs, modifieLeMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LigneProjet &&
          other.id == this.id &&
          other.nom == this.nom &&
          other.langueSource == this.langueSource &&
          other.langueCible == this.langueCible &&
          other.cheminVideo == this.cheminVideo &&
          other.positionReprisMs == this.positionReprisMs &&
          other.creeLeMs == this.creeLeMs &&
          other.modifieLeMs == this.modifieLeMs);
}

class ProjetsCompanion extends UpdateCompanion<LigneProjet> {
  final Value<String> id;
  final Value<String> nom;
  final Value<String> langueSource;
  final Value<String?> langueCible;
  final Value<String?> cheminVideo;
  final Value<int> positionReprisMs;
  final Value<int> creeLeMs;
  final Value<int> modifieLeMs;
  final Value<int> rowid;
  const ProjetsCompanion({
    this.id = const Value.absent(),
    this.nom = const Value.absent(),
    this.langueSource = const Value.absent(),
    this.langueCible = const Value.absent(),
    this.cheminVideo = const Value.absent(),
    this.positionReprisMs = const Value.absent(),
    this.creeLeMs = const Value.absent(),
    this.modifieLeMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProjetsCompanion.insert({
    required String id,
    required String nom,
    required String langueSource,
    this.langueCible = const Value.absent(),
    this.cheminVideo = const Value.absent(),
    this.positionReprisMs = const Value.absent(),
    required int creeLeMs,
    required int modifieLeMs,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        nom = Value(nom),
        langueSource = Value(langueSource),
        creeLeMs = Value(creeLeMs),
        modifieLeMs = Value(modifieLeMs);
  static Insertable<LigneProjet> custom({
    Expression<String>? id,
    Expression<String>? nom,
    Expression<String>? langueSource,
    Expression<String>? langueCible,
    Expression<String>? cheminVideo,
    Expression<int>? positionReprisMs,
    Expression<int>? creeLeMs,
    Expression<int>? modifieLeMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nom != null) 'nom': nom,
      if (langueSource != null) 'langue_source': langueSource,
      if (langueCible != null) 'langue_cible': langueCible,
      if (cheminVideo != null) 'chemin_video': cheminVideo,
      if (positionReprisMs != null) 'position_repris_ms': positionReprisMs,
      if (creeLeMs != null) 'cree_le_ms': creeLeMs,
      if (modifieLeMs != null) 'modifie_le_ms': modifieLeMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProjetsCompanion copyWith(
      {Value<String>? id,
      Value<String>? nom,
      Value<String>? langueSource,
      Value<String?>? langueCible,
      Value<String?>? cheminVideo,
      Value<int>? positionReprisMs,
      Value<int>? creeLeMs,
      Value<int>? modifieLeMs,
      Value<int>? rowid}) {
    return ProjetsCompanion(
      id: id ?? this.id,
      nom: nom ?? this.nom,
      langueSource: langueSource ?? this.langueSource,
      langueCible: langueCible ?? this.langueCible,
      cheminVideo: cheminVideo ?? this.cheminVideo,
      positionReprisMs: positionReprisMs ?? this.positionReprisMs,
      creeLeMs: creeLeMs ?? this.creeLeMs,
      modifieLeMs: modifieLeMs ?? this.modifieLeMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (nom.present) {
      map['nom'] = Variable<String>(nom.value);
    }
    if (langueSource.present) {
      map['langue_source'] = Variable<String>(langueSource.value);
    }
    if (langueCible.present) {
      map['langue_cible'] = Variable<String>(langueCible.value);
    }
    if (cheminVideo.present) {
      map['chemin_video'] = Variable<String>(cheminVideo.value);
    }
    if (positionReprisMs.present) {
      map['position_repris_ms'] = Variable<int>(positionReprisMs.value);
    }
    if (creeLeMs.present) {
      map['cree_le_ms'] = Variable<int>(creeLeMs.value);
    }
    if (modifieLeMs.present) {
      map['modifie_le_ms'] = Variable<int>(modifieLeMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProjetsCompanion(')
          ..write('id: $id, ')
          ..write('nom: $nom, ')
          ..write('langueSource: $langueSource, ')
          ..write('langueCible: $langueCible, ')
          ..write('cheminVideo: $cheminVideo, ')
          ..write('positionReprisMs: $positionReprisMs, ')
          ..write('creeLeMs: $creeLeMs, ')
          ..write('modifieLeMs: $modifieLeMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SousTitresTable extends SousTitres
    with TableInfo<$SousTitresTable, LigneSousTitre> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SousTitresTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _projetIdMeta =
      const VerificationMeta('projetId');
  @override
  late final GeneratedColumn<String> projetId = GeneratedColumn<String>(
      'projet_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      $customConstraints: 'NOT NULL REFERENCES projets (id) ON DELETE CASCADE');
  static const VerificationMeta _debutMsMeta =
      const VerificationMeta('debutMs');
  @override
  late final GeneratedColumn<int> debutMs = GeneratedColumn<int>(
      'debut_ms', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _finMsMeta = const VerificationMeta('finMs');
  @override
  late final GeneratedColumn<int> finMs = GeneratedColumn<int>(
      'fin_ms', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _texteMeta = const VerificationMeta('texte');
  @override
  late final GeneratedColumn<String> texte = GeneratedColumn<String>(
      'texte', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _clipAudioMeta =
      const VerificationMeta('clipAudio');
  @override
  late final GeneratedColumn<String> clipAudio = GeneratedColumn<String>(
      'clip_audio', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _modifieLeMsMeta =
      const VerificationMeta('modifieLeMs');
  @override
  late final GeneratedColumn<int> modifieLeMs = GeneratedColumn<int>(
      'modifie_le_ms', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, projetId, debutMs, finMs, texte, clipAudio, modifieLeMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sous_titres';
  @override
  VerificationContext validateIntegrity(Insertable<LigneSousTitre> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('projet_id')) {
      context.handle(_projetIdMeta,
          projetId.isAcceptableOrUnknown(data['projet_id']!, _projetIdMeta));
    } else if (isInserting) {
      context.missing(_projetIdMeta);
    }
    if (data.containsKey('debut_ms')) {
      context.handle(_debutMsMeta,
          debutMs.isAcceptableOrUnknown(data['debut_ms']!, _debutMsMeta));
    } else if (isInserting) {
      context.missing(_debutMsMeta);
    }
    if (data.containsKey('fin_ms')) {
      context.handle(
          _finMsMeta, finMs.isAcceptableOrUnknown(data['fin_ms']!, _finMsMeta));
    } else if (isInserting) {
      context.missing(_finMsMeta);
    }
    if (data.containsKey('texte')) {
      context.handle(
          _texteMeta, texte.isAcceptableOrUnknown(data['texte']!, _texteMeta));
    } else if (isInserting) {
      context.missing(_texteMeta);
    }
    if (data.containsKey('clip_audio')) {
      context.handle(_clipAudioMeta,
          clipAudio.isAcceptableOrUnknown(data['clip_audio']!, _clipAudioMeta));
    }
    if (data.containsKey('modifie_le_ms')) {
      context.handle(
          _modifieLeMsMeta,
          modifieLeMs.isAcceptableOrUnknown(
              data['modifie_le_ms']!, _modifieLeMsMeta));
    } else if (isInserting) {
      context.missing(_modifieLeMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LigneSousTitre map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LigneSousTitre(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      projetId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}projet_id'])!,
      debutMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}debut_ms'])!,
      finMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}fin_ms'])!,
      texte: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}texte'])!,
      clipAudio: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}clip_audio']),
      modifieLeMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}modifie_le_ms'])!,
    );
  }

  @override
  $SousTitresTable createAlias(String alias) {
    return $SousTitresTable(attachedDatabase, alias);
  }
}

class LigneSousTitre extends DataClass implements Insertable<LigneSousTitre> {
  final String id;
  final String projetId;
  final int debutMs;
  final int finMs;
  final String texte;

  /// Chemin du clip audio, relatif au dossier du projet (ex. `clips/abc.wav`).
  final String? clipAudio;
  final int modifieLeMs;
  const LigneSousTitre(
      {required this.id,
      required this.projetId,
      required this.debutMs,
      required this.finMs,
      required this.texte,
      this.clipAudio,
      required this.modifieLeMs});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['projet_id'] = Variable<String>(projetId);
    map['debut_ms'] = Variable<int>(debutMs);
    map['fin_ms'] = Variable<int>(finMs);
    map['texte'] = Variable<String>(texte);
    if (!nullToAbsent || clipAudio != null) {
      map['clip_audio'] = Variable<String>(clipAudio);
    }
    map['modifie_le_ms'] = Variable<int>(modifieLeMs);
    return map;
  }

  SousTitresCompanion toCompanion(bool nullToAbsent) {
    return SousTitresCompanion(
      id: Value(id),
      projetId: Value(projetId),
      debutMs: Value(debutMs),
      finMs: Value(finMs),
      texte: Value(texte),
      clipAudio: clipAudio == null && nullToAbsent
          ? const Value.absent()
          : Value(clipAudio),
      modifieLeMs: Value(modifieLeMs),
    );
  }

  factory LigneSousTitre.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LigneSousTitre(
      id: serializer.fromJson<String>(json['id']),
      projetId: serializer.fromJson<String>(json['projetId']),
      debutMs: serializer.fromJson<int>(json['debutMs']),
      finMs: serializer.fromJson<int>(json['finMs']),
      texte: serializer.fromJson<String>(json['texte']),
      clipAudio: serializer.fromJson<String?>(json['clipAudio']),
      modifieLeMs: serializer.fromJson<int>(json['modifieLeMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'projetId': serializer.toJson<String>(projetId),
      'debutMs': serializer.toJson<int>(debutMs),
      'finMs': serializer.toJson<int>(finMs),
      'texte': serializer.toJson<String>(texte),
      'clipAudio': serializer.toJson<String?>(clipAudio),
      'modifieLeMs': serializer.toJson<int>(modifieLeMs),
    };
  }

  LigneSousTitre copyWith(
          {String? id,
          String? projetId,
          int? debutMs,
          int? finMs,
          String? texte,
          Value<String?> clipAudio = const Value.absent(),
          int? modifieLeMs}) =>
      LigneSousTitre(
        id: id ?? this.id,
        projetId: projetId ?? this.projetId,
        debutMs: debutMs ?? this.debutMs,
        finMs: finMs ?? this.finMs,
        texte: texte ?? this.texte,
        clipAudio: clipAudio.present ? clipAudio.value : this.clipAudio,
        modifieLeMs: modifieLeMs ?? this.modifieLeMs,
      );
  LigneSousTitre copyWithCompanion(SousTitresCompanion data) {
    return LigneSousTitre(
      id: data.id.present ? data.id.value : this.id,
      projetId: data.projetId.present ? data.projetId.value : this.projetId,
      debutMs: data.debutMs.present ? data.debutMs.value : this.debutMs,
      finMs: data.finMs.present ? data.finMs.value : this.finMs,
      texte: data.texte.present ? data.texte.value : this.texte,
      clipAudio: data.clipAudio.present ? data.clipAudio.value : this.clipAudio,
      modifieLeMs:
          data.modifieLeMs.present ? data.modifieLeMs.value : this.modifieLeMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LigneSousTitre(')
          ..write('id: $id, ')
          ..write('projetId: $projetId, ')
          ..write('debutMs: $debutMs, ')
          ..write('finMs: $finMs, ')
          ..write('texte: $texte, ')
          ..write('clipAudio: $clipAudio, ')
          ..write('modifieLeMs: $modifieLeMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, projetId, debutMs, finMs, texte, clipAudio, modifieLeMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LigneSousTitre &&
          other.id == this.id &&
          other.projetId == this.projetId &&
          other.debutMs == this.debutMs &&
          other.finMs == this.finMs &&
          other.texte == this.texte &&
          other.clipAudio == this.clipAudio &&
          other.modifieLeMs == this.modifieLeMs);
}

class SousTitresCompanion extends UpdateCompanion<LigneSousTitre> {
  final Value<String> id;
  final Value<String> projetId;
  final Value<int> debutMs;
  final Value<int> finMs;
  final Value<String> texte;
  final Value<String?> clipAudio;
  final Value<int> modifieLeMs;
  final Value<int> rowid;
  const SousTitresCompanion({
    this.id = const Value.absent(),
    this.projetId = const Value.absent(),
    this.debutMs = const Value.absent(),
    this.finMs = const Value.absent(),
    this.texte = const Value.absent(),
    this.clipAudio = const Value.absent(),
    this.modifieLeMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SousTitresCompanion.insert({
    required String id,
    required String projetId,
    required int debutMs,
    required int finMs,
    required String texte,
    this.clipAudio = const Value.absent(),
    required int modifieLeMs,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        projetId = Value(projetId),
        debutMs = Value(debutMs),
        finMs = Value(finMs),
        texte = Value(texte),
        modifieLeMs = Value(modifieLeMs);
  static Insertable<LigneSousTitre> custom({
    Expression<String>? id,
    Expression<String>? projetId,
    Expression<int>? debutMs,
    Expression<int>? finMs,
    Expression<String>? texte,
    Expression<String>? clipAudio,
    Expression<int>? modifieLeMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (projetId != null) 'projet_id': projetId,
      if (debutMs != null) 'debut_ms': debutMs,
      if (finMs != null) 'fin_ms': finMs,
      if (texte != null) 'texte': texte,
      if (clipAudio != null) 'clip_audio': clipAudio,
      if (modifieLeMs != null) 'modifie_le_ms': modifieLeMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SousTitresCompanion copyWith(
      {Value<String>? id,
      Value<String>? projetId,
      Value<int>? debutMs,
      Value<int>? finMs,
      Value<String>? texte,
      Value<String?>? clipAudio,
      Value<int>? modifieLeMs,
      Value<int>? rowid}) {
    return SousTitresCompanion(
      id: id ?? this.id,
      projetId: projetId ?? this.projetId,
      debutMs: debutMs ?? this.debutMs,
      finMs: finMs ?? this.finMs,
      texte: texte ?? this.texte,
      clipAudio: clipAudio ?? this.clipAudio,
      modifieLeMs: modifieLeMs ?? this.modifieLeMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (projetId.present) {
      map['projet_id'] = Variable<String>(projetId.value);
    }
    if (debutMs.present) {
      map['debut_ms'] = Variable<int>(debutMs.value);
    }
    if (finMs.present) {
      map['fin_ms'] = Variable<int>(finMs.value);
    }
    if (texte.present) {
      map['texte'] = Variable<String>(texte.value);
    }
    if (clipAudio.present) {
      map['clip_audio'] = Variable<String>(clipAudio.value);
    }
    if (modifieLeMs.present) {
      map['modifie_le_ms'] = Variable<int>(modifieLeMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SousTitresCompanion(')
          ..write('id: $id, ')
          ..write('projetId: $projetId, ')
          ..write('debutMs: $debutMs, ')
          ..write('finMs: $finMs, ')
          ..write('texte: $texte, ')
          ..write('clipAudio: $clipAudio, ')
          ..write('modifieLeMs: $modifieLeMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BrouillonsTable extends Brouillons
    with TableInfo<$BrouillonsTable, LigneBrouillon> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BrouillonsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _projetIdMeta =
      const VerificationMeta('projetId');
  @override
  late final GeneratedColumn<String> projetId = GeneratedColumn<String>(
      'projet_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      $customConstraints: 'NOT NULL REFERENCES projets (id) ON DELETE CASCADE');
  static const VerificationMeta _clipAudioMeta =
      const VerificationMeta('clipAudio');
  @override
  late final GeneratedColumn<String> clipAudio = GeneratedColumn<String>(
      'clip_audio', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _debutMsMeta =
      const VerificationMeta('debutMs');
  @override
  late final GeneratedColumn<int> debutMs = GeneratedColumn<int>(
      'debut_ms', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _finMsMeta = const VerificationMeta('finMs');
  @override
  late final GeneratedColumn<int> finMs = GeneratedColumn<int>(
      'fin_ms', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _texteMeta = const VerificationMeta('texte');
  @override
  late final GeneratedColumn<String> texte = GeneratedColumn<String>(
      'texte', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _creeLeMsMeta =
      const VerificationMeta('creeLeMs');
  @override
  late final GeneratedColumn<int> creeLeMs = GeneratedColumn<int>(
      'cree_le_ms', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, projetId, clipAudio, debutMs, finMs, texte, creeLeMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'brouillons';
  @override
  VerificationContext validateIntegrity(Insertable<LigneBrouillon> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('projet_id')) {
      context.handle(_projetIdMeta,
          projetId.isAcceptableOrUnknown(data['projet_id']!, _projetIdMeta));
    } else if (isInserting) {
      context.missing(_projetIdMeta);
    }
    if (data.containsKey('clip_audio')) {
      context.handle(_clipAudioMeta,
          clipAudio.isAcceptableOrUnknown(data['clip_audio']!, _clipAudioMeta));
    } else if (isInserting) {
      context.missing(_clipAudioMeta);
    }
    if (data.containsKey('debut_ms')) {
      context.handle(_debutMsMeta,
          debutMs.isAcceptableOrUnknown(data['debut_ms']!, _debutMsMeta));
    }
    if (data.containsKey('fin_ms')) {
      context.handle(
          _finMsMeta, finMs.isAcceptableOrUnknown(data['fin_ms']!, _finMsMeta));
    }
    if (data.containsKey('texte')) {
      context.handle(
          _texteMeta, texte.isAcceptableOrUnknown(data['texte']!, _texteMeta));
    }
    if (data.containsKey('cree_le_ms')) {
      context.handle(_creeLeMsMeta,
          creeLeMs.isAcceptableOrUnknown(data['cree_le_ms']!, _creeLeMsMeta));
    } else if (isInserting) {
      context.missing(_creeLeMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LigneBrouillon map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LigneBrouillon(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      projetId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}projet_id'])!,
      clipAudio: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}clip_audio'])!,
      debutMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}debut_ms']),
      finMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}fin_ms']),
      texte: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}texte']),
      creeLeMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}cree_le_ms'])!,
    );
  }

  @override
  $BrouillonsTable createAlias(String alias) {
    return $BrouillonsTable(attachedDatabase, alias);
  }
}

class LigneBrouillon extends DataClass implements Insertable<LigneBrouillon> {
  final String id;
  final String projetId;
  final String clipAudio;
  final int? debutMs;
  final int? finMs;

  /// Texte déjà obtenu (transcription partielle), s'il y en a un.
  final String? texte;
  final int creeLeMs;
  const LigneBrouillon(
      {required this.id,
      required this.projetId,
      required this.clipAudio,
      this.debutMs,
      this.finMs,
      this.texte,
      required this.creeLeMs});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['projet_id'] = Variable<String>(projetId);
    map['clip_audio'] = Variable<String>(clipAudio);
    if (!nullToAbsent || debutMs != null) {
      map['debut_ms'] = Variable<int>(debutMs);
    }
    if (!nullToAbsent || finMs != null) {
      map['fin_ms'] = Variable<int>(finMs);
    }
    if (!nullToAbsent || texte != null) {
      map['texte'] = Variable<String>(texte);
    }
    map['cree_le_ms'] = Variable<int>(creeLeMs);
    return map;
  }

  BrouillonsCompanion toCompanion(bool nullToAbsent) {
    return BrouillonsCompanion(
      id: Value(id),
      projetId: Value(projetId),
      clipAudio: Value(clipAudio),
      debutMs: debutMs == null && nullToAbsent
          ? const Value.absent()
          : Value(debutMs),
      finMs:
          finMs == null && nullToAbsent ? const Value.absent() : Value(finMs),
      texte:
          texte == null && nullToAbsent ? const Value.absent() : Value(texte),
      creeLeMs: Value(creeLeMs),
    );
  }

  factory LigneBrouillon.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LigneBrouillon(
      id: serializer.fromJson<String>(json['id']),
      projetId: serializer.fromJson<String>(json['projetId']),
      clipAudio: serializer.fromJson<String>(json['clipAudio']),
      debutMs: serializer.fromJson<int?>(json['debutMs']),
      finMs: serializer.fromJson<int?>(json['finMs']),
      texte: serializer.fromJson<String?>(json['texte']),
      creeLeMs: serializer.fromJson<int>(json['creeLeMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'projetId': serializer.toJson<String>(projetId),
      'clipAudio': serializer.toJson<String>(clipAudio),
      'debutMs': serializer.toJson<int?>(debutMs),
      'finMs': serializer.toJson<int?>(finMs),
      'texte': serializer.toJson<String?>(texte),
      'creeLeMs': serializer.toJson<int>(creeLeMs),
    };
  }

  LigneBrouillon copyWith(
          {String? id,
          String? projetId,
          String? clipAudio,
          Value<int?> debutMs = const Value.absent(),
          Value<int?> finMs = const Value.absent(),
          Value<String?> texte = const Value.absent(),
          int? creeLeMs}) =>
      LigneBrouillon(
        id: id ?? this.id,
        projetId: projetId ?? this.projetId,
        clipAudio: clipAudio ?? this.clipAudio,
        debutMs: debutMs.present ? debutMs.value : this.debutMs,
        finMs: finMs.present ? finMs.value : this.finMs,
        texte: texte.present ? texte.value : this.texte,
        creeLeMs: creeLeMs ?? this.creeLeMs,
      );
  LigneBrouillon copyWithCompanion(BrouillonsCompanion data) {
    return LigneBrouillon(
      id: data.id.present ? data.id.value : this.id,
      projetId: data.projetId.present ? data.projetId.value : this.projetId,
      clipAudio: data.clipAudio.present ? data.clipAudio.value : this.clipAudio,
      debutMs: data.debutMs.present ? data.debutMs.value : this.debutMs,
      finMs: data.finMs.present ? data.finMs.value : this.finMs,
      texte: data.texte.present ? data.texte.value : this.texte,
      creeLeMs: data.creeLeMs.present ? data.creeLeMs.value : this.creeLeMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LigneBrouillon(')
          ..write('id: $id, ')
          ..write('projetId: $projetId, ')
          ..write('clipAudio: $clipAudio, ')
          ..write('debutMs: $debutMs, ')
          ..write('finMs: $finMs, ')
          ..write('texte: $texte, ')
          ..write('creeLeMs: $creeLeMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, projetId, clipAudio, debutMs, finMs, texte, creeLeMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LigneBrouillon &&
          other.id == this.id &&
          other.projetId == this.projetId &&
          other.clipAudio == this.clipAudio &&
          other.debutMs == this.debutMs &&
          other.finMs == this.finMs &&
          other.texte == this.texte &&
          other.creeLeMs == this.creeLeMs);
}

class BrouillonsCompanion extends UpdateCompanion<LigneBrouillon> {
  final Value<String> id;
  final Value<String> projetId;
  final Value<String> clipAudio;
  final Value<int?> debutMs;
  final Value<int?> finMs;
  final Value<String?> texte;
  final Value<int> creeLeMs;
  final Value<int> rowid;
  const BrouillonsCompanion({
    this.id = const Value.absent(),
    this.projetId = const Value.absent(),
    this.clipAudio = const Value.absent(),
    this.debutMs = const Value.absent(),
    this.finMs = const Value.absent(),
    this.texte = const Value.absent(),
    this.creeLeMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BrouillonsCompanion.insert({
    required String id,
    required String projetId,
    required String clipAudio,
    this.debutMs = const Value.absent(),
    this.finMs = const Value.absent(),
    this.texte = const Value.absent(),
    required int creeLeMs,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        projetId = Value(projetId),
        clipAudio = Value(clipAudio),
        creeLeMs = Value(creeLeMs);
  static Insertable<LigneBrouillon> custom({
    Expression<String>? id,
    Expression<String>? projetId,
    Expression<String>? clipAudio,
    Expression<int>? debutMs,
    Expression<int>? finMs,
    Expression<String>? texte,
    Expression<int>? creeLeMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (projetId != null) 'projet_id': projetId,
      if (clipAudio != null) 'clip_audio': clipAudio,
      if (debutMs != null) 'debut_ms': debutMs,
      if (finMs != null) 'fin_ms': finMs,
      if (texte != null) 'texte': texte,
      if (creeLeMs != null) 'cree_le_ms': creeLeMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BrouillonsCompanion copyWith(
      {Value<String>? id,
      Value<String>? projetId,
      Value<String>? clipAudio,
      Value<int?>? debutMs,
      Value<int?>? finMs,
      Value<String?>? texte,
      Value<int>? creeLeMs,
      Value<int>? rowid}) {
    return BrouillonsCompanion(
      id: id ?? this.id,
      projetId: projetId ?? this.projetId,
      clipAudio: clipAudio ?? this.clipAudio,
      debutMs: debutMs ?? this.debutMs,
      finMs: finMs ?? this.finMs,
      texte: texte ?? this.texte,
      creeLeMs: creeLeMs ?? this.creeLeMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (projetId.present) {
      map['projet_id'] = Variable<String>(projetId.value);
    }
    if (clipAudio.present) {
      map['clip_audio'] = Variable<String>(clipAudio.value);
    }
    if (debutMs.present) {
      map['debut_ms'] = Variable<int>(debutMs.value);
    }
    if (finMs.present) {
      map['fin_ms'] = Variable<int>(finMs.value);
    }
    if (texte.present) {
      map['texte'] = Variable<String>(texte.value);
    }
    if (creeLeMs.present) {
      map['cree_le_ms'] = Variable<int>(creeLeMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BrouillonsCompanion(')
          ..write('id: $id, ')
          ..write('projetId: $projetId, ')
          ..write('clipAudio: $clipAudio, ')
          ..write('debutMs: $debutMs, ')
          ..write('finMs: $finMs, ')
          ..write('texte: $texte, ')
          ..write('creeLeMs: $creeLeMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$BaseDictaSub extends GeneratedDatabase {
  _$BaseDictaSub(QueryExecutor e) : super(e);
  $BaseDictaSubManager get managers => $BaseDictaSubManager(this);
  late final $ProjetsTable projets = $ProjetsTable(this);
  late final $SousTitresTable sousTitres = $SousTitresTable(this);
  late final $BrouillonsTable brouillons = $BrouillonsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities =>
      [projets, sousTitres, brouillons];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules(
        [
          WritePropagation(
            on: TableUpdateQuery.onTableName('projets',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('sous_titres', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('projets',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('brouillons', kind: UpdateKind.delete),
            ],
          ),
        ],
      );
}

typedef $$ProjetsTableCreateCompanionBuilder = ProjetsCompanion Function({
  required String id,
  required String nom,
  required String langueSource,
  Value<String?> langueCible,
  Value<String?> cheminVideo,
  Value<int> positionReprisMs,
  required int creeLeMs,
  required int modifieLeMs,
  Value<int> rowid,
});
typedef $$ProjetsTableUpdateCompanionBuilder = ProjetsCompanion Function({
  Value<String> id,
  Value<String> nom,
  Value<String> langueSource,
  Value<String?> langueCible,
  Value<String?> cheminVideo,
  Value<int> positionReprisMs,
  Value<int> creeLeMs,
  Value<int> modifieLeMs,
  Value<int> rowid,
});

final class $$ProjetsTableReferences
    extends BaseReferences<_$BaseDictaSub, $ProjetsTable, LigneProjet> {
  $$ProjetsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$SousTitresTable, List<LigneSousTitre>>
      _sousTitresRefsTable(_$BaseDictaSub db) =>
          MultiTypedResultKey.fromTable(db.sousTitres,
              aliasName:
                  $_aliasNameGenerator(db.projets.id, db.sousTitres.projetId));

  $$SousTitresTableProcessedTableManager get sousTitresRefs {
    final manager = $$SousTitresTableTableManager($_db, $_db.sousTitres)
        .filter((f) => f.projetId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_sousTitresRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$BrouillonsTable, List<LigneBrouillon>>
      _brouillonsRefsTable(_$BaseDictaSub db) =>
          MultiTypedResultKey.fromTable(db.brouillons,
              aliasName:
                  $_aliasNameGenerator(db.projets.id, db.brouillons.projetId));

  $$BrouillonsTableProcessedTableManager get brouillonsRefs {
    final manager = $$BrouillonsTableTableManager($_db, $_db.brouillons)
        .filter((f) => f.projetId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_brouillonsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$ProjetsTableFilterComposer
    extends Composer<_$BaseDictaSub, $ProjetsTable> {
  $$ProjetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get nom => $composableBuilder(
      column: $table.nom, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get langueSource => $composableBuilder(
      column: $table.langueSource, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get langueCible => $composableBuilder(
      column: $table.langueCible, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get cheminVideo => $composableBuilder(
      column: $table.cheminVideo, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get positionReprisMs => $composableBuilder(
      column: $table.positionReprisMs,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get creeLeMs => $composableBuilder(
      column: $table.creeLeMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get modifieLeMs => $composableBuilder(
      column: $table.modifieLeMs, builder: (column) => ColumnFilters(column));

  Expression<bool> sousTitresRefs(
      Expression<bool> Function($$SousTitresTableFilterComposer f) f) {
    final $$SousTitresTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.sousTitres,
        getReferencedColumn: (t) => t.projetId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SousTitresTableFilterComposer(
              $db: $db,
              $table: $db.sousTitres,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> brouillonsRefs(
      Expression<bool> Function($$BrouillonsTableFilterComposer f) f) {
    final $$BrouillonsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.brouillons,
        getReferencedColumn: (t) => t.projetId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BrouillonsTableFilterComposer(
              $db: $db,
              $table: $db.brouillons,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$ProjetsTableOrderingComposer
    extends Composer<_$BaseDictaSub, $ProjetsTable> {
  $$ProjetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get nom => $composableBuilder(
      column: $table.nom, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get langueSource => $composableBuilder(
      column: $table.langueSource,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get langueCible => $composableBuilder(
      column: $table.langueCible, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get cheminVideo => $composableBuilder(
      column: $table.cheminVideo, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get positionReprisMs => $composableBuilder(
      column: $table.positionReprisMs,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get creeLeMs => $composableBuilder(
      column: $table.creeLeMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get modifieLeMs => $composableBuilder(
      column: $table.modifieLeMs, builder: (column) => ColumnOrderings(column));
}

class $$ProjetsTableAnnotationComposer
    extends Composer<_$BaseDictaSub, $ProjetsTable> {
  $$ProjetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nom =>
      $composableBuilder(column: $table.nom, builder: (column) => column);

  GeneratedColumn<String> get langueSource => $composableBuilder(
      column: $table.langueSource, builder: (column) => column);

  GeneratedColumn<String> get langueCible => $composableBuilder(
      column: $table.langueCible, builder: (column) => column);

  GeneratedColumn<String> get cheminVideo => $composableBuilder(
      column: $table.cheminVideo, builder: (column) => column);

  GeneratedColumn<int> get positionReprisMs => $composableBuilder(
      column: $table.positionReprisMs, builder: (column) => column);

  GeneratedColumn<int> get creeLeMs =>
      $composableBuilder(column: $table.creeLeMs, builder: (column) => column);

  GeneratedColumn<int> get modifieLeMs => $composableBuilder(
      column: $table.modifieLeMs, builder: (column) => column);

  Expression<T> sousTitresRefs<T extends Object>(
      Expression<T> Function($$SousTitresTableAnnotationComposer a) f) {
    final $$SousTitresTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.sousTitres,
        getReferencedColumn: (t) => t.projetId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SousTitresTableAnnotationComposer(
              $db: $db,
              $table: $db.sousTitres,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> brouillonsRefs<T extends Object>(
      Expression<T> Function($$BrouillonsTableAnnotationComposer a) f) {
    final $$BrouillonsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.brouillons,
        getReferencedColumn: (t) => t.projetId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BrouillonsTableAnnotationComposer(
              $db: $db,
              $table: $db.brouillons,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$ProjetsTableTableManager extends RootTableManager<
    _$BaseDictaSub,
    $ProjetsTable,
    LigneProjet,
    $$ProjetsTableFilterComposer,
    $$ProjetsTableOrderingComposer,
    $$ProjetsTableAnnotationComposer,
    $$ProjetsTableCreateCompanionBuilder,
    $$ProjetsTableUpdateCompanionBuilder,
    (LigneProjet, $$ProjetsTableReferences),
    LigneProjet,
    PrefetchHooks Function({bool sousTitresRefs, bool brouillonsRefs})> {
  $$ProjetsTableTableManager(_$BaseDictaSub db, $ProjetsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProjetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProjetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProjetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> nom = const Value.absent(),
            Value<String> langueSource = const Value.absent(),
            Value<String?> langueCible = const Value.absent(),
            Value<String?> cheminVideo = const Value.absent(),
            Value<int> positionReprisMs = const Value.absent(),
            Value<int> creeLeMs = const Value.absent(),
            Value<int> modifieLeMs = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ProjetsCompanion(
            id: id,
            nom: nom,
            langueSource: langueSource,
            langueCible: langueCible,
            cheminVideo: cheminVideo,
            positionReprisMs: positionReprisMs,
            creeLeMs: creeLeMs,
            modifieLeMs: modifieLeMs,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String nom,
            required String langueSource,
            Value<String?> langueCible = const Value.absent(),
            Value<String?> cheminVideo = const Value.absent(),
            Value<int> positionReprisMs = const Value.absent(),
            required int creeLeMs,
            required int modifieLeMs,
            Value<int> rowid = const Value.absent(),
          }) =>
              ProjetsCompanion.insert(
            id: id,
            nom: nom,
            langueSource: langueSource,
            langueCible: langueCible,
            cheminVideo: cheminVideo,
            positionReprisMs: positionReprisMs,
            creeLeMs: creeLeMs,
            modifieLeMs: modifieLeMs,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$ProjetsTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: (
              {sousTitresRefs = false, brouillonsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (sousTitresRefs) db.sousTitres,
                if (brouillonsRefs) db.brouillons
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (sousTitresRefs)
                    await $_getPrefetchedData<LigneProjet, $ProjetsTable,
                            LigneSousTitre>(
                        currentTable: table,
                        referencedTable:
                            $$ProjetsTableReferences._sousTitresRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$ProjetsTableReferences(db, table, p0)
                                .sousTitresRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.projetId == item.id),
                        typedResults: items),
                  if (brouillonsRefs)
                    await $_getPrefetchedData<LigneProjet, $ProjetsTable,
                            LigneBrouillon>(
                        currentTable: table,
                        referencedTable:
                            $$ProjetsTableReferences._brouillonsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$ProjetsTableReferences(db, table, p0)
                                .brouillonsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.projetId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$ProjetsTableProcessedTableManager = ProcessedTableManager<
    _$BaseDictaSub,
    $ProjetsTable,
    LigneProjet,
    $$ProjetsTableFilterComposer,
    $$ProjetsTableOrderingComposer,
    $$ProjetsTableAnnotationComposer,
    $$ProjetsTableCreateCompanionBuilder,
    $$ProjetsTableUpdateCompanionBuilder,
    (LigneProjet, $$ProjetsTableReferences),
    LigneProjet,
    PrefetchHooks Function({bool sousTitresRefs, bool brouillonsRefs})>;
typedef $$SousTitresTableCreateCompanionBuilder = SousTitresCompanion Function({
  required String id,
  required String projetId,
  required int debutMs,
  required int finMs,
  required String texte,
  Value<String?> clipAudio,
  required int modifieLeMs,
  Value<int> rowid,
});
typedef $$SousTitresTableUpdateCompanionBuilder = SousTitresCompanion Function({
  Value<String> id,
  Value<String> projetId,
  Value<int> debutMs,
  Value<int> finMs,
  Value<String> texte,
  Value<String?> clipAudio,
  Value<int> modifieLeMs,
  Value<int> rowid,
});

final class $$SousTitresTableReferences
    extends BaseReferences<_$BaseDictaSub, $SousTitresTable, LigneSousTitre> {
  $$SousTitresTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ProjetsTable _projetIdTable(_$BaseDictaSub db) => db.projets
      .createAlias($_aliasNameGenerator(db.sousTitres.projetId, db.projets.id));

  $$ProjetsTableProcessedTableManager get projetId {
    final $_column = $_itemColumn<String>('projet_id')!;

    final manager = $$ProjetsTableTableManager($_db, $_db.projets)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_projetIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$SousTitresTableFilterComposer
    extends Composer<_$BaseDictaSub, $SousTitresTable> {
  $$SousTitresTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get debutMs => $composableBuilder(
      column: $table.debutMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get finMs => $composableBuilder(
      column: $table.finMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get texte => $composableBuilder(
      column: $table.texte, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clipAudio => $composableBuilder(
      column: $table.clipAudio, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get modifieLeMs => $composableBuilder(
      column: $table.modifieLeMs, builder: (column) => ColumnFilters(column));

  $$ProjetsTableFilterComposer get projetId {
    final $$ProjetsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.projetId,
        referencedTable: $db.projets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ProjetsTableFilterComposer(
              $db: $db,
              $table: $db.projets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SousTitresTableOrderingComposer
    extends Composer<_$BaseDictaSub, $SousTitresTable> {
  $$SousTitresTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get debutMs => $composableBuilder(
      column: $table.debutMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get finMs => $composableBuilder(
      column: $table.finMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get texte => $composableBuilder(
      column: $table.texte, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clipAudio => $composableBuilder(
      column: $table.clipAudio, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get modifieLeMs => $composableBuilder(
      column: $table.modifieLeMs, builder: (column) => ColumnOrderings(column));

  $$ProjetsTableOrderingComposer get projetId {
    final $$ProjetsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.projetId,
        referencedTable: $db.projets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ProjetsTableOrderingComposer(
              $db: $db,
              $table: $db.projets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SousTitresTableAnnotationComposer
    extends Composer<_$BaseDictaSub, $SousTitresTable> {
  $$SousTitresTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get debutMs =>
      $composableBuilder(column: $table.debutMs, builder: (column) => column);

  GeneratedColumn<int> get finMs =>
      $composableBuilder(column: $table.finMs, builder: (column) => column);

  GeneratedColumn<String> get texte =>
      $composableBuilder(column: $table.texte, builder: (column) => column);

  GeneratedColumn<String> get clipAudio =>
      $composableBuilder(column: $table.clipAudio, builder: (column) => column);

  GeneratedColumn<int> get modifieLeMs => $composableBuilder(
      column: $table.modifieLeMs, builder: (column) => column);

  $$ProjetsTableAnnotationComposer get projetId {
    final $$ProjetsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.projetId,
        referencedTable: $db.projets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ProjetsTableAnnotationComposer(
              $db: $db,
              $table: $db.projets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SousTitresTableTableManager extends RootTableManager<
    _$BaseDictaSub,
    $SousTitresTable,
    LigneSousTitre,
    $$SousTitresTableFilterComposer,
    $$SousTitresTableOrderingComposer,
    $$SousTitresTableAnnotationComposer,
    $$SousTitresTableCreateCompanionBuilder,
    $$SousTitresTableUpdateCompanionBuilder,
    (LigneSousTitre, $$SousTitresTableReferences),
    LigneSousTitre,
    PrefetchHooks Function({bool projetId})> {
  $$SousTitresTableTableManager(_$BaseDictaSub db, $SousTitresTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SousTitresTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SousTitresTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SousTitresTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> projetId = const Value.absent(),
            Value<int> debutMs = const Value.absent(),
            Value<int> finMs = const Value.absent(),
            Value<String> texte = const Value.absent(),
            Value<String?> clipAudio = const Value.absent(),
            Value<int> modifieLeMs = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SousTitresCompanion(
            id: id,
            projetId: projetId,
            debutMs: debutMs,
            finMs: finMs,
            texte: texte,
            clipAudio: clipAudio,
            modifieLeMs: modifieLeMs,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String projetId,
            required int debutMs,
            required int finMs,
            required String texte,
            Value<String?> clipAudio = const Value.absent(),
            required int modifieLeMs,
            Value<int> rowid = const Value.absent(),
          }) =>
              SousTitresCompanion.insert(
            id: id,
            projetId: projetId,
            debutMs: debutMs,
            finMs: finMs,
            texte: texte,
            clipAudio: clipAudio,
            modifieLeMs: modifieLeMs,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$SousTitresTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({projetId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (projetId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.projetId,
                    referencedTable:
                        $$SousTitresTableReferences._projetIdTable(db),
                    referencedColumn:
                        $$SousTitresTableReferences._projetIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$SousTitresTableProcessedTableManager = ProcessedTableManager<
    _$BaseDictaSub,
    $SousTitresTable,
    LigneSousTitre,
    $$SousTitresTableFilterComposer,
    $$SousTitresTableOrderingComposer,
    $$SousTitresTableAnnotationComposer,
    $$SousTitresTableCreateCompanionBuilder,
    $$SousTitresTableUpdateCompanionBuilder,
    (LigneSousTitre, $$SousTitresTableReferences),
    LigneSousTitre,
    PrefetchHooks Function({bool projetId})>;
typedef $$BrouillonsTableCreateCompanionBuilder = BrouillonsCompanion Function({
  required String id,
  required String projetId,
  required String clipAudio,
  Value<int?> debutMs,
  Value<int?> finMs,
  Value<String?> texte,
  required int creeLeMs,
  Value<int> rowid,
});
typedef $$BrouillonsTableUpdateCompanionBuilder = BrouillonsCompanion Function({
  Value<String> id,
  Value<String> projetId,
  Value<String> clipAudio,
  Value<int?> debutMs,
  Value<int?> finMs,
  Value<String?> texte,
  Value<int> creeLeMs,
  Value<int> rowid,
});

final class $$BrouillonsTableReferences
    extends BaseReferences<_$BaseDictaSub, $BrouillonsTable, LigneBrouillon> {
  $$BrouillonsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ProjetsTable _projetIdTable(_$BaseDictaSub db) => db.projets
      .createAlias($_aliasNameGenerator(db.brouillons.projetId, db.projets.id));

  $$ProjetsTableProcessedTableManager get projetId {
    final $_column = $_itemColumn<String>('projet_id')!;

    final manager = $$ProjetsTableTableManager($_db, $_db.projets)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_projetIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$BrouillonsTableFilterComposer
    extends Composer<_$BaseDictaSub, $BrouillonsTable> {
  $$BrouillonsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clipAudio => $composableBuilder(
      column: $table.clipAudio, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get debutMs => $composableBuilder(
      column: $table.debutMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get finMs => $composableBuilder(
      column: $table.finMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get texte => $composableBuilder(
      column: $table.texte, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get creeLeMs => $composableBuilder(
      column: $table.creeLeMs, builder: (column) => ColumnFilters(column));

  $$ProjetsTableFilterComposer get projetId {
    final $$ProjetsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.projetId,
        referencedTable: $db.projets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ProjetsTableFilterComposer(
              $db: $db,
              $table: $db.projets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BrouillonsTableOrderingComposer
    extends Composer<_$BaseDictaSub, $BrouillonsTable> {
  $$BrouillonsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clipAudio => $composableBuilder(
      column: $table.clipAudio, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get debutMs => $composableBuilder(
      column: $table.debutMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get finMs => $composableBuilder(
      column: $table.finMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get texte => $composableBuilder(
      column: $table.texte, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get creeLeMs => $composableBuilder(
      column: $table.creeLeMs, builder: (column) => ColumnOrderings(column));

  $$ProjetsTableOrderingComposer get projetId {
    final $$ProjetsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.projetId,
        referencedTable: $db.projets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ProjetsTableOrderingComposer(
              $db: $db,
              $table: $db.projets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BrouillonsTableAnnotationComposer
    extends Composer<_$BaseDictaSub, $BrouillonsTable> {
  $$BrouillonsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get clipAudio =>
      $composableBuilder(column: $table.clipAudio, builder: (column) => column);

  GeneratedColumn<int> get debutMs =>
      $composableBuilder(column: $table.debutMs, builder: (column) => column);

  GeneratedColumn<int> get finMs =>
      $composableBuilder(column: $table.finMs, builder: (column) => column);

  GeneratedColumn<String> get texte =>
      $composableBuilder(column: $table.texte, builder: (column) => column);

  GeneratedColumn<int> get creeLeMs =>
      $composableBuilder(column: $table.creeLeMs, builder: (column) => column);

  $$ProjetsTableAnnotationComposer get projetId {
    final $$ProjetsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.projetId,
        referencedTable: $db.projets,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ProjetsTableAnnotationComposer(
              $db: $db,
              $table: $db.projets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BrouillonsTableTableManager extends RootTableManager<
    _$BaseDictaSub,
    $BrouillonsTable,
    LigneBrouillon,
    $$BrouillonsTableFilterComposer,
    $$BrouillonsTableOrderingComposer,
    $$BrouillonsTableAnnotationComposer,
    $$BrouillonsTableCreateCompanionBuilder,
    $$BrouillonsTableUpdateCompanionBuilder,
    (LigneBrouillon, $$BrouillonsTableReferences),
    LigneBrouillon,
    PrefetchHooks Function({bool projetId})> {
  $$BrouillonsTableTableManager(_$BaseDictaSub db, $BrouillonsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BrouillonsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BrouillonsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BrouillonsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> projetId = const Value.absent(),
            Value<String> clipAudio = const Value.absent(),
            Value<int?> debutMs = const Value.absent(),
            Value<int?> finMs = const Value.absent(),
            Value<String?> texte = const Value.absent(),
            Value<int> creeLeMs = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              BrouillonsCompanion(
            id: id,
            projetId: projetId,
            clipAudio: clipAudio,
            debutMs: debutMs,
            finMs: finMs,
            texte: texte,
            creeLeMs: creeLeMs,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String projetId,
            required String clipAudio,
            Value<int?> debutMs = const Value.absent(),
            Value<int?> finMs = const Value.absent(),
            Value<String?> texte = const Value.absent(),
            required int creeLeMs,
            Value<int> rowid = const Value.absent(),
          }) =>
              BrouillonsCompanion.insert(
            id: id,
            projetId: projetId,
            clipAudio: clipAudio,
            debutMs: debutMs,
            finMs: finMs,
            texte: texte,
            creeLeMs: creeLeMs,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$BrouillonsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({projetId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (projetId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.projetId,
                    referencedTable:
                        $$BrouillonsTableReferences._projetIdTable(db),
                    referencedColumn:
                        $$BrouillonsTableReferences._projetIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$BrouillonsTableProcessedTableManager = ProcessedTableManager<
    _$BaseDictaSub,
    $BrouillonsTable,
    LigneBrouillon,
    $$BrouillonsTableFilterComposer,
    $$BrouillonsTableOrderingComposer,
    $$BrouillonsTableAnnotationComposer,
    $$BrouillonsTableCreateCompanionBuilder,
    $$BrouillonsTableUpdateCompanionBuilder,
    (LigneBrouillon, $$BrouillonsTableReferences),
    LigneBrouillon,
    PrefetchHooks Function({bool projetId})>;

class $BaseDictaSubManager {
  final _$BaseDictaSub _db;
  $BaseDictaSubManager(this._db);
  $$ProjetsTableTableManager get projets =>
      $$ProjetsTableTableManager(_db, _db.projets);
  $$SousTitresTableTableManager get sousTitres =>
      $$SousTitresTableTableManager(_db, _db.sousTitres);
  $$BrouillonsTableTableManager get brouillons =>
      $$BrouillonsTableTableManager(_db, _db.brouillons);
}
