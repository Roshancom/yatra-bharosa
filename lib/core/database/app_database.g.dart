// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $KeyValueEntriesTable extends KeyValueEntries
    with TableInfo<$KeyValueEntriesTable, KeyValueEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KeyValueEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 100,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value, updatedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'key_value_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<KeyValueEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  KeyValueEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KeyValueEntry(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $KeyValueEntriesTable createAlias(String alias) {
    return $KeyValueEntriesTable(attachedDatabase, alias);
  }
}

class KeyValueEntry extends DataClass implements Insertable<KeyValueEntry> {
  final String key;
  final String value;

  /// UTC epoch milliseconds of the last write.
  final int updatedAtMs;
  const KeyValueEntry({
    required this.key,
    required this.value,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  KeyValueEntriesCompanion toCompanion(bool nullToAbsent) {
    return KeyValueEntriesCompanion(
      key: Value(key),
      value: Value(value),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory KeyValueEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KeyValueEntry(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  KeyValueEntry copyWith({String? key, String? value, int? updatedAtMs}) =>
      KeyValueEntry(
        key: key ?? this.key,
        value: value ?? this.value,
        updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      );
  KeyValueEntry copyWithCompanion(KeyValueEntriesCompanion data) {
    return KeyValueEntry(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KeyValueEntry(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KeyValueEntry &&
          other.key == this.key &&
          other.value == this.value &&
          other.updatedAtMs == this.updatedAtMs);
}

class KeyValueEntriesCompanion extends UpdateCompanion<KeyValueEntry> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const KeyValueEntriesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KeyValueEntriesCompanion.insert({
    required String key,
    required String value,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<KeyValueEntry> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  KeyValueEntriesCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return KeyValueEntriesCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KeyValueEntriesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalTripsTable extends LocalTrips
    with TableInfo<$LocalTripsTable, LocalTripRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalTripsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originLabelMeta = const VerificationMeta(
    'originLabel',
  );
  @override
  late final GeneratedColumn<String> originLabel = GeneratedColumn<String>(
    'origin_label',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 120,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _destinationLabelMeta = const VerificationMeta(
    'destinationLabel',
  );
  @override
  late final GeneratedColumn<String> destinationLabel = GeneratedColumn<String>(
    'destination_label',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 120,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _phaseMeta = const VerificationMeta('phase');
  @override
  late final GeneratedColumn<String> phase = GeneratedColumn<String>(
    'phase',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMsMeta = const VerificationMeta(
    'startedAtMs',
  );
  @override
  late final GeneratedColumn<int> startedAtMs = GeneratedColumn<int>(
    'started_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMsMeta = const VerificationMeta(
    'endedAtMs',
  );
  @override
  late final GeneratedColumn<int> endedAtMs = GeneratedColumn<int>(
    'ended_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pausedAtMsMeta = const VerificationMeta(
    'pausedAtMs',
  );
  @override
  late final GeneratedColumn<int> pausedAtMs = GeneratedColumn<int>(
    'paused_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pauseReasonMeta = const VerificationMeta(
    'pauseReason',
  );
  @override
  late final GeneratedColumn<String> pauseReason = GeneratedColumn<String>(
    'pause_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pausedTotalMsMeta = const VerificationMeta(
    'pausedTotalMs',
  );
  @override
  late final GeneratedColumn<int> pausedTotalMs = GeneratedColumn<int>(
    'paused_total_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _segmentMeta = const VerificationMeta(
    'segment',
  );
  @override
  late final GeneratedColumn<int> segment = GeneratedColumn<int>(
    'segment',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _distanceMetersMeta = const VerificationMeta(
    'distanceMeters',
  );
  @override
  late final GeneratedColumn<double> distanceMeters = GeneratedColumn<double>(
    'distance_meters',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _pointCountMeta = const VerificationMeta(
    'pointCount',
  );
  @override
  late final GeneratedColumn<int> pointCount = GeneratedColumn<int>(
    'point_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastPointAtMsMeta = const VerificationMeta(
    'lastPointAtMs',
  );
  @override
  late final GeneratedColumn<int> lastPointAtMs = GeneratedColumn<int>(
    'last_point_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
    'sync_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _shareStateMeta = const VerificationMeta(
    'shareState',
  );
  @override
  late final GeneratedColumn<String> shareState = GeneratedColumn<String>(
    'share_state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('none'),
  );
  static const VerificationMeta _lastUploadedAtMsMeta = const VerificationMeta(
    'lastUploadedAtMs',
  );
  @override
  late final GeneratedColumn<int> lastUploadedAtMs = GeneratedColumn<int>(
    'last_uploaded_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _originLatMeta = const VerificationMeta(
    'originLat',
  );
  @override
  late final GeneratedColumn<double> originLat = GeneratedColumn<double>(
    'origin_lat',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _originLngMeta = const VerificationMeta(
    'originLng',
  );
  @override
  late final GeneratedColumn<double> originLng = GeneratedColumn<double>(
    'origin_lng',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _destinationLatMeta = const VerificationMeta(
    'destinationLat',
  );
  @override
  late final GeneratedColumn<double> destinationLat = GeneratedColumn<double>(
    'destination_lat',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _destinationLngMeta = const VerificationMeta(
    'destinationLng',
  );
  @override
  late final GeneratedColumn<double> destinationLng = GeneratedColumn<double>(
    'destination_lng',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _plannedDistanceMMeta = const VerificationMeta(
    'plannedDistanceM',
  );
  @override
  late final GeneratedColumn<double> plannedDistanceM = GeneratedColumn<double>(
    'planned_distance_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _plannedDurationSMeta = const VerificationMeta(
    'plannedDurationS',
  );
  @override
  late final GeneratedColumn<int> plannedDurationS = GeneratedColumn<int>(
    'planned_duration_s',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _shareWithMeta = const VerificationMeta(
    'shareWith',
  );
  @override
  late final GeneratedColumn<String> shareWith = GeneratedColumn<String>(
    'share_with',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _arrivedMeta = const VerificationMeta(
    'arrived',
  );
  @override
  late final GeneratedColumn<bool> arrived = GeneratedColumn<bool>(
    'arrived',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("arrived" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    ownerId,
    originLabel,
    destinationLabel,
    phase,
    startedAtMs,
    endedAtMs,
    pausedAtMs,
    pauseReason,
    pausedTotalMs,
    segment,
    distanceMeters,
    pointCount,
    lastPointAtMs,
    syncStatus,
    shareState,
    lastUploadedAtMs,
    originLat,
    originLng,
    destinationLat,
    destinationLng,
    plannedDistanceM,
    plannedDurationS,
    shareWith,
    arrived,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_trips';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalTripRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('origin_label')) {
      context.handle(
        _originLabelMeta,
        originLabel.isAcceptableOrUnknown(
          data['origin_label']!,
          _originLabelMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originLabelMeta);
    }
    if (data.containsKey('destination_label')) {
      context.handle(
        _destinationLabelMeta,
        destinationLabel.isAcceptableOrUnknown(
          data['destination_label']!,
          _destinationLabelMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_destinationLabelMeta);
    }
    if (data.containsKey('phase')) {
      context.handle(
        _phaseMeta,
        phase.isAcceptableOrUnknown(data['phase']!, _phaseMeta),
      );
    } else if (isInserting) {
      context.missing(_phaseMeta);
    }
    if (data.containsKey('started_at_ms')) {
      context.handle(
        _startedAtMsMeta,
        startedAtMs.isAcceptableOrUnknown(
          data['started_at_ms']!,
          _startedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_startedAtMsMeta);
    }
    if (data.containsKey('ended_at_ms')) {
      context.handle(
        _endedAtMsMeta,
        endedAtMs.isAcceptableOrUnknown(data['ended_at_ms']!, _endedAtMsMeta),
      );
    }
    if (data.containsKey('paused_at_ms')) {
      context.handle(
        _pausedAtMsMeta,
        pausedAtMs.isAcceptableOrUnknown(
          data['paused_at_ms']!,
          _pausedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('pause_reason')) {
      context.handle(
        _pauseReasonMeta,
        pauseReason.isAcceptableOrUnknown(
          data['pause_reason']!,
          _pauseReasonMeta,
        ),
      );
    }
    if (data.containsKey('paused_total_ms')) {
      context.handle(
        _pausedTotalMsMeta,
        pausedTotalMs.isAcceptableOrUnknown(
          data['paused_total_ms']!,
          _pausedTotalMsMeta,
        ),
      );
    }
    if (data.containsKey('segment')) {
      context.handle(
        _segmentMeta,
        segment.isAcceptableOrUnknown(data['segment']!, _segmentMeta),
      );
    }
    if (data.containsKey('distance_meters')) {
      context.handle(
        _distanceMetersMeta,
        distanceMeters.isAcceptableOrUnknown(
          data['distance_meters']!,
          _distanceMetersMeta,
        ),
      );
    }
    if (data.containsKey('point_count')) {
      context.handle(
        _pointCountMeta,
        pointCount.isAcceptableOrUnknown(data['point_count']!, _pointCountMeta),
      );
    }
    if (data.containsKey('last_point_at_ms')) {
      context.handle(
        _lastPointAtMsMeta,
        lastPointAtMs.isAcceptableOrUnknown(
          data['last_point_at_ms']!,
          _lastPointAtMsMeta,
        ),
      );
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('share_state')) {
      context.handle(
        _shareStateMeta,
        shareState.isAcceptableOrUnknown(data['share_state']!, _shareStateMeta),
      );
    }
    if (data.containsKey('last_uploaded_at_ms')) {
      context.handle(
        _lastUploadedAtMsMeta,
        lastUploadedAtMs.isAcceptableOrUnknown(
          data['last_uploaded_at_ms']!,
          _lastUploadedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('origin_lat')) {
      context.handle(
        _originLatMeta,
        originLat.isAcceptableOrUnknown(data['origin_lat']!, _originLatMeta),
      );
    }
    if (data.containsKey('origin_lng')) {
      context.handle(
        _originLngMeta,
        originLng.isAcceptableOrUnknown(data['origin_lng']!, _originLngMeta),
      );
    }
    if (data.containsKey('destination_lat')) {
      context.handle(
        _destinationLatMeta,
        destinationLat.isAcceptableOrUnknown(
          data['destination_lat']!,
          _destinationLatMeta,
        ),
      );
    }
    if (data.containsKey('destination_lng')) {
      context.handle(
        _destinationLngMeta,
        destinationLng.isAcceptableOrUnknown(
          data['destination_lng']!,
          _destinationLngMeta,
        ),
      );
    }
    if (data.containsKey('planned_distance_m')) {
      context.handle(
        _plannedDistanceMMeta,
        plannedDistanceM.isAcceptableOrUnknown(
          data['planned_distance_m']!,
          _plannedDistanceMMeta,
        ),
      );
    }
    if (data.containsKey('planned_duration_s')) {
      context.handle(
        _plannedDurationSMeta,
        plannedDurationS.isAcceptableOrUnknown(
          data['planned_duration_s']!,
          _plannedDurationSMeta,
        ),
      );
    }
    if (data.containsKey('share_with')) {
      context.handle(
        _shareWithMeta,
        shareWith.isAcceptableOrUnknown(data['share_with']!, _shareWithMeta),
      );
    }
    if (data.containsKey('arrived')) {
      context.handle(
        _arrivedMeta,
        arrived.isAcceptableOrUnknown(data['arrived']!, _arrivedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalTripRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalTripRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      )!,
      originLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin_label'],
      )!,
      destinationLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}destination_label'],
      )!,
      phase: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}phase'],
      )!,
      startedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}started_at_ms'],
      )!,
      endedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ended_at_ms'],
      ),
      pausedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}paused_at_ms'],
      ),
      pauseReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pause_reason'],
      ),
      pausedTotalMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}paused_total_ms'],
      )!,
      segment: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}segment'],
      )!,
      distanceMeters: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_meters'],
      )!,
      pointCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}point_count'],
      )!,
      lastPointAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_point_at_ms'],
      ),
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_status'],
      )!,
      shareState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}share_state'],
      )!,
      lastUploadedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_uploaded_at_ms'],
      ),
      originLat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}origin_lat'],
      ),
      originLng: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}origin_lng'],
      ),
      destinationLat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}destination_lat'],
      ),
      destinationLng: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}destination_lng'],
      ),
      plannedDistanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}planned_distance_m'],
      ),
      plannedDurationS: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}planned_duration_s'],
      ),
      shareWith: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}share_with'],
      ),
      arrived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}arrived'],
      ),
    );
  }

  @override
  $LocalTripsTable createAlias(String alias) {
    return $LocalTripsTable(attachedDatabase, alias);
  }
}

