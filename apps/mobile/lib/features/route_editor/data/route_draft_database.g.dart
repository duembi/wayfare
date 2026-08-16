// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'route_draft_database.dart';

// ignore_for_file: type=lint
class $RouteDraftsTable extends RouteDrafts
    with TableInfo<$RouteDraftsTable, RouteDraftRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RouteDraftsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, title, mode, createdAt, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'route_drafts';
  @override
  VerificationContext validateIntegrity(
    Insertable<RouteDraftRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    } else if (isInserting) {
      context.missing(_modeMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RouteDraftRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RouteDraftRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $RouteDraftsTable createAlias(String alias) {
    return $RouteDraftsTable(attachedDatabase, alias);
  }
}

class RouteDraftRow extends DataClass implements Insertable<RouteDraftRow> {
  /// Cihaz içi kararlı kimlik (ör. uuid).
  final String id;

  /// Kullanıcının henüz girmemiş olabileceği başlık.
  final String? title;

  /// `TravelMode.name` olarak saklanır.
  final String mode;

  /// İlk kayıt anı — güncellemelerde korunur.
  final DateTime createdAt;

  /// Son kayıt anı.
  final DateTime updatedAt;
  const RouteDraftRow({
    required this.id,
    this.title,
    required this.mode,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    map['mode'] = Variable<String>(mode);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  RouteDraftsCompanion toCompanion(bool nullToAbsent) {
    return RouteDraftsCompanion(
      id: Value(id),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      mode: Value(mode),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory RouteDraftRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RouteDraftRow(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String?>(json['title']),
      mode: serializer.fromJson<String>(json['mode']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String?>(title),
      'mode': serializer.toJson<String>(mode),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  RouteDraftRow copyWith({
    String? id,
    Value<String?> title = const Value.absent(),
    String? mode,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => RouteDraftRow(
    id: id ?? this.id,
    title: title.present ? title.value : this.title,
    mode: mode ?? this.mode,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  RouteDraftRow copyWithCompanion(RouteDraftsCompanion data) {
    return RouteDraftRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      mode: data.mode.present ? data.mode.value : this.mode,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RouteDraftRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('mode: $mode, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, title, mode, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RouteDraftRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.mode == this.mode &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class RouteDraftsCompanion extends UpdateCompanion<RouteDraftRow> {
  final Value<String> id;
  final Value<String?> title;
  final Value<String> mode;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const RouteDraftsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.mode = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RouteDraftsCompanion.insert({
    required String id,
    this.title = const Value.absent(),
    required String mode,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       mode = Value(mode),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<RouteDraftRow> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? mode,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (mode != null) 'mode': mode,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RouteDraftsCompanion copyWith({
    Value<String>? id,
    Value<String?>? title,
    Value<String>? mode,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return RouteDraftsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      mode: mode ?? this.mode,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RouteDraftsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('mode: $mode, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RouteDraftWaypointsTable extends RouteDraftWaypoints
    with TableInfo<$RouteDraftWaypointsTable, RouteDraftWaypoint> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RouteDraftWaypointsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _draftIdMeta = const VerificationMeta(
    'draftId',
  );
  @override
  late final GeneratedColumn<String> draftId = GeneratedColumn<String>(
    'draft_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES route_drafts (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _orderIndexMeta = const VerificationMeta(
    'orderIndex',
  );
  @override
  late final GeneratedColumn<int> orderIndex = GeneratedColumn<int>(
    'order_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latitudeMeta = const VerificationMeta(
    'latitude',
  );
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
    'latitude',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _longitudeMeta = const VerificationMeta(
    'longitude',
  );
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
    'longitude',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    draftId,
    orderIndex,
    latitude,
    longitude,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'route_draft_waypoints';
  @override
  VerificationContext validateIntegrity(
    Insertable<RouteDraftWaypoint> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('draft_id')) {
      context.handle(
        _draftIdMeta,
        draftId.isAcceptableOrUnknown(data['draft_id']!, _draftIdMeta),
      );
    } else if (isInserting) {
      context.missing(_draftIdMeta);
    }
    if (data.containsKey('order_index')) {
      context.handle(
        _orderIndexMeta,
        orderIndex.isAcceptableOrUnknown(data['order_index']!, _orderIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_orderIndexMeta);
    }
    if (data.containsKey('latitude')) {
      context.handle(
        _latitudeMeta,
        latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_latitudeMeta);
    }
    if (data.containsKey('longitude')) {
      context.handle(
        _longitudeMeta,
        longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_longitudeMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RouteDraftWaypoint map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RouteDraftWaypoint(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      draftId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}draft_id'],
      )!,
      orderIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order_index'],
      )!,
      latitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}latitude'],
      )!,
      longitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}longitude'],
      )!,
    );
  }

  @override
  $RouteDraftWaypointsTable createAlias(String alias) {
    return $RouteDraftWaypointsTable(attachedDatabase, alias);
  }
}

class RouteDraftWaypoint extends DataClass
    implements Insertable<RouteDraftWaypoint> {
  /// Waypoint.id ile birebir aynı — Command pattern'in kimliğiyle tutarlı.
  final String id;

  /// Ait olduğu taslak. Taslak silinince waypoint'leri de silinir.
  final String draftId;

  /// Listedeki sırası (0-tabanlı).
  final int orderIndex;

  /// Enlem.
  final double latitude;

  /// Boylam.
  final double longitude;
  const RouteDraftWaypoint({
    required this.id,
    required this.draftId,
    required this.orderIndex,
    required this.latitude,
    required this.longitude,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['draft_id'] = Variable<String>(draftId);
    map['order_index'] = Variable<int>(orderIndex);
    map['latitude'] = Variable<double>(latitude);
    map['longitude'] = Variable<double>(longitude);
    return map;
  }

  RouteDraftWaypointsCompanion toCompanion(bool nullToAbsent) {
    return RouteDraftWaypointsCompanion(
      id: Value(id),
      draftId: Value(draftId),
      orderIndex: Value(orderIndex),
      latitude: Value(latitude),
      longitude: Value(longitude),
    );
  }

  factory RouteDraftWaypoint.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RouteDraftWaypoint(
      id: serializer.fromJson<String>(json['id']),
      draftId: serializer.fromJson<String>(json['draftId']),
      orderIndex: serializer.fromJson<int>(json['orderIndex']),
      latitude: serializer.fromJson<double>(json['latitude']),
      longitude: serializer.fromJson<double>(json['longitude']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'draftId': serializer.toJson<String>(draftId),
      'orderIndex': serializer.toJson<int>(orderIndex),
      'latitude': serializer.toJson<double>(latitude),
      'longitude': serializer.toJson<double>(longitude),
    };
  }

  RouteDraftWaypoint copyWith({
    String? id,
    String? draftId,
    int? orderIndex,
    double? latitude,
    double? longitude,
  }) => RouteDraftWaypoint(
    id: id ?? this.id,
    draftId: draftId ?? this.draftId,
    orderIndex: orderIndex ?? this.orderIndex,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
  );
  RouteDraftWaypoint copyWithCompanion(RouteDraftWaypointsCompanion data) {
    return RouteDraftWaypoint(
      id: data.id.present ? data.id.value : this.id,
      draftId: data.draftId.present ? data.draftId.value : this.draftId,
      orderIndex: data.orderIndex.present
          ? data.orderIndex.value
          : this.orderIndex,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RouteDraftWaypoint(')
          ..write('id: $id, ')
          ..write('draftId: $draftId, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, draftId, orderIndex, latitude, longitude);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RouteDraftWaypoint &&
          other.id == this.id &&
          other.draftId == this.draftId &&
          other.orderIndex == this.orderIndex &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude);
}

class RouteDraftWaypointsCompanion extends UpdateCompanion<RouteDraftWaypoint> {
  final Value<String> id;
  final Value<String> draftId;
  final Value<int> orderIndex;
  final Value<double> latitude;
  final Value<double> longitude;
  final Value<int> rowid;
  const RouteDraftWaypointsCompanion({
    this.id = const Value.absent(),
    this.draftId = const Value.absent(),
    this.orderIndex = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RouteDraftWaypointsCompanion.insert({
    required String id,
    required String draftId,
    required int orderIndex,
    required double latitude,
    required double longitude,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       draftId = Value(draftId),
       orderIndex = Value(orderIndex),
       latitude = Value(latitude),
       longitude = Value(longitude);
  static Insertable<RouteDraftWaypoint> custom({
    Expression<String>? id,
    Expression<String>? draftId,
    Expression<int>? orderIndex,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (draftId != null) 'draft_id': draftId,
      if (orderIndex != null) 'order_index': orderIndex,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RouteDraftWaypointsCompanion copyWith({
    Value<String>? id,
    Value<String>? draftId,
    Value<int>? orderIndex,
    Value<double>? latitude,
    Value<double>? longitude,
    Value<int>? rowid,
  }) {
    return RouteDraftWaypointsCompanion(
      id: id ?? this.id,
      draftId: draftId ?? this.draftId,
      orderIndex: orderIndex ?? this.orderIndex,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (draftId.present) {
      map['draft_id'] = Variable<String>(draftId.value);
    }
    if (orderIndex.present) {
      map['order_index'] = Variable<int>(orderIndex.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RouteDraftWaypointsCompanion(')
          ..write('id: $id, ')
          ..write('draftId: $draftId, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$RouteDraftDatabase extends GeneratedDatabase {
  _$RouteDraftDatabase(QueryExecutor e) : super(e);
  $RouteDraftDatabaseManager get managers => $RouteDraftDatabaseManager(this);
  late final $RouteDraftsTable routeDrafts = $RouteDraftsTable(this);
  late final $RouteDraftWaypointsTable routeDraftWaypoints =
      $RouteDraftWaypointsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    routeDrafts,
    routeDraftWaypoints,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'route_drafts',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('route_draft_waypoints', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$RouteDraftsTableCreateCompanionBuilder =
    RouteDraftsCompanion Function({
      required String id,
      Value<String?> title,
      required String mode,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$RouteDraftsTableUpdateCompanionBuilder =
    RouteDraftsCompanion Function({
      Value<String> id,
      Value<String?> title,
      Value<String> mode,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

final class $$RouteDraftsTableReferences
    extends
        BaseReferences<_$RouteDraftDatabase, $RouteDraftsTable, RouteDraftRow> {
  $$RouteDraftsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<
    $RouteDraftWaypointsTable,
    List<RouteDraftWaypoint>
  >
  _routeDraftWaypointsRefsTable(_$RouteDraftDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.routeDraftWaypoints,
        aliasName: 'route_drafts__id__route_draft_waypoints__draft_id',
      );

  $$RouteDraftWaypointsTableProcessedTableManager get routeDraftWaypointsRefs {
    final manager = $$RouteDraftWaypointsTableTableManager(
      $_db,
      $_db.routeDraftWaypoints,
    ).filter((f) => f.draftId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _routeDraftWaypointsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RouteDraftsTableFilterComposer
    extends Composer<_$RouteDraftDatabase, $RouteDraftsTable> {
  $$RouteDraftsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> routeDraftWaypointsRefs(
    Expression<bool> Function($$RouteDraftWaypointsTableFilterComposer f) f,
  ) {
    final $$RouteDraftWaypointsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.routeDraftWaypoints,
      getReferencedColumn: (t) => t.draftId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RouteDraftWaypointsTableFilterComposer(
            $db: $db,
            $table: $db.routeDraftWaypoints,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RouteDraftsTableOrderingComposer
    extends Composer<_$RouteDraftDatabase, $RouteDraftsTable> {
  $$RouteDraftsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RouteDraftsTableAnnotationComposer
    extends Composer<_$RouteDraftDatabase, $RouteDraftsTable> {
  $$RouteDraftsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> routeDraftWaypointsRefs<T extends Object>(
    Expression<T> Function($$RouteDraftWaypointsTableAnnotationComposer a) f,
  ) {
    final $$RouteDraftWaypointsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.routeDraftWaypoints,
          getReferencedColumn: (t) => t.draftId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RouteDraftWaypointsTableAnnotationComposer(
                $db: $db,
                $table: $db.routeDraftWaypoints,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$RouteDraftsTableTableManager
    extends
        RootTableManager<
          _$RouteDraftDatabase,
          $RouteDraftsTable,
          RouteDraftRow,
          $$RouteDraftsTableFilterComposer,
          $$RouteDraftsTableOrderingComposer,
          $$RouteDraftsTableAnnotationComposer,
          $$RouteDraftsTableCreateCompanionBuilder,
          $$RouteDraftsTableUpdateCompanionBuilder,
          (RouteDraftRow, $$RouteDraftsTableReferences),
          RouteDraftRow,
          PrefetchHooks Function({bool routeDraftWaypointsRefs})
        > {
  $$RouteDraftsTableTableManager(
    _$RouteDraftDatabase db,
    $RouteDraftsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RouteDraftsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RouteDraftsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RouteDraftsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RouteDraftsCompanion(
                id: id,
                title: title,
                mode: mode,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> title = const Value.absent(),
                required String mode,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => RouteDraftsCompanion.insert(
                id: id,
                title: title,
                mode: mode,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$RouteDraftsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({routeDraftWaypointsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (routeDraftWaypointsRefs) db.routeDraftWaypoints,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (routeDraftWaypointsRefs)
                    await $_getPrefetchedData<
                      RouteDraftRow,
                      $RouteDraftsTable,
                      RouteDraftWaypoint
                    >(
                      currentTable: table,
                      referencedTable: $$RouteDraftsTableReferences
                          ._routeDraftWaypointsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$RouteDraftsTableReferences(
                            db,
                            table,
                            p0,
                          ).routeDraftWaypointsRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.draftId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$RouteDraftsTableProcessedTableManager =
    ProcessedTableManager<
      _$RouteDraftDatabase,
      $RouteDraftsTable,
      RouteDraftRow,
      $$RouteDraftsTableFilterComposer,
      $$RouteDraftsTableOrderingComposer,
      $$RouteDraftsTableAnnotationComposer,
      $$RouteDraftsTableCreateCompanionBuilder,
      $$RouteDraftsTableUpdateCompanionBuilder,
      (RouteDraftRow, $$RouteDraftsTableReferences),
      RouteDraftRow,
      PrefetchHooks Function({bool routeDraftWaypointsRefs})
    >;
typedef $$RouteDraftWaypointsTableCreateCompanionBuilder =
    RouteDraftWaypointsCompanion Function({
      required String id,
      required String draftId,
      required int orderIndex,
      required double latitude,
      required double longitude,
      Value<int> rowid,
    });
typedef $$RouteDraftWaypointsTableUpdateCompanionBuilder =
    RouteDraftWaypointsCompanion Function({
      Value<String> id,
      Value<String> draftId,
      Value<int> orderIndex,
      Value<double> latitude,
      Value<double> longitude,
      Value<int> rowid,
    });

final class $$RouteDraftWaypointsTableReferences
    extends
        BaseReferences<
          _$RouteDraftDatabase,
          $RouteDraftWaypointsTable,
          RouteDraftWaypoint
        > {
  $$RouteDraftWaypointsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $RouteDraftsTable _draftIdTable(_$RouteDraftDatabase db) => db
      .routeDrafts
      .createAlias('route_draft_waypoints__draft_id__route_drafts__id');

  $$RouteDraftsTableProcessedTableManager get draftId {
    final $_column = $_itemColumn<String>('draft_id')!;

    final manager = $$RouteDraftsTableTableManager(
      $_db,
      $_db.routeDrafts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_draftIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$RouteDraftWaypointsTableFilterComposer
    extends Composer<_$RouteDraftDatabase, $RouteDraftWaypointsTable> {
  $$RouteDraftWaypointsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnFilters(column),
  );

  $$RouteDraftsTableFilterComposer get draftId {
    final $$RouteDraftsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.draftId,
      referencedTable: $db.routeDrafts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RouteDraftsTableFilterComposer(
            $db: $db,
            $table: $db.routeDrafts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RouteDraftWaypointsTableOrderingComposer
    extends Composer<_$RouteDraftDatabase, $RouteDraftWaypointsTable> {
  $$RouteDraftWaypointsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnOrderings(column),
  );

  $$RouteDraftsTableOrderingComposer get draftId {
    final $$RouteDraftsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.draftId,
      referencedTable: $db.routeDrafts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RouteDraftsTableOrderingComposer(
            $db: $db,
            $table: $db.routeDrafts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RouteDraftWaypointsTableAnnotationComposer
    extends Composer<_$RouteDraftDatabase, $RouteDraftWaypointsTable> {
  $$RouteDraftWaypointsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => column,
  );

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  $$RouteDraftsTableAnnotationComposer get draftId {
    final $$RouteDraftsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.draftId,
      referencedTable: $db.routeDrafts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RouteDraftsTableAnnotationComposer(
            $db: $db,
            $table: $db.routeDrafts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RouteDraftWaypointsTableTableManager
    extends
        RootTableManager<
          _$RouteDraftDatabase,
          $RouteDraftWaypointsTable,
          RouteDraftWaypoint,
          $$RouteDraftWaypointsTableFilterComposer,
          $$RouteDraftWaypointsTableOrderingComposer,
          $$RouteDraftWaypointsTableAnnotationComposer,
          $$RouteDraftWaypointsTableCreateCompanionBuilder,
          $$RouteDraftWaypointsTableUpdateCompanionBuilder,
          (RouteDraftWaypoint, $$RouteDraftWaypointsTableReferences),
          RouteDraftWaypoint,
          PrefetchHooks Function({bool draftId})
        > {
  $$RouteDraftWaypointsTableTableManager(
    _$RouteDraftDatabase db,
    $RouteDraftWaypointsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RouteDraftWaypointsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RouteDraftWaypointsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$RouteDraftWaypointsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> draftId = const Value.absent(),
                Value<int> orderIndex = const Value.absent(),
                Value<double> latitude = const Value.absent(),
                Value<double> longitude = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RouteDraftWaypointsCompanion(
                id: id,
                draftId: draftId,
                orderIndex: orderIndex,
                latitude: latitude,
                longitude: longitude,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String draftId,
                required int orderIndex,
                required double latitude,
                required double longitude,
                Value<int> rowid = const Value.absent(),
              }) => RouteDraftWaypointsCompanion.insert(
                id: id,
                draftId: draftId,
                orderIndex: orderIndex,
                latitude: latitude,
                longitude: longitude,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$RouteDraftWaypointsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({draftId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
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
                      dynamic
                    >
                  >(state) {
                    if (draftId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.draftId,
                                referencedTable:
                                    $$RouteDraftWaypointsTableReferences
                                        ._draftIdTable(db),
                                referencedColumn:
                                    $$RouteDraftWaypointsTableReferences
                                        ._draftIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$RouteDraftWaypointsTableProcessedTableManager =
    ProcessedTableManager<
      _$RouteDraftDatabase,
      $RouteDraftWaypointsTable,
      RouteDraftWaypoint,
      $$RouteDraftWaypointsTableFilterComposer,
      $$RouteDraftWaypointsTableOrderingComposer,
      $$RouteDraftWaypointsTableAnnotationComposer,
      $$RouteDraftWaypointsTableCreateCompanionBuilder,
      $$RouteDraftWaypointsTableUpdateCompanionBuilder,
      (RouteDraftWaypoint, $$RouteDraftWaypointsTableReferences),
      RouteDraftWaypoint,
      PrefetchHooks Function({bool draftId})
    >;

class $RouteDraftDatabaseManager {
  final _$RouteDraftDatabase _db;
  $RouteDraftDatabaseManager(this._db);
  $$RouteDraftsTableTableManager get routeDrafts =>
      $$RouteDraftsTableTableManager(_db, _db.routeDrafts);
  $$RouteDraftWaypointsTableTableManager get routeDraftWaypoints =>
      $$RouteDraftWaypointsTableTableManager(_db, _db.routeDraftWaypoints);
}