class LocalTripRow extends DataClass implements Insertable<LocalTripRow> {
  /// Client-generated UUID v7 (sortable, creatable offline).
  final String id;

  /// Supabase auth user id of the traveller. Several people may sign in on
  /// one phone; each only sees their own trips.
  final String ownerId;
  final String originLabel;
  final String destinationLabel;

  /// `recording`, `paused` or `completed`.
  final String phase;
  final int startedAtMs;
  final int? endedAtMs;

  /// Set while paused; cleared on resume.
  final int? pausedAtMs;
  final String? pauseReason;

  /// Total time spent paused before the current pause (ms).
  final int pausedTotalMs;

  /// Recording segment; a new one starts on every resume so that distance is
  /// never counted across a gap.
  final int segment;
  final double distanceMeters;
  final int pointCount;
  final int? lastPointAtMs;
  final String syncStatus;

  /// Family sharing of this trip (schema v3): `none`, `active`,
  /// `stop_pending` / `end_pending` (to be sent when online) or `stopped`.
  final String shareState;

  /// When points were last confirmed by the server (UTC epoch ms).
  final int? lastUploadedAtMs;

  /// The plan made on Start travel (schema v4). Null when unknown, for
  /// example a trip started offline from place names only.
  final double? originLat;
  final double? originLng;
  final double? destinationLat;
  final double? destinationLng;
  final double? plannedDistanceM;
  final int? plannedDurationS;

  /// User ids (JSON array) of the family members last chosen for this trip,
  /// kept so a failed share can be repeated. Access itself is decided only by
  /// the server.
  final String? shareWith;

  /// Whether the trip ended at its destination (schema v5). Null while active
  /// and for trips that ended before this was recorded.
  final bool? arrived;
  const LocalTripRow({
    required this.id,
    required this.ownerId,
    required this.originLabel,
    required this.destinationLabel,
    required this.phase,
    required this.startedAtMs,
    this.endedAtMs,
    this.pausedAtMs,
    this.pauseReason,
    required this.pausedTotalMs,
    required this.segment,
    required this.distanceMeters,
    required this.pointCount,
    this.lastPointAtMs,
    required this.syncStatus,
    required this.shareState,
    this.lastUploadedAtMs,
    this.originLat,
    this.originLng,
    this.destinationLat,
    this.destinationLng,
    this.plannedDistanceM,
    this.plannedDurationS,
    this.shareWith,
    this.arrived,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['owner_id'] = Variable<String>(ownerId);
    map['origin_label'] = Variable<String>(originLabel);
    map['destination_label'] = Variable<String>(destinationLabel);
    map['phase'] = Variable<String>(phase);
    map['started_at_ms'] = Variable<int>(startedAtMs);
    if (!nullToAbsent || endedAtMs != null) {
      map['ended_at_ms'] = Variable<int>(endedAtMs);
    }
    if (!nullToAbsent || pausedAtMs != null) {
      map['paused_at_ms'] = Variable<int>(pausedAtMs);
    }
    if (!nullToAbsent || pauseReason != null) {
      map['pause_reason'] = Variable<String>(pauseReason);
    }
    map['paused_total_ms'] = Variable<int>(pausedTotalMs);
    map['segment'] = Variable<int>(segment);
    map['distance_meters'] = Variable<double>(distanceMeters);
    map['point_count'] = Variable<int>(pointCount);
    if (!nullToAbsent || lastPointAtMs != null) {
      map['last_point_at_ms'] = Variable<int>(lastPointAtMs);
    }
    map['sync_status'] = Variable<String>(syncStatus);
    map['share_state'] = Variable<String>(shareState);
    if (!nullToAbsent || lastUploadedAtMs != null) {
      map['last_uploaded_at_ms'] = Variable<int>(lastUploadedAtMs);
    }
    if (!nullToAbsent || originLat != null) {
      map['origin_lat'] = Variable<double>(originLat);
    }
    if (!nullToAbsent || originLng != null) {
      map['origin_lng'] = Variable<double>(originLng);
    }
    if (!nullToAbsent || destinationLat != null) {
      map['destination_lat'] = Variable<double>(destinationLat);
    }
    if (!nullToAbsent || destinationLng != null) {
      map['destination_lng'] = Variable<double>(destinationLng);
    }
    if (!nullToAbsent || plannedDistanceM != null) {
      map['planned_distance_m'] = Variable<double>(plannedDistanceM);
    }
    if (!nullToAbsent || plannedDurationS != null) {
      map['planned_duration_s'] = Variable<int>(plannedDurationS);
    }
    if (!nullToAbsent || shareWith != null) {
      map['share_with'] = Variable<String>(shareWith);
    }
    if (!nullToAbsent || arrived != null) {
      map['arrived'] = Variable<bool>(arrived);
    }
    return map;
  }

  LocalTripsCompanion toCompanion(bool nullToAbsent) {
    return LocalTripsCompanion(
      id: Value(id),
      ownerId: Value(ownerId),
      originLabel: Value(originLabel),
      destinationLabel: Value(destinationLabel),
      phase: Value(phase),
      startedAtMs: Value(startedAtMs),
      endedAtMs: endedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAtMs),
      pausedAtMs: pausedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(pausedAtMs),
      pauseReason: pauseReason == null && nullToAbsent
          ? const Value.absent()
          : Value(pauseReason),
      pausedTotalMs: Value(pausedTotalMs),
      segment: Value(segment),
      distanceMeters: Value(distanceMeters),
      pointCount: Value(pointCount),
      lastPointAtMs: lastPointAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(lastPointAtMs),
      syncStatus: Value(syncStatus),
      shareState: Value(shareState),
      lastUploadedAtMs: lastUploadedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(lastUploadedAtMs),
      originLat: originLat == null && nullToAbsent
          ? const Value.absent()
          : Value(originLat),
      originLng: originLng == null && nullToAbsent
          ? const Value.absent()
          : Value(originLng),
      destinationLat: destinationLat == null && nullToAbsent
          ? const Value.absent()
          : Value(destinationLat),
      destinationLng: destinationLng == null && nullToAbsent
          ? const Value.absent()
          : Value(destinationLng),
      plannedDistanceM: plannedDistanceM == null && nullToAbsent
          ? const Value.absent()
          : Value(plannedDistanceM),
      plannedDurationS: plannedDurationS == null && nullToAbsent
          ? const Value.absent()
          : Value(plannedDurationS),
      shareWith: shareWith == null && nullToAbsent
          ? const Value.absent()
          : Value(shareWith),
      arrived: arrived == null && nullToAbsent
          ? const Value.absent()
          : Value(arrived),
    );
  }

  factory LocalTripRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalTripRow(
      id: serializer.fromJson<String>(json['id']),
      ownerId: serializer.fromJson<String>(json['ownerId']),
      originLabel: serializer.fromJson<String>(json['originLabel']),
      destinationLabel: serializer.fromJson<String>(json['destinationLabel']),
      phase: serializer.fromJson<String>(json['phase']),
      startedAtMs: serializer.fromJson<int>(json['startedAtMs']),
      endedAtMs: serializer.fromJson<int?>(json['endedAtMs']),
      pausedAtMs: serializer.fromJson<int?>(json['pausedAtMs']),
      pauseReason: serializer.fromJson<String?>(json['pauseReason']),
      pausedTotalMs: serializer.fromJson<int>(json['pausedTotalMs']),
      segment: serializer.fromJson<int>(json['segment']),
      distanceMeters: serializer.fromJson<double>(json['distanceMeters']),
      pointCount: serializer.fromJson<int>(json['pointCount']),
      lastPointAtMs: serializer.fromJson<int?>(json['lastPointAtMs']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      shareState: serializer.fromJson<String>(json['shareState']),
      lastUploadedAtMs: serializer.fromJson<int?>(json['lastUploadedAtMs']),
      originLat: serializer.fromJson<double?>(json['originLat']),
      originLng: serializer.fromJson<double?>(json['originLng']),
      destinationLat: serializer.fromJson<double?>(json['destinationLat']),
      destinationLng: serializer.fromJson<double?>(json['destinationLng']),
      plannedDistanceM: serializer.fromJson<double?>(json['plannedDistanceM']),
      plannedDurationS: serializer.fromJson<int?>(json['plannedDurationS']),
      shareWith: serializer.fromJson<String?>(json['shareWith']),
      arrived: serializer.fromJson<bool?>(json['arrived']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'ownerId': serializer.toJson<String>(ownerId),
      'originLabel': serializer.toJson<String>(originLabel),
      'destinationLabel': serializer.toJson<String>(destinationLabel),
      'phase': serializer.toJson<String>(phase),
      'startedAtMs': serializer.toJson<int>(startedAtMs),
      'endedAtMs': serializer.toJson<int?>(endedAtMs),
      'pausedAtMs': serializer.toJson<int?>(pausedAtMs),
      'pauseReason': serializer.toJson<String?>(pauseReason),
      'pausedTotalMs': serializer.toJson<int>(pausedTotalMs),
      'segment': serializer.toJson<int>(segment),
      'distanceMeters': serializer.toJson<double>(distanceMeters),
      'pointCount': serializer.toJson<int>(pointCount),
      'lastPointAtMs': serializer.toJson<int?>(lastPointAtMs),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'shareState': serializer.toJson<String>(shareState),
      'lastUploadedAtMs': serializer.toJson<int?>(lastUploadedAtMs),
      'originLat': serializer.toJson<double?>(originLat),
      'originLng': serializer.toJson<double?>(originLng),
      'destinationLat': serializer.toJson<double?>(destinationLat),
      'destinationLng': serializer.toJson<double?>(destinationLng),
      'plannedDistanceM': serializer.toJson<double?>(plannedDistanceM),
      'plannedDurationS': serializer.toJson<int?>(plannedDurationS),
      'shareWith': serializer.toJson<String?>(shareWith),
      'arrived': serializer.toJson<bool?>(arrived),
    };
  }

  LocalTripRow copyWith({
    String? id,
    String? ownerId,
    String? originLabel,
    String? destinationLabel,
    String? phase,
    int? startedAtMs,
    Value<int?> endedAtMs = const Value.absent(),
    Value<int?> pausedAtMs = const Value.absent(),
    Value<String?> pauseReason = const Value.absent(),
    int? pausedTotalMs,
    int? segment,
    double? distanceMeters,
    int? pointCount,
    Value<int?> lastPointAtMs = const Value.absent(),
    String? syncStatus,
    String? shareState,
    Value<int?> lastUploadedAtMs = const Value.absent(),
    Value<double?> originLat = const Value.absent(),
    Value<double?> originLng = const Value.absent(),
    Value<double?> destinationLat = const Value.absent(),
    Value<double?> destinationLng = const Value.absent(),
    Value<double?> plannedDistanceM = const Value.absent(),
    Value<int?> plannedDurationS = const Value.absent(),
    Value<String?> shareWith = const Value.absent(),
    Value<bool?> arrived = const Value.absent(),
  }) => LocalTripRow(
    id: id ?? this.id,
    ownerId: ownerId ?? this.ownerId,
    originLabel: originLabel ?? this.originLabel,
    destinationLabel: destinationLabel ?? this.destinationLabel,
    phase: phase ?? this.phase,
    startedAtMs: startedAtMs ?? this.startedAtMs,
    endedAtMs: endedAtMs.present ? endedAtMs.value : this.endedAtMs,
    pausedAtMs: pausedAtMs.present ? pausedAtMs.value : this.pausedAtMs,
    pauseReason: pauseReason.present ? pauseReason.value : this.pauseReason,
    pausedTotalMs: pausedTotalMs ?? this.pausedTotalMs,
    segment: segment ?? this.segment,
    distanceMeters: distanceMeters ?? this.distanceMeters,
    pointCount: pointCount ?? this.pointCount,
    lastPointAtMs: lastPointAtMs.present
        ? lastPointAtMs.value
        : this.lastPointAtMs,
    syncStatus: syncStatus ?? this.syncStatus,
    shareState: shareState ?? this.shareState,
    lastUploadedAtMs: lastUploadedAtMs.present
        ? lastUploadedAtMs.value
        : this.lastUploadedAtMs,
    originLat: originLat.present ? originLat.value : this.originLat,
    originLng: originLng.present ? originLng.value : this.originLng,
    destinationLat: destinationLat.present
        ? destinationLat.value
        : this.destinationLat,
    destinationLng: destinationLng.present
        ? destinationLng.value
        : this.destinationLng,
    plannedDistanceM: plannedDistanceM.present
        ? plannedDistanceM.value
        : this.plannedDistanceM,
    plannedDurationS: plannedDurationS.present
        ? plannedDurationS.value
        : this.plannedDurationS,
    shareWith: shareWith.present ? shareWith.value : this.shareWith,
    arrived: arrived.present ? arrived.value : this.arrived,
  );
  LocalTripRow copyWithCompanion(LocalTripsCompanion data) {
    return LocalTripRow(
      id: data.id.present ? data.id.value : this.id,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      originLabel: data.originLabel.present
          ? data.originLabel.value
          : this.originLabel,
      destinationLabel: data.destinationLabel.present
          ? data.destinationLabel.value
          : this.destinationLabel,
      phase: data.phase.present ? data.phase.value : this.phase,
      startedAtMs: data.startedAtMs.present
          ? data.startedAtMs.value
          : this.startedAtMs,
      endedAtMs: data.endedAtMs.present ? data.endedAtMs.value : this.endedAtMs,
      pausedAtMs: data.pausedAtMs.present
          ? data.pausedAtMs.value
          : this.pausedAtMs,
      pauseReason: data.pauseReason.present
          ? data.pauseReason.value
          : this.pauseReason,
      pausedTotalMs: data.pausedTotalMs.present
          ? data.pausedTotalMs.value
          : this.pausedTotalMs,
      segment: data.segment.present ? data.segment.value : this.segment,
      distanceMeters: data.distanceMeters.present
          ? data.distanceMeters.value
          : this.distanceMeters,
      pointCount: data.pointCount.present
          ? data.pointCount.value
          : this.pointCount,
      lastPointAtMs: data.lastPointAtMs.present
          ? data.lastPointAtMs.value
          : this.lastPointAtMs,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      shareState: data.shareState.present
          ? data.shareState.value
          : this.shareState,
      lastUploadedAtMs: data.lastUploadedAtMs.present
          ? data.lastUploadedAtMs.value
          : this.lastUploadedAtMs,
      originLat: data.originLat.present ? data.originLat.value : this.originLat,
      originLng: data.originLng.present ? data.originLng.value : this.originLng,
      destinationLat: data.destinationLat.present
          ? data.destinationLat.value
          : this.destinationLat,
      destinationLng: data.destinationLng.present
          ? data.destinationLng.value
          : this.destinationLng,
      plannedDistanceM: data.plannedDistanceM.present
          ? data.plannedDistanceM.value
          : this.plannedDistanceM,
      plannedDurationS: data.plannedDurationS.present
          ? data.plannedDurationS.value
          : this.plannedDurationS,
      shareWith: data.shareWith.present ? data.shareWith.value : this.shareWith,
      arrived: data.arrived.present ? data.arrived.value : this.arrived,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalTripRow(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('originLabel: $originLabel, ')
          ..write('destinationLabel: $destinationLabel, ')
          ..write('phase: $phase, ')
          ..write('startedAtMs: $startedAtMs, ')
          ..write('endedAtMs: $endedAtMs, ')
          ..write('pausedAtMs: $pausedAtMs, ')
          ..write('pauseReason: $pauseReason, ')
          ..write('pausedTotalMs: $pausedTotalMs, ')
          ..write('segment: $segment, ')
          ..write('distanceMeters: $distanceMeters, ')
          ..write('pointCount: $pointCount, ')
          ..write('lastPointAtMs: $lastPointAtMs, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('shareState: $shareState, ')
          ..write('lastUploadedAtMs: $lastUploadedAtMs, ')
          ..write('originLat: $originLat, ')
          ..write('originLng: $originLng, ')
          ..write('destinationLat: $destinationLat, ')
          ..write('destinationLng: $destinationLng, ')
          ..write('plannedDistanceM: $plannedDistanceM, ')
          ..write('plannedDurationS: $plannedDurationS, ')
          ..write('shareWith: $shareWith, ')
          ..write('arrived: $arrived')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    ownerId,
    originLabel,
    destinationLabel,
    phase,
    startedAtMs,
    endedAtMs,
    pausedAtMs,
    pauseReason,
    pausedTotalMs,
    segment,
    distanceMeters,
    pointCount,
    lastPointAtMs,
    syncStatus,
    shareState,
    lastUploadedAtMs,
    originLat,
    originLng,
    destinationLat,
    destinationLng,
    plannedDistanceM,
    plannedDurationS,
    shareWith,
    arrived,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalTripRow &&
          other.id == this.id &&
          other.ownerId == this.ownerId &&
          other.originLabel == this.originLabel &&
          other.destinationLabel == this.destinationLabel &&
          other.phase == this.phase &&
          other.startedAtMs == this.startedAtMs &&
          other.endedAtMs == this.endedAtMs &&
          other.pausedAtMs == this.pausedAtMs &&
          other.pauseReason == this.pauseReason &&
          other.pausedTotalMs == this.pausedTotalMs &&
          other.segment == this.segment &&
          other.distanceMeters == this.distanceMeters &&
          other.pointCount == this.pointCount &&
          other.lastPointAtMs == this.lastPointAtMs &&
          other.syncStatus == this.syncStatus &&
          other.shareState == this.shareState &&
          other.lastUploadedAtMs == this.lastUploadedAtMs &&
          other.originLat == this.originLat &&
          other.originLng == this.originLng &&
          other.destinationLat == this.destinationLat &&
          other.destinationLng == this.destinationLng &&
          other.plannedDistanceM == this.plannedDistanceM &&
          other.plannedDurationS == this.plannedDurationS &&
          other.shareWith == this.shareWith &&
          other.arrived == this.arrived);
}

class LocalTripsCompanion extends UpdateCompanion<LocalTripRow> {
  final Value<String> id;
  final Value<String> ownerId;
  final Value<String> originLabel;
  final Value<String> destinationLabel;
  final Value<String> phase;
  final Value<int> startedAtMs;
  final Value<int?> endedAtMs;
  final Value<int?> pausedAtMs;
  final Value<String?> pauseReason;
  final Value<int> pausedTotalMs;
  final Value<int> segment;
  final Value<double> distanceMeters;
  final Value<int> pointCount;
  final Value<int?> lastPointAtMs;
  final Value<String> syncStatus;
  final Value<String> shareState;
  final Value<int?> lastUploadedAtMs;
  final Value<double?> originLat;
  final Value<double?> originLng;
  final Value<double?> destinationLat;
  final Value<double?> destinationLng;
  final Value<double?> plannedDistanceM;
  final Value<int?> plannedDurationS;
  final Value<String?> shareWith;
  final Value<bool?> arrived;
  final Value<int> rowid;
  const LocalTripsCompanion({
    this.id = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.originLabel = const Value.absent(),
    this.destinationLabel = const Value.absent(),
    this.phase = const Value.absent(),
    this.startedAtMs = const Value.absent(),
    this.endedAtMs = const Value.absent(),
    this.pausedAtMs = const Value.absent(),
    this.pauseReason = const Value.absent(),
    this.pausedTotalMs = const Value.absent(),
    this.segment = const Value.absent(),
    this.distanceMeters = const Value.absent(),
    this.pointCount = const Value.absent(),
    this.lastPointAtMs = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.shareState = const Value.absent(),
    this.lastUploadedAtMs = const Value.absent(),
    this.originLat = const Value.absent(),
    this.originLng = const Value.absent(),
    this.destinationLat = const Value.absent(),
    this.destinationLng = const Value.absent(),
    this.plannedDistanceM = const Value.absent(),
    this.plannedDurationS = const Value.absent(),
    this.shareWith = const Value.absent(),
    this.arrived = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalTripsCompanion.insert({
    required String id,
    required String ownerId,
    required String originLabel,
    required String destinationLabel,
    required String phase,
    required int startedAtMs,
    this.endedAtMs = const Value.absent(),
    this.pausedAtMs = const Value.absent(),
    this.pauseReason = const Value.absent(),
    this.pausedTotalMs = const Value.absent(),
    this.segment = const Value.absent(),
    this.distanceMeters = const Value.absent(),
    this.pointCount = const Value.absent(),
    this.lastPointAtMs = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.shareState = const Value.absent(),
    this.lastUploadedAtMs = const Value.absent(),
    this.originLat = const Value.absent(),
    this.originLng = const Value.absent(),
    this.destinationLat = const Value.absent(),
    this.destinationLng = const Value.absent(),
    this.plannedDistanceM = const Value.absent(),
    this.plannedDurationS = const Value.absent(),
    this.shareWith = const Value.absent(),
    this.arrived = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       ownerId = Value(ownerId),
       originLabel = Value(originLabel),
       destinationLabel = Value(destinationLabel),
       phase = Value(phase),
       startedAtMs = Value(startedAtMs);
  static Insertable<LocalTripRow> custom({
    Expression<String>? id,
    Expression<String>? ownerId,
    Expression<String>? originLabel,
    Expression<String>? destinationLabel,
    Expression<String>? phase,
    Expression<int>? startedAtMs,
    Expression<int>? endedAtMs,
    Expression<int>? pausedAtMs,
    Expression<String>? pauseReason,
    Expression<int>? pausedTotalMs,
    Expression<int>? segment,
    Expression<double>? distanceMeters,
    Expression<int>? pointCount,
    Expression<int>? lastPointAtMs,
    Expression<String>? syncStatus,
    Expression<String>? shareState,
    Expression<int>? lastUploadedAtMs,
    Expression<double>? originLat,
    Expression<double>? originLng,
    Expression<double>? destinationLat,
    Expression<double>? destinationLng,
    Expression<double>? plannedDistanceM,
    Expression<int>? plannedDurationS,
    Expression<String>? shareWith,
    Expression<bool>? arrived,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerId != null) 'owner_id': ownerId,
      if (originLabel != null) 'origin_label': originLabel,
      if (destinationLabel != null) 'destination_label': destinationLabel,
      if (phase != null) 'phase': phase,
      if (startedAtMs != null) 'started_at_ms': startedAtMs,
      if (endedAtMs != null) 'ended_at_ms': endedAtMs,
      if (pausedAtMs != null) 'paused_at_ms': pausedAtMs,
      if (pauseReason != null) 'pause_reason': pauseReason,
      if (pausedTotalMs != null) 'paused_total_ms': pausedTotalMs,
      if (segment != null) 'segment': segment,
      if (distanceMeters != null) 'distance_meters': distanceMeters,
      if (pointCount != null) 'point_count': pointCount,
      if (lastPointAtMs != null) 'last_point_at_ms': lastPointAtMs,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (shareState != null) 'share_state': shareState,
      if (lastUploadedAtMs != null) 'last_uploaded_at_ms': lastUploadedAtMs,
      if (originLat != null) 'origin_lat': originLat,
      if (originLng != null) 'origin_lng': originLng,
      if (destinationLat != null) 'destination_lat': destinationLat,
      if (destinationLng != null) 'destination_lng': destinationLng,
      if (plannedDistanceM != null) 'planned_distance_m': plannedDistanceM,
      if (plannedDurationS != null) 'planned_duration_s': plannedDurationS,
      if (shareWith != null) 'share_with': shareWith,
      if (arrived != null) 'arrived': arrived,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalTripsCompanion copyWith({
    Value<String>? id,
    Value<String>? ownerId,
    Value<String>? originLabel,
    Value<String>? destinationLabel,
    Value<String>? phase,
    Value<int>? startedAtMs,
    Value<int?>? endedAtMs,
    Value<int?>? pausedAtMs,
    Value<String?>? pauseReason,
    Value<int>? pausedTotalMs,
    Value<int>? segment,
    Value<double>? distanceMeters,
    Value<int>? pointCount,
    Value<int?>? lastPointAtMs,
    Value<String>? syncStatus,
    Value<String>? shareState,
    Value<int?>? lastUploadedAtMs,
    Value<double?>? originLat,
    Value<double?>? originLng,
    Value<double?>? destinationLat,
    Value<double?>? destinationLng,
    Value<double?>? plannedDistanceM,
    Value<int?>? plannedDurationS,
    Value<String?>? shareWith,
    Value<bool?>? arrived,
    Value<int>? rowid,
  }) {
    return LocalTripsCompanion(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      originLabel: originLabel ?? this.originLabel,
      destinationLabel: destinationLabel ?? this.destinationLabel,
      phase: phase ?? this.phase,
      startedAtMs: startedAtMs ?? this.startedAtMs,
      endedAtMs: endedAtMs ?? this.endedAtMs,
      pausedAtMs: pausedAtMs ?? this.pausedAtMs,
      pauseReason: pauseReason ?? this.pauseReason,
      pausedTotalMs: pausedTotalMs ?? this.pausedTotalMs,
      segment: segment ?? this.segment,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      pointCount: pointCount ?? this.pointCount,
      lastPointAtMs: lastPointAtMs ?? this.lastPointAtMs,
      syncStatus: syncStatus ?? this.syncStatus,
      shareState: shareState ?? this.shareState,
      lastUploadedAtMs: lastUploadedAtMs ?? this.lastUploadedAtMs,
      originLat: originLat ?? this.originLat,
      originLng: originLng ?? this.originLng,
      destinationLat: destinationLat ?? this.destinationLat,
      destinationLng: destinationLng ?? this.destinationLng,
      plannedDistanceM: plannedDistanceM ?? this.plannedDistanceM,
      plannedDurationS: plannedDurationS ?? this.plannedDurationS,
      shareWith: shareWith ?? this.shareWith,
      arrived: arrived ?? this.arrived,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (originLabel.present) {
      map['origin_label'] = Variable<String>(originLabel.value);
    }
    if (destinationLabel.present) {
      map['destination_label'] = Variable<String>(destinationLabel.value);
    }
    if (phase.present) {
      map['phase'] = Variable<String>(phase.value);
    }
    if (startedAtMs.present) {
      map['started_at_ms'] = Variable<int>(startedAtMs.value);
    }
    if (endedAtMs.present) {
      map['ended_at_ms'] = Variable<int>(endedAtMs.value);
    }
    if (pausedAtMs.present) {
      map['paused_at_ms'] = Variable<int>(pausedAtMs.value);
    }
    if (pauseReason.present) {
      map['pause_reason'] = Variable<String>(pauseReason.value);
    }
    if (pausedTotalMs.present) {
      map['paused_total_ms'] = Variable<int>(pausedTotalMs.value);
    }
    if (segment.present) {
      map['segment'] = Variable<int>(segment.value);
    }
    if (distanceMeters.present) {
      map['distance_meters'] = Variable<double>(distanceMeters.value);
    }
    if (pointCount.present) {
      map['point_count'] = Variable<int>(pointCount.value);
    }
    if (lastPointAtMs.present) {
      map['last_point_at_ms'] = Variable<int>(lastPointAtMs.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (shareState.present) {
      map['share_state'] = Variable<String>(shareState.value);
    }
    if (lastUploadedAtMs.present) {
      map['last_uploaded_at_ms'] = Variable<int>(lastUploadedAtMs.value);
    }
    if (originLat.present) {
      map['origin_lat'] = Variable<double>(originLat.value);
    }
    if (originLng.present) {
      map['origin_lng'] = Variable<double>(originLng.value);
    }
    if (destinationLat.present) {
      map['destination_lat'] = Variable<double>(destinationLat.value);
    }
    if (destinationLng.present) {
      map['destination_lng'] = Variable<double>(destinationLng.value);
    }
    if (plannedDistanceM.present) {
      map['planned_distance_m'] = Variable<double>(plannedDistanceM.value);
    }
    if (plannedDurationS.present) {
      map['planned_duration_s'] = Variable<int>(plannedDurationS.value);
    }
    if (shareWith.present) {
      map['share_with'] = Variable<String>(shareWith.value);
    }
    if (arrived.present) {
      map['arrived'] = Variable<bool>(arrived.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalTripsCompanion(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('originLabel: $originLabel, ')
          ..write('destinationLabel: $destinationLabel, ')
          ..write('phase: $phase, ')
          ..write('startedAtMs: $startedAtMs, ')
          ..write('endedAtMs: $endedAtMs, ')
          ..write('pausedAtMs: $pausedAtMs, ')
          ..write('pauseReason: $pauseReason, ')
          ..write('pausedTotalMs: $pausedTotalMs, ')
          ..write('segment: $segment, ')
          ..write('distanceMeters: $distanceMeters, ')
          ..write('pointCount: $pointCount, ')
          ..write('lastPointAtMs: $lastPointAtMs, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('shareState: $shareState, ')
          ..write('lastUploadedAtMs: $lastUploadedAtMs, ')
          ..write('originLat: $originLat, ')
          ..write('originLng: $originLng, ')
          ..write('destinationLat: $destinationLat, ')
          ..write('destinationLng: $destinationLng, ')
          ..write('plannedDistanceM: $plannedDistanceM, ')
          ..write('plannedDurationS: $plannedDurationS, ')
          ..write('shareWith: $shareWith, ')
          ..write('arrived: $arrived, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalLocationPointsTable extends LocalLocationPoints
    with TableInfo<$LocalLocationPointsTable, LocalLocationPointRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalLocationPointsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tripIdMeta = const VerificationMeta('tripId');
  @override
  late final GeneratedColumn<String> tripId = GeneratedColumn<String>(
    'trip_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES local_trips (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _segmentMeta = const VerificationMeta(
    'segment',
  );
  @override
  late final GeneratedColumn<int> segment = GeneratedColumn<int>(
    'segment',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordedAtMsMeta = const VerificationMeta(
    'recordedAtMs',
  );
  @override
  late final GeneratedColumn<int> recordedAtMs = GeneratedColumn<int>(
    'recorded_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
    'lat',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lngMeta = const VerificationMeta('lng');
  @override
  late final GeneratedColumn<double> lng = GeneratedColumn<double>(
    'lng',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accuracyMMeta = const VerificationMeta(
    'accuracyM',
  );
  @override
  late final GeneratedColumn<double> accuracyM = GeneratedColumn<double>(
    'accuracy_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _altitudeMMeta = const VerificationMeta(
    'altitudeM',
  );
  @override
  late final GeneratedColumn<double> altitudeM = GeneratedColumn<double>(
    'altitude_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _speedMpsMeta = const VerificationMeta(
    'speedMps',
  );
  @override
  late final GeneratedColumn<double> speedMps = GeneratedColumn<double>(
    'speed_mps',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _headingDegMeta = const VerificationMeta(
    'headingDeg',
  );
  @override
  late final GeneratedColumn<double> headingDeg = GeneratedColumn<double>(
    'heading_deg',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isMockMeta = const VerificationMeta('isMock');
  @override
  late final GeneratedColumn<bool> isMock = GeneratedColumn<bool>(
    'is_mock',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_mock" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
    'sync_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    tripId,
    segment,
    recordedAtMs,
    lat,
    lng,
    accuracyM,
    altitudeM,
    speedMps,
    headingDeg,
    isMock,
    syncStatus,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_location_points';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalLocationPointRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('trip_id')) {
      context.handle(
        _tripIdMeta,
        tripId.isAcceptableOrUnknown(data['trip_id']!, _tripIdMeta),
      );
    } else if (isInserting) {
      context.missing(_tripIdMeta);
    }
    if (data.containsKey('segment')) {
      context.handle(
        _segmentMeta,
        segment.isAcceptableOrUnknown(data['segment']!, _segmentMeta),
      );
    } else if (isInserting) {
      context.missing(_segmentMeta);
    }
    if (data.containsKey('recorded_at_ms')) {
      context.handle(
        _recordedAtMsMeta,
        recordedAtMs.isAcceptableOrUnknown(
          data['recorded_at_ms']!,
          _recordedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recordedAtMsMeta);
    }
    if (data.containsKey('lat')) {
      context.handle(
        _latMeta,
        lat.isAcceptableOrUnknown(data['lat']!, _latMeta),
      );
    } else if (isInserting) {
      context.missing(_latMeta);
    }
    if (data.containsKey('lng')) {
      context.handle(
        _lngMeta,
        lng.isAcceptableOrUnknown(data['lng']!, _lngMeta),
      );
    } else if (isInserting) {
      context.missing(_lngMeta);
    }
    if (data.containsKey('accuracy_m')) {
      context.handle(
        _accuracyMMeta,
        accuracyM.isAcceptableOrUnknown(data['accuracy_m']!, _accuracyMMeta),
      );
    } else if (isInserting) {
      context.missing(_accuracyMMeta);
    }
    if (data.containsKey('altitude_m')) {
      context.handle(
        _altitudeMMeta,
        altitudeM.isAcceptableOrUnknown(data['altitude_m']!, _altitudeMMeta),
      );
    }
    if (data.containsKey('speed_mps')) {
      context.handle(
        _speedMpsMeta,
        speedMps.isAcceptableOrUnknown(data['speed_mps']!, _speedMpsMeta),
      );
    }
    if (data.containsKey('heading_deg')) {
      context.handle(
        _headingDegMeta,
        headingDeg.isAcceptableOrUnknown(data['heading_deg']!, _headingDegMeta),
      );
    }
    if (data.containsKey('is_mock')) {
      context.handle(
        _isMockMeta,
        isMock.isAcceptableOrUnknown(data['is_mock']!, _isMockMeta),
      );
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalLocationPointRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalLocationPointRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      tripId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}trip_id'],
      )!,
      segment: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}segment'],
      )!,
      recordedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}recorded_at_ms'],
      )!,
      lat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lat'],
      )!,
      lng: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lng'],
      )!,
      accuracyM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accuracy_m'],
      )!,
      altitudeM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}altitude_m'],
      ),
      speedMps: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}speed_mps'],
      ),
      headingDeg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}heading_deg'],
      ),
      isMock: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_mock'],
      )!,
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_status'],
      )!,
    );
  }

  @override
  $LocalLocationPointsTable createAlias(String alias) {
    return $LocalLocationPointsTable(attachedDatabase, alias);
  }
}

class LocalLocationPointRow extends DataClass
    implements Insertable<LocalLocationPointRow> {
  /// Client-generated UUID v7; the primary key makes re-inserts no-ops, which
  /// is what prevents duplicate uploads later.
  final String id;
  final String tripId;
  final int segment;

  /// Device time of the fix, UTC epoch ms.
  final int recordedAtMs;
  final double lat;
  final double lng;
  final double accuracyM;
  final double? altitudeM;
  final double? speedMps;
  final double? headingDeg;
  final bool isMock;

  /// Upload state: `pending`, `synced` (the server confirmed this id) or
  /// `rejected` (the server refused it as invalid; never re-sent).
  final String syncStatus;
  const LocalLocationPointRow({
    required this.id,
    required this.tripId,
    required this.segment,
    required this.recordedAtMs,
    required this.lat,
    required this.lng,
    required this.accuracyM,
    this.altitudeM,
    this.speedMps,
    this.headingDeg,
    required this.isMock,
    required this.syncStatus,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['trip_id'] = Variable<String>(tripId);
    map['segment'] = Variable<int>(segment);
    map['recorded_at_ms'] = Variable<int>(recordedAtMs);
    map['lat'] = Variable<double>(lat);
    map['lng'] = Variable<double>(lng);
    map['accuracy_m'] = Variable<double>(accuracyM);
    if (!nullToAbsent || altitudeM != null) {
      map['altitude_m'] = Variable<double>(altitudeM);
    }
    if (!nullToAbsent || speedMps != null) {
      map['speed_mps'] = Variable<double>(speedMps);
    }
    if (!nullToAbsent || headingDeg != null) {
      map['heading_deg'] = Variable<double>(headingDeg);
    }
    map['is_mock'] = Variable<bool>(isMock);
    map['sync_status'] = Variable<String>(syncStatus);
    return map;
  }

  LocalLocationPointsCompanion toCompanion(bool nullToAbsent) {
    return LocalLocationPointsCompanion(
      id: Value(id),
      tripId: Value(tripId),
      segment: Value(segment),
      recordedAtMs: Value(recordedAtMs),
      lat: Value(lat),
      lng: Value(lng),
      accuracyM: Value(accuracyM),
      altitudeM: altitudeM == null && nullToAbsent
          ? const Value.absent()
          : Value(altitudeM),
      speedMps: speedMps == null && nullToAbsent
          ? const Value.absent()
          : Value(speedMps),
      headingDeg: headingDeg == null && nullToAbsent
          ? const Value.absent()
          : Value(headingDeg),
      isMock: Value(isMock),
      syncStatus: Value(syncStatus),
    );
  }

  factory LocalLocationPointRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalLocationPointRow(
      id: serializer.fromJson<String>(json['id']),
      tripId: serializer.fromJson<String>(json['tripId']),
      segment: serializer.fromJson<int>(json['segment']),
      recordedAtMs: serializer.fromJson<int>(json['recordedAtMs']),
      lat: serializer.fromJson<double>(json['lat']),
      lng: serializer.fromJson<double>(json['lng']),
      accuracyM: serializer.fromJson<double>(json['accuracyM']),
      altitudeM: serializer.fromJson<double?>(json['altitudeM']),
      speedMps: serializer.fromJson<double?>(json['speedMps']),
      headingDeg: serializer.fromJson<double?>(json['headingDeg']),
      isMock: serializer.fromJson<bool>(json['isMock']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'tripId': serializer.toJson<String>(tripId),
      'segment': serializer.toJson<int>(segment),
      'recordedAtMs': serializer.toJson<int>(recordedAtMs),
      'lat': serializer.toJson<double>(lat),
      'lng': serializer.toJson<double>(lng),
      'accuracyM': serializer.toJson<double>(accuracyM),
      'altitudeM': serializer.toJson<double?>(altitudeM),
      'speedMps': serializer.toJson<double?>(speedMps),
      'headingDeg': serializer.toJson<double?>(headingDeg),
      'isMock': serializer.toJson<bool>(isMock),
      'syncStatus': serializer.toJson<String>(syncStatus),
    };
  }

  LocalLocationPointRow copyWith({
    String? id,
    String? tripId,
    int? segment,
    int? recordedAtMs,
    double? lat,
    double? lng,
    double? accuracyM,
    Value<double?> altitudeM = const Value.absent(),
    Value<double?> speedMps = const Value.absent(),
    Value<double?> headingDeg = const Value.absent(),
    bool? isMock,
    String? syncStatus,
  }) => LocalLocationPointRow(
    id: id ?? this.id,
    tripId: tripId ?? this.tripId,
    segment: segment ?? this.segment,
    recordedAtMs: recordedAtMs ?? this.recordedAtMs,
    lat: lat ?? this.lat,
    lng: lng ?? this.lng,
    accuracyM: accuracyM ?? this.accuracyM,
    altitudeM: altitudeM.present ? altitudeM.value : this.altitudeM,
    speedMps: speedMps.present ? speedMps.value : this.speedMps,
    headingDeg: headingDeg.present ? headingDeg.value : this.headingDeg,
    isMock: isMock ?? this.isMock,
    syncStatus: syncStatus ?? this.syncStatus,
  );
  LocalLocationPointRow copyWithCompanion(LocalLocationPointsCompanion data) {
    return LocalLocationPointRow(
      id: data.id.present ? data.id.value : this.id,
      tripId: data.tripId.present ? data.tripId.value : this.tripId,
      segment: data.segment.present ? data.segment.value : this.segment,
      recordedAtMs: data.recordedAtMs.present
          ? data.recordedAtMs.value
          : this.recordedAtMs,
      lat: data.lat.present ? data.lat.value : this.lat,
      lng: data.lng.present ? data.lng.value : this.lng,
      accuracyM: data.accuracyM.present ? data.accuracyM.value : this.accuracyM,
      altitudeM: data.altitudeM.present ? data.altitudeM.value : this.altitudeM,
      speedMps: data.speedMps.present ? data.speedMps.value : this.speedMps,
      headingDeg: data.headingDeg.present
          ? data.headingDeg.value
          : this.headingDeg,
      isMock: data.isMock.present ? data.isMock.value : this.isMock,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalLocationPointRow(')
          ..write('id: $id, ')
          ..write('tripId: $tripId, ')
          ..write('segment: $segment, ')
          ..write('recordedAtMs: $recordedAtMs, ')
          ..write('lat: $lat, ')
          ..write('lng: $lng, ')
          ..write('accuracyM: $accuracyM, ')
          ..write('altitudeM: $altitudeM, ')
          ..write('speedMps: $speedMps, ')
          ..write('headingDeg: $headingDeg, ')
          ..write('isMock: $isMock, ')
          ..write('syncStatus: $syncStatus')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    tripId,
    segment,
    recordedAtMs,
    lat,
    lng,
    accuracyM,
    altitudeM,
    speedMps,
    headingDeg,
    isMock,
    syncStatus,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalLocationPointRow &&
          other.id == this.id &&
          other.tripId == this.tripId &&
          other.segment == this.segment &&
          other.recordedAtMs == this.recordedAtMs &&
          other.lat == this.lat &&
          other.lng == this.lng &&
          other.accuracyM == this.accuracyM &&
          other.altitudeM == this.altitudeM &&
          other.speedMps == this.speedMps &&
          other.headingDeg == this.headingDeg &&
          other.isMock == this.isMock &&
          other.syncStatus == this.syncStatus);
}

class LocalLocationPointsCompanion
    extends UpdateCompanion<LocalLocationPointRow> {
  final Value<String> id;
  final Value<String> tripId;
  final Value<int> segment;
  final Value<int> recordedAtMs;
  final Value<double> lat;
  final Value<double> lng;
  final Value<double> accuracyM;
  final Value<double?> altitudeM;
  final Value<double?> speedMps;
  final Value<double?> headingDeg;
  final Value<bool> isMock;
  final Value<String> syncStatus;
  final Value<int> rowid;
  const LocalLocationPointsCompanion({
    this.id = const Value.absent(),
    this.tripId = const Value.absent(),
    this.segment = const Value.absent(),
    this.recordedAtMs = const Value.absent(),
    this.lat = const Value.absent(),
    this.lng = const Value.absent(),
    this.accuracyM = const Value.absent(),
    this.altitudeM = const Value.absent(),
    this.speedMps = const Value.absent(),
    this.headingDeg = const Value.absent(),
    this.isMock = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalLocationPointsCompanion.insert({
    required String id,
    required String tripId,
    required int segment,
    required int recordedAtMs,
    required double lat,
    required double lng,
    required double accuracyM,
    this.altitudeM = const Value.absent(),
    this.speedMps = const Value.absent(),
    this.headingDeg = const Value.absent(),
    this.isMock = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       tripId = Value(tripId),
       segment = Value(segment),
       recordedAtMs = Value(recordedAtMs),
       lat = Value(lat),
       lng = Value(lng),
       accuracyM = Value(accuracyM);
  static Insertable<LocalLocationPointRow> custom({
    Expression<String>? id,
    Expression<String>? tripId,
    Expression<int>? segment,
    Expression<int>? recordedAtMs,
    Expression<double>? lat,
    Expression<double>? lng,
    Expression<double>? accuracyM,
    Expression<double>? altitudeM,
    Expression<double>? speedMps,
    Expression<double>? headingDeg,
    Expression<bool>? isMock,
    Expression<String>? syncStatus,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (tripId != null) 'trip_id': tripId,
      if (segment != null) 'segment': segment,
      if (recordedAtMs != null) 'recorded_at_ms': recordedAtMs,
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
      if (accuracyM != null) 'accuracy_m': accuracyM,
      if (altitudeM != null) 'altitude_m': altitudeM,
      if (speedMps != null) 'speed_mps': speedMps,
      if (headingDeg != null) 'heading_deg': headingDeg,
      if (isMock != null) 'is_mock': isMock,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalLocationPointsCompanion copyWith({
    Value<String>? id,
    Value<String>? tripId,
    Value<int>? segment,
    Value<int>? recordedAtMs,
    Value<double>? lat,
    Value<double>? lng,
    Value<double>? accuracyM,
    Value<double?>? altitudeM,
    Value<double?>? speedMps,
    Value<double?>? headingDeg,
    Value<bool>? isMock,
    Value<String>? syncStatus,
    Value<int>? rowid,
  }) {
    return LocalLocationPointsCompanion(
      id: id ?? this.id,
      tripId: tripId ?? this.tripId,
      segment: segment ?? this.segment,
      recordedAtMs: recordedAtMs ?? this.recordedAtMs,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      accuracyM: accuracyM ?? this.accuracyM,
      altitudeM: altitudeM ?? this.altitudeM,
      speedMps: speedMps ?? this.speedMps,
      headingDeg: headingDeg ?? this.headingDeg,
      isMock: isMock ?? this.isMock,
      syncStatus: syncStatus ?? this.syncStatus,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (tripId.present) {
      map['trip_id'] = Variable<String>(tripId.value);
    }
    if (segment.present) {
      map['segment'] = Variable<int>(segment.value);
    }
    if (recordedAtMs.present) {
      map['recorded_at_ms'] = Variable<int>(recordedAtMs.value);
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (lng.present) {
      map['lng'] = Variable<double>(lng.value);
    }
    if (accuracyM.present) {
      map['accuracy_m'] = Variable<double>(accuracyM.value);
    }
    if (altitudeM.present) {
      map['altitude_m'] = Variable<double>(altitudeM.value);
    }
    if (speedMps.present) {
      map['speed_mps'] = Variable<double>(speedMps.value);
    }
    if (headingDeg.present) {
      map['heading_deg'] = Variable<double>(headingDeg.value);
    }
    if (isMock.present) {
      map['is_mock'] = Variable<bool>(isMock.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalLocationPointsCompanion(')
          ..write('id: $id, ')
          ..write('tripId: $tripId, ')
          ..write('segment: $segment, ')
          ..write('recordedAtMs: $recordedAtMs, ')
          ..write('lat: $lat, ')
          ..write('lng: $lng, ')
          ..write('accuracyM: $accuracyM, ')
          ..write('altitudeM: $altitudeM, ')
          ..write('speedMps: $speedMps, ')
          ..write('headingDeg: $headingDeg, ')
          ..write('isMock: $isMock, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $KeyValueEntriesTable keyValueEntries = $KeyValueEntriesTable(
    this,
  );
  late final $LocalTripsTable localTrips = $LocalTripsTable(this);
  late final $LocalLocationPointsTable localLocationPoints =
      $LocalLocationPointsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    keyValueEntries,
    localTrips,
    localLocationPoints,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'local_trips',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('local_location_points', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$KeyValueEntriesTableCreateCompanionBuilder =
    KeyValueEntriesCompanion Function({
      required String key,
      required String value,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$KeyValueEntriesTableUpdateCompanionBuilder =
    KeyValueEntriesCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$KeyValueEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $KeyValueEntriesTable> {
  $$KeyValueEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$KeyValueEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $KeyValueEntriesTable> {
  $$KeyValueEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$KeyValueEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $KeyValueEntriesTable> {
  $$KeyValueEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$KeyValueEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $KeyValueEntriesTable,
          KeyValueEntry,
          $$KeyValueEntriesTableFilterComposer,
          $$KeyValueEntriesTableOrderingComposer,
          $$KeyValueEntriesTableAnnotationComposer,
          $$KeyValueEntriesTableCreateCompanionBuilder,
          $$KeyValueEntriesTableUpdateCompanionBuilder,
          (
            KeyValueEntry,
            BaseReferences<_$AppDatabase, $KeyValueEntriesTable, KeyValueEntry>,
          ),
          KeyValueEntry,
          PrefetchHooks Function()
        > {
  $$KeyValueEntriesTableTableManager(
    _$AppDatabase db,
    $KeyValueEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KeyValueEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KeyValueEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KeyValueEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => KeyValueEntriesCompanion(
                key: key,
                value: value,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => KeyValueEntriesCompanion.insert(
                key: key,
                value: value,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$KeyValueEntriesTable, KeyValueEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $KeyValueEntriesTable,
                    KeyValueEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$KeyValueEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $KeyValueEntriesTable,
      KeyValueEntry,
      $$KeyValueEntriesTableFilterComposer,
      $$KeyValueEntriesTableOrderingComposer,
      $$KeyValueEntriesTableAnnotationComposer,
      $$KeyValueEntriesTableCreateCompanionBuilder,
      $$KeyValueEntriesTableUpdateCompanionBuilder,
      (
        KeyValueEntry,
        BaseReferences<_$AppDatabase, $KeyValueEntriesTable, KeyValueEntry>,
      ),
      KeyValueEntry,
      PrefetchHooks Function()
    >;
typedef $$LocalTripsTableCreateCompanionBuilder = LocalTripsCompanion Function({
  required String id,
  required String ownerId,
  required String originLabel,
  required String destinationLabel,
  required String phase,
  required int startedAtMs,
  Value<int?> endedAtMs,
  Value<int?> pausedAtMs,
  Value<String?> pauseReason,
  Value<int> pausedTotalMs,
  Value<int> segment,
  Value<double> distanceMeters,
  Value<int> pointCount,
  Value<int?> lastPointAtMs,
  Value<String> syncStatus,
  Value<String> shareState,
  Value<int?> lastUploadedAtMs,
  Value<double?> originLat,
  Value<double?> originLng,
  Value<double?> destinationLat,
  Value<double?> destinationLng,
  Value<double?> plannedDistanceM,
  Value<int?> plannedDurationS,
  Value<String?> shareWith,
  Value<bool?> arrived,
  Value<int> rowid,
});
typedef $$LocalTripsTableUpdateCompanionBuilder = LocalTripsCompanion Function({
  Value<String> id,
  Value<String> ownerId,
  Value<String> originLabel,
  Value<String> destinationLabel,
  Value<String> phase,
  Value<int> startedAtMs,
  Value<int?> endedAtMs,
  Value<int?> pausedAtMs,
  Value<String?> pauseReason,
  Value<int> pausedTotalMs,
  Value<int> segment,
  Value<double> distanceMeters,
  Value<int> pointCount,
  Value<int?> lastPointAtMs,
  Value<String> syncStatus,
  Value<String> shareState,
  Value<int?> lastUploadedAtMs,
  Value<double?> originLat,
  Value<double?> originLng,
  Value<double?> destinationLat,
  Value<double?> destinationLng,
  Value<double?> plannedDistanceM,
  Value<int?> plannedDurationS,
  Value<String?> shareWith,
  Value<bool?> arrived,
  Value<int> rowid,
});

final class $$LocalTripsTableReferences
    extends BaseReferences<_$AppDatabase, $LocalTripsTable, LocalTripRow> {
  $$LocalTripsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<
    $LocalLocationPointsTable,
    List<LocalLocationPointRow>
  >
  _localLocationPointsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.localLocationPoints,
        aliasName: 'local_trips__id__local_location_points__trip_id',
      );

  $$LocalLocationPointsTableProcessedTableManager get localLocationPointsRefs {
    final manager = $$LocalLocationPointsTableTableManager(
      $_db,
      $_db.localLocationPoints,
    ).filter((f) => f.tripId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _localLocationPointsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LocalTripsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalTripsTable> {
  $$LocalTripsTableFilterComposer({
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

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originLabel => $composableBuilder(
    column: $table.originLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get destinationLabel => $composableBuilder(
    column: $table.destinationLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get phase => $composableBuilder(
    column: $table.phase,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endedAtMs => $composableBuilder(
    column: $table.endedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pausedAtMs => $composableBuilder(
    column: $table.pausedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pauseReason => $composableBuilder(
    column: $table.pauseReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pausedTotalMs => $composableBuilder(
    column: $table.pausedTotalMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get segment => $composableBuilder(
    column: $table.segment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceMeters => $composableBuilder(
    column: $table.distanceMeters,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pointCount => $composableBuilder(
    column: $table.pointCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastPointAtMs => $composableBuilder(
    column: $table.lastPointAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get shareState => $composableBuilder(
    column: $table.shareState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastUploadedAtMs => $composableBuilder(
    column: $table.lastUploadedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get originLat => $composableBuilder(
    column: $table.originLat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get originLng => $composableBuilder(
    column: $table.originLng,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get destinationLat => $composableBuilder(
    column: $table.destinationLat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get destinationLng => $composableBuilder(
    column: $table.destinationLng,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get plannedDistanceM => $composableBuilder(
    column: $table.plannedDistanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get plannedDurationS => $composableBuilder(
    column: $table.plannedDurationS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get shareWith => $composableBuilder(
    column: $table.shareWith,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get arrived => $composableBuilder(
    column: $table.arrived,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> localLocationPointsRefs(
    Expression<bool> Function($$LocalLocationPointsTableFilterComposer f) f,
  ) {
    final $$LocalLocationPointsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.localLocationPoints,
      getReferencedColumn: (t) => t.tripId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalLocationPointsTableFilterComposer(
            $db: $db,
            $table: $db.localLocationPoints,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LocalTripsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalTripsTable> {
  $$LocalTripsTableOrderingComposer({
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

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originLabel => $composableBuilder(
    column: $table.originLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get destinationLabel => $composableBuilder(
    column: $table.destinationLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get phase => $composableBuilder(
    column: $table.phase,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endedAtMs => $composableBuilder(
    column: $table.endedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pausedAtMs => $composableBuilder(
    column: $table.pausedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pauseReason => $composableBuilder(
    column: $table.pauseReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pausedTotalMs => $composableBuilder(
    column: $table.pausedTotalMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get segment => $composableBuilder(
    column: $table.segment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceMeters => $composableBuilder(
    column: $table.distanceMeters,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pointCount => $composableBuilder(
    column: $table.pointCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastPointAtMs => $composableBuilder(
    column: $table.lastPointAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get shareState => $composableBuilder(
    column: $table.shareState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastUploadedAtMs => $composableBuilder(
    column: $table.lastUploadedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get originLat => $composableBuilder(
    column: $table.originLat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get originLng => $composableBuilder(
    column: $table.originLng,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get destinationLat => $composableBuilder(
    column: $table.destinationLat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get destinationLng => $composableBuilder(
    column: $table.destinationLng,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get plannedDistanceM => $composableBuilder(
    column: $table.plannedDistanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get plannedDurationS => $composableBuilder(
    column: $table.plannedDurationS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get shareWith => $composableBuilder(
    column: $table.shareWith,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get arrived => $composableBuilder(
    column: $table.arrived,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalTripsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalTripsTable> {
  $$LocalTripsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get originLabel => $composableBuilder(
    column: $table.originLabel,
    builder: (column) => column,
  );

  GeneratedColumn<String> get destinationLabel => $composableBuilder(
    column: $table.destinationLabel,
    builder: (column) => column,
  );

  GeneratedColumn<String> get phase =>
      $composableBuilder(column: $table.phase, builder: (column) => column);

  GeneratedColumn<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get endedAtMs =>
      $composableBuilder(column: $table.endedAtMs, builder: (column) => column);

  GeneratedColumn<int> get pausedAtMs => $composableBuilder(
    column: $table.pausedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pauseReason => $composableBuilder(
    column: $table.pauseReason,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pausedTotalMs => $composableBuilder(
    column: $table.pausedTotalMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get segment =>
      $composableBuilder(column: $table.segment, builder: (column) => column);

  GeneratedColumn<double> get distanceMeters => $composableBuilder(
    column: $table.distanceMeters,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pointCount => $composableBuilder(
    column: $table.pointCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastPointAtMs => $composableBuilder(
    column: $table.lastPointAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<String> get shareState => $composableBuilder(
    column: $table.shareState,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastUploadedAtMs => $composableBuilder(
    column: $table.lastUploadedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<double> get originLat =>
      $composableBuilder(column: $table.originLat, builder: (column) => column);

  GeneratedColumn<double> get originLng =>
      $composableBuilder(column: $table.originLng, builder: (column) => column);

  GeneratedColumn<double> get destinationLat => $composableBuilder(
    column: $table.destinationLat,
    builder: (column) => column,
  );

  GeneratedColumn<double> get destinationLng => $composableBuilder(
    column: $table.destinationLng,
    builder: (column) => column,
  );

  GeneratedColumn<double> get plannedDistanceM => $composableBuilder(
    column: $table.plannedDistanceM,
    builder: (column) => column,
  );

  GeneratedColumn<int> get plannedDurationS => $composableBuilder(
    column: $table.plannedDurationS,
    builder: (column) => column,
  );

  GeneratedColumn<String> get shareWith =>
      $composableBuilder(column: $table.shareWith, builder: (column) => column);

  GeneratedColumn<bool> get arrived =>
      $composableBuilder(column: $table.arrived, builder: (column) => column);

  Expression<T> localLocationPointsRefs<T extends Object>(
    Expression<T> Function($$LocalLocationPointsTableAnnotationComposer a) f,
  ) {
    final $$LocalLocationPointsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.localLocationPoints,
          getReferencedColumn: (t) => t.tripId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalLocationPointsTableAnnotationComposer(
                $db: $db,
                $table: $db.localLocationPoints,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$LocalTripsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalTripsTable,
          LocalTripRow,
          $$LocalTripsTableFilterComposer,
          $$LocalTripsTableOrderingComposer,
          $$LocalTripsTableAnnotationComposer,
          $$LocalTripsTableCreateCompanionBuilder,
          $$LocalTripsTableUpdateCompanionBuilder,
          (LocalTripRow, $$LocalTripsTableReferences),
          LocalTripRow,
          PrefetchHooks Function({bool localLocationPointsRefs})
        > {
  $$LocalTripsTableTableManager(_$AppDatabase db, $LocalTripsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalTripsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalTripsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalTripsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> ownerId = const Value.absent(),
                Value<String> originLabel = const Value.absent(),
                Value<String> destinationLabel = const Value.absent(),
                Value<String> phase = const Value.absent(),
                Value<int> startedAtMs = const Value.absent(),
                Value<int?> endedAtMs = const Value.absent(),
                Value<int?> pausedAtMs = const Value.absent(),
                Value<String?> pauseReason = const Value.absent(),
                Value<int> pausedTotalMs = const Value.absent(),
                Value<int> segment = const Value.absent(),
                Value<double> distanceMeters = const Value.absent(),
                Value<int> pointCount = const Value.absent(),
                Value<int?> lastPointAtMs = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<String> shareState = const Value.absent(),
                Value<int?> lastUploadedAtMs = const Value.absent(),
                Value<double?> originLat = const Value.absent(),
                Value<double?> originLng = const Value.absent(),
                Value<double?> destinationLat = const Value.absent(),
                Value<double?> destinationLng = const Value.absent(),
                Value<double?> plannedDistanceM = const Value.absent(),
                Value<int?> plannedDurationS = const Value.absent(),
                Value<String?> shareWith = const Value.absent(),
                Value<bool?> arrived = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalTripsCompanion(
                id: id,
                ownerId: ownerId,
                originLabel: originLabel,
                destinationLabel: destinationLabel,
                phase: phase,
                startedAtMs: startedAtMs,
                endedAtMs: endedAtMs,
                pausedAtMs: pausedAtMs,
                pauseReason: pauseReason,
                pausedTotalMs: pausedTotalMs,
                segment: segment,
                distanceMeters: distanceMeters,
                pointCount: pointCount,
                lastPointAtMs: lastPointAtMs,
                syncStatus: syncStatus,
                shareState: shareState,
                lastUploadedAtMs: lastUploadedAtMs,
                originLat: originLat,
                originLng: originLng,
                destinationLat: destinationLat,
                destinationLng: destinationLng,
                plannedDistanceM: plannedDistanceM,
                plannedDurationS: plannedDurationS,
                shareWith: shareWith,
                arrived: arrived,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String ownerId,
                required String originLabel,
                required String destinationLabel,
                required String phase,
                required int startedAtMs,
                Value<int?> endedAtMs = const Value.absent(),
                Value<int?> pausedAtMs = const Value.absent(),
                Value<String?> pauseReason = const Value.absent(),
                Value<int> pausedTotalMs = const Value.absent(),
                Value<int> segment = const Value.absent(),
                Value<double> distanceMeters = const Value.absent(),
                Value<int> pointCount = const Value.absent(),
                Value<int?> lastPointAtMs = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<String> shareState = const Value.absent(),
                Value<int?> lastUploadedAtMs = const Value.absent(),
                Value<double?> originLat = const Value.absent(),
                Value<double?> originLng = const Value.absent(),
                Value<double?> destinationLat = const Value.absent(),
                Value<double?> destinationLng = const Value.absent(),
                Value<double?> plannedDistanceM = const Value.absent(),
                Value<int?> plannedDurationS = const Value.absent(),
                Value<String?> shareWith = const Value.absent(),
                Value<bool?> arrived = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalTripsCompanion.insert(
                id: id,
                ownerId: ownerId,
                originLabel: originLabel,
                destinationLabel: destinationLabel,
                phase: phase,
                startedAtMs: startedAtMs,
                endedAtMs: endedAtMs,
                pausedAtMs: pausedAtMs,
                pauseReason: pauseReason,
                pausedTotalMs: pausedTotalMs,
                segment: segment,
                distanceMeters: distanceMeters,
                pointCount: pointCount,
                lastPointAtMs: lastPointAtMs,
                syncStatus: syncStatus,
                shareState: shareState,
                lastUploadedAtMs: lastUploadedAtMs,
                originLat: originLat,
                originLng: originLng,
                destinationLat: destinationLat,
                destinationLng: destinationLng,
                plannedDistanceM: plannedDistanceM,
                plannedDurationS: plannedDurationS,
                shareWith: shareWith,
                arrived: arrived,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalTripsTable, LocalTripRow>(table),
                  $$LocalTripsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({localLocationPointsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (localLocationPointsRefs) db.localLocationPoints,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (localLocationPointsRefs)
                    await $_getPrefetchedDataByColumns<
                      LocalTripRow,
                      $LocalTripsTable,
                      LocalLocationPointRow,
                      $LocalLocationPointsTable
                    >(
                      currentTable: table,
                      referencedTable: $$LocalTripsTableReferences
                          ._localLocationPointsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$LocalTripsTableReferences(
                            db,
                            table,
                            p0,
                          ).localLocationPointsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'trip_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$LocalTripsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalTripsTable,
      LocalTripRow,
      $$LocalTripsTableFilterComposer,
      $$LocalTripsTableOrderingComposer,
      $$LocalTripsTableAnnotationComposer,
      $$LocalTripsTableCreateCompanionBuilder,
      $$LocalTripsTableUpdateCompanionBuilder,
      (LocalTripRow, $$LocalTripsTableReferences),
      LocalTripRow,
      PrefetchHooks Function({bool localLocationPointsRefs})
    >;
typedef $$LocalLocationPointsTableCreateCompanionBuilder =
    LocalLocationPointsCompanion Function({
      required String id,
      required String tripId,
      required int segment,
      required int recordedAtMs,
      required double lat,
      required double lng,
      required double accuracyM,
      Value<double?> altitudeM,
      Value<double?> speedMps,
      Value<double?> headingDeg,
      Value<bool> isMock,
      Value<String> syncStatus,
      Value<int> rowid,
    });
typedef $$LocalLocationPointsTableUpdateCompanionBuilder =
    LocalLocationPointsCompanion Function({
      Value<String> id,
      Value<String> tripId,
      Value<int> segment,
      Value<int> recordedAtMs,
      Value<double> lat,
      Value<double> lng,
      Value<double> accuracyM,
      Value<double?> altitudeM,
      Value<double?> speedMps,
      Value<double?> headingDeg,
      Value<bool> isMock,
      Value<String> syncStatus,
      Value<int> rowid,
    });

final class $$LocalLocationPointsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $LocalLocationPointsTable,
          LocalLocationPointRow
        > {
  $$LocalLocationPointsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $LocalTripsTable _tripIdTable(_$AppDatabase db) => db.localTrips
      .createAlias('local_location_points__trip_id__local_trips__id');

  $$LocalTripsTableProcessedTableManager get tripId {
    final $_column = $_itemColumn<String>('trip_id')!;

    final manager = $$LocalTripsTableTableManager(
      $_db,
      $_db.localTrips,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_tripIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LocalLocationPointsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalLocationPointsTable> {
  $$LocalLocationPointsTableFilterComposer({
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

  ColumnFilters<int> get segment => $composableBuilder(
    column: $table.segment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get recordedAtMs => $composableBuilder(
    column: $table.recordedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lng => $composableBuilder(
    column: $table.lng,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accuracyM => $composableBuilder(
    column: $table.accuracyM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get altitudeM => $composableBuilder(
    column: $table.altitudeM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get speedMps => $composableBuilder(
    column: $table.speedMps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get headingDeg => $composableBuilder(
    column: $table.headingDeg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isMock => $composableBuilder(
    column: $table.isMock,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  $$LocalTripsTableFilterComposer get tripId {
    final $$LocalTripsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tripId,
      referencedTable: $db.localTrips,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalTripsTableFilterComposer(
            $db: $db,
            $table: $db.localTrips,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalLocationPointsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalLocationPointsTable> {
  $$LocalLocationPointsTableOrderingComposer({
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

  ColumnOrderings<int> get segment => $composableBuilder(
    column: $table.segment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get recordedAtMs => $composableBuilder(
    column: $table.recordedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lng => $composableBuilder(
    column: $table.lng,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accuracyM => $composableBuilder(
    column: $table.accuracyM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get altitudeM => $composableBuilder(
    column: $table.altitudeM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get speedMps => $composableBuilder(
    column: $table.speedMps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get headingDeg => $composableBuilder(
    column: $table.headingDeg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isMock => $composableBuilder(
    column: $table.isMock,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  $$LocalTripsTableOrderingComposer get tripId {
    final $$LocalTripsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tripId,
      referencedTable: $db.localTrips,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalTripsTableOrderingComposer(
            $db: $db,
            $table: $db.localTrips,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalLocationPointsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalLocationPointsTable> {
  $$LocalLocationPointsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get segment =>
      $composableBuilder(column: $table.segment, builder: (column) => column);

  GeneratedColumn<int> get recordedAtMs => $composableBuilder(
    column: $table.recordedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<double> get lng =>
      $composableBuilder(column: $table.lng, builder: (column) => column);

  GeneratedColumn<double> get accuracyM =>
      $composableBuilder(column: $table.accuracyM, builder: (column) => column);

  GeneratedColumn<double> get altitudeM =>
      $composableBuilder(column: $table.altitudeM, builder: (column) => column);

  GeneratedColumn<double> get speedMps =>
      $composableBuilder(column: $table.speedMps, builder: (column) => column);

  GeneratedColumn<double> get headingDeg => $composableBuilder(
    column: $table.headingDeg,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isMock =>
      $composableBuilder(column: $table.isMock, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  $$LocalTripsTableAnnotationComposer get tripId {
    final $$LocalTripsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tripId,
      referencedTable: $db.localTrips,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalTripsTableAnnotationComposer(
            $db: $db,
            $table: $db.localTrips,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalLocationPointsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalLocationPointsTable,
          LocalLocationPointRow,
          $$LocalLocationPointsTableFilterComposer,
          $$LocalLocationPointsTableOrderingComposer,
          $$LocalLocationPointsTableAnnotationComposer,
          $$LocalLocationPointsTableCreateCompanionBuilder,
          $$LocalLocationPointsTableUpdateCompanionBuilder,
          (LocalLocationPointRow, $$LocalLocationPointsTableReferences),
          LocalLocationPointRow,
          PrefetchHooks Function({bool tripId})
        > {
  $$LocalLocationPointsTableTableManager(
    _$AppDatabase db,
    $LocalLocationPointsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalLocationPointsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalLocationPointsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalLocationPointsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> tripId = const Value.absent(),
                Value<int> segment = const Value.absent(),
                Value<int> recordedAtMs = const Value.absent(),
                Value<double> lat = const Value.absent(),
                Value<double> lng = const Value.absent(),
                Value<double> accuracyM = const Value.absent(),
                Value<double?> altitudeM = const Value.absent(),
                Value<double?> speedMps = const Value.absent(),
                Value<double?> headingDeg = const Value.absent(),
                Value<bool> isMock = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalLocationPointsCompanion(
                id: id,
                tripId: tripId,
                segment: segment,
                recordedAtMs: recordedAtMs,
                lat: lat,
                lng: lng,
                accuracyM: accuracyM,
                altitudeM: altitudeM,
                speedMps: speedMps,
                headingDeg: headingDeg,
                isMock: isMock,
                syncStatus: syncStatus,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String tripId,
                required int segment,
                required int recordedAtMs,
                required double lat,
                required double lng,
                required double accuracyM,
                Value<double?> altitudeM = const Value.absent(),
                Value<double?> speedMps = const Value.absent(),
                Value<double?> headingDeg = const Value.absent(),
                Value<bool> isMock = const Value.absent(),
                Value<String> syncStatus = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalLocationPointsCompanion.insert(
                id: id,
                tripId: tripId,
                segment: segment,
                recordedAtMs: recordedAtMs,
                lat: lat,
                lng: lng,
                accuracyM: accuracyM,
                altitudeM: altitudeM,
                speedMps: speedMps,
                headingDeg: headingDeg,
                isMock: isMock,
                syncStatus: syncStatus,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalLocationPointsTable, LocalLocationPointRow>(
                    table,
                  ),
                  $$LocalLocationPointsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({tripId = false}) {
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
                    if (tripId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.tripId,
                        referencedTable: $$LocalLocationPointsTableReferences
                            ._tripIdTable(db),
                        referencedColumn: $$LocalLocationPointsTableReferences
                            ._tripIdTable(db)
                            .id,
                      ) as T;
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

typedef $$LocalLocationPointsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalLocationPointsTable,
      LocalLocationPointRow,
      $$LocalLocationPointsTableFilterComposer,
      $$LocalLocationPointsTableOrderingComposer,
      $$LocalLocationPointsTableAnnotationComposer,
      $$LocalLocationPointsTableCreateCompanionBuilder,
      $$LocalLocationPointsTableUpdateCompanionBuilder,
      (LocalLocationPointRow, $$LocalLocationPointsTableReferences),
      LocalLocationPointRow,
      PrefetchHooks Function({bool tripId})
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$KeyValueEntriesTableTableManager get keyValueEntries =>
      $$KeyValueEntriesTableTableManager(_db, _db.keyValueEntries);
  $$LocalTripsTableTableManager get localTrips =>
      $$LocalTripsTableTableManager(_db, _db.localTrips);
  $$LocalLocationPointsTableTableManager get localLocationPoints =>
      $$LocalLocationPointsTableTableManager(_db, _db.localLocationPoints);
}
