// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $RecordsTable extends Records with TableInfo<$RecordsTable, RecordRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerMeta = const VerificationMeta('owner');
  @override
  late final GeneratedColumn<String> owner = GeneratedColumn<String>(
    'owner',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _aliveMeta = const VerificationMeta('alive');
  @override
  late final GeneratedColumn<bool> alive = GeneratedColumn<bool>(
    'alive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alive" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [id, kind, owner, alive];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'records';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecordRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('owner')) {
      context.handle(
        _ownerMeta,
        owner.isAcceptableOrUnknown(data['owner']!, _ownerMeta),
      );
    }
    if (data.containsKey('alive')) {
      context.handle(
        _aliveMeta,
        alive.isAcceptableOrUnknown(data['alive']!, _aliveMeta),
      );
    } else if (isInserting) {
      context.missing(_aliveMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecordRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      owner: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner'],
      ),
      alive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alive'],
      )!,
    );
  }

  @override
  $RecordsTable createAlias(String alias) {
    return $RecordsTable(attachedDatabase, alias);
  }

  @override
  bool get withoutRowId => true;
}

class RecordRow extends DataClass implements Insertable<RecordRow> {
  final String id;
  final String kind;
  final String? owner;
  final bool alive;
  const RecordRow({
    required this.id,
    required this.kind,
    this.owner,
    required this.alive,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || owner != null) {
      map['owner'] = Variable<String>(owner);
    }
    map['alive'] = Variable<bool>(alive);
    return map;
  }

  RecordsCompanion toCompanion(bool nullToAbsent) {
    return RecordsCompanion(
      id: Value(id),
      kind: Value(kind),
      owner: owner == null && nullToAbsent
          ? const Value.absent()
          : Value(owner),
      alive: Value(alive),
    );
  }

  factory RecordRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordRow(
      id: serializer.fromJson<String>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      owner: serializer.fromJson<String?>(json['owner']),
      alive: serializer.fromJson<bool>(json['alive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'kind': serializer.toJson<String>(kind),
      'owner': serializer.toJson<String?>(owner),
      'alive': serializer.toJson<bool>(alive),
    };
  }

  RecordRow copyWith({
    String? id,
    String? kind,
    Value<String?> owner = const Value.absent(),
    bool? alive,
  }) => RecordRow(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    owner: owner.present ? owner.value : this.owner,
    alive: alive ?? this.alive,
  );
  RecordRow copyWithCompanion(RecordsCompanion data) {
    return RecordRow(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      owner: data.owner.present ? data.owner.value : this.owner,
      alive: data.alive.present ? data.alive.value : this.alive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecordRow(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('owner: $owner, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, kind, owner, alive);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordRow &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.owner == this.owner &&
          other.alive == this.alive);
}

class RecordsCompanion extends UpdateCompanion<RecordRow> {
  final Value<String> id;
  final Value<String> kind;
  final Value<String?> owner;
  final Value<bool> alive;
  const RecordsCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.owner = const Value.absent(),
    this.alive = const Value.absent(),
  });
  RecordsCompanion.insert({
    required String id,
    required String kind,
    this.owner = const Value.absent(),
    required bool alive,
  }) : id = Value(id),
       kind = Value(kind),
       alive = Value(alive);
  static Insertable<RecordRow> custom({
    Expression<String>? id,
    Expression<String>? kind,
    Expression<String>? owner,
    Expression<bool>? alive,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (owner != null) 'owner': owner,
      if (alive != null) 'alive': alive,
    });
  }

  RecordsCompanion copyWith({
    Value<String>? id,
    Value<String>? kind,
    Value<String?>? owner,
    Value<bool>? alive,
  }) {
    return RecordsCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      owner: owner ?? this.owner,
      alive: alive ?? this.alive,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (owner.present) {
      map['owner'] = Variable<String>(owner.value);
    }
    if (alive.present) {
      map['alive'] = Variable<bool>(alive.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordsCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('owner: $owner, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }
}

class $RegistersTable extends Registers
    with TableInfo<$RegistersTable, RegisterRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RegistersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _recordIdMeta = const VerificationMeta(
    'recordId',
  );
  @override
  late final GeneratedColumn<String> recordId = GeneratedColumn<String>(
    'record_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fieldMeta = const VerificationMeta('field');
  @override
  late final GeneratedColumn<String> field = GeneratedColumn<String>(
    'field',
    aliasedName,
    false,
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
  static const VerificationMeta _stampMeta = const VerificationMeta('stamp');
  @override
  late final GeneratedColumn<String> stamp = GeneratedColumn<String>(
    'stamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    recordId,
    field,
    value,
    stamp,
    seq,
    origin,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'registers';
  @override
  VerificationContext validateIntegrity(
    Insertable<RegisterRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('record_id')) {
      context.handle(
        _recordIdMeta,
        recordId.isAcceptableOrUnknown(data['record_id']!, _recordIdMeta),
      );
    } else if (isInserting) {
      context.missing(_recordIdMeta);
    }
    if (data.containsKey('field')) {
      context.handle(
        _fieldMeta,
        field.isAcceptableOrUnknown(data['field']!, _fieldMeta),
      );
    } else if (isInserting) {
      context.missing(_fieldMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('stamp')) {
      context.handle(
        _stampMeta,
        stamp.isAcceptableOrUnknown(data['stamp']!, _stampMeta),
      );
    } else if (isInserting) {
      context.missing(_stampMeta);
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    } else if (isInserting) {
      context.missing(_seqMeta);
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {recordId, field};
  @override
  RegisterRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RegisterRow(
      recordId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_id'],
      )!,
      field: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      stamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stamp'],
      )!,
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      ),
    );
  }

  @override
  $RegistersTable createAlias(String alias) {
    return $RegistersTable(attachedDatabase, alias);
  }

  @override
  bool get withoutRowId => true;
}

class RegisterRow extends DataClass implements Insertable<RegisterRow> {
  final String recordId;
  final String field;
  final String value;
  final String stamp;

  /// The order in which this device learned the value. The sync sends each row
  /// after a number that the other device already has.
  final int seq;

  /// The linked device that sent the value. Null means this device.
  final String? origin;
  const RegisterRow({
    required this.recordId,
    required this.field,
    required this.value,
    required this.stamp,
    required this.seq,
    this.origin,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['record_id'] = Variable<String>(recordId);
    map['field'] = Variable<String>(field);
    map['value'] = Variable<String>(value);
    map['stamp'] = Variable<String>(stamp);
    map['seq'] = Variable<int>(seq);
    if (!nullToAbsent || origin != null) {
      map['origin'] = Variable<String>(origin);
    }
    return map;
  }

  RegistersCompanion toCompanion(bool nullToAbsent) {
    return RegistersCompanion(
      recordId: Value(recordId),
      field: Value(field),
      value: Value(value),
      stamp: Value(stamp),
      seq: Value(seq),
      origin: origin == null && nullToAbsent
          ? const Value.absent()
          : Value(origin),
    );
  }

  factory RegisterRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RegisterRow(
      recordId: serializer.fromJson<String>(json['recordId']),
      field: serializer.fromJson<String>(json['field']),
      value: serializer.fromJson<String>(json['value']),
      stamp: serializer.fromJson<String>(json['stamp']),
      seq: serializer.fromJson<int>(json['seq']),
      origin: serializer.fromJson<String?>(json['origin']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'recordId': serializer.toJson<String>(recordId),
      'field': serializer.toJson<String>(field),
      'value': serializer.toJson<String>(value),
      'stamp': serializer.toJson<String>(stamp),
      'seq': serializer.toJson<int>(seq),
      'origin': serializer.toJson<String?>(origin),
    };
  }

  RegisterRow copyWith({
    String? recordId,
    String? field,
    String? value,
    String? stamp,
    int? seq,
    Value<String?> origin = const Value.absent(),
  }) => RegisterRow(
    recordId: recordId ?? this.recordId,
    field: field ?? this.field,
    value: value ?? this.value,
    stamp: stamp ?? this.stamp,
    seq: seq ?? this.seq,
    origin: origin.present ? origin.value : this.origin,
  );
  RegisterRow copyWithCompanion(RegistersCompanion data) {
    return RegisterRow(
      recordId: data.recordId.present ? data.recordId.value : this.recordId,
      field: data.field.present ? data.field.value : this.field,
      value: data.value.present ? data.value.value : this.value,
      stamp: data.stamp.present ? data.stamp.value : this.stamp,
      seq: data.seq.present ? data.seq.value : this.seq,
      origin: data.origin.present ? data.origin.value : this.origin,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RegisterRow(')
          ..write('recordId: $recordId, ')
          ..write('field: $field, ')
          ..write('value: $value, ')
          ..write('stamp: $stamp, ')
          ..write('seq: $seq, ')
          ..write('origin: $origin')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(recordId, field, value, stamp, seq, origin);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RegisterRow &&
          other.recordId == this.recordId &&
          other.field == this.field &&
          other.value == this.value &&
          other.stamp == this.stamp &&
          other.seq == this.seq &&
          other.origin == this.origin);
}

class RegistersCompanion extends UpdateCompanion<RegisterRow> {
  final Value<String> recordId;
  final Value<String> field;
  final Value<String> value;
  final Value<String> stamp;
  final Value<int> seq;
  final Value<String?> origin;
  const RegistersCompanion({
    this.recordId = const Value.absent(),
    this.field = const Value.absent(),
    this.value = const Value.absent(),
    this.stamp = const Value.absent(),
    this.seq = const Value.absent(),
    this.origin = const Value.absent(),
  });
  RegistersCompanion.insert({
    required String recordId,
    required String field,
    required String value,
    required String stamp,
    required int seq,
    this.origin = const Value.absent(),
  }) : recordId = Value(recordId),
       field = Value(field),
       value = Value(value),
       stamp = Value(stamp),
       seq = Value(seq);
  static Insertable<RegisterRow> custom({
    Expression<String>? recordId,
    Expression<String>? field,
    Expression<String>? value,
    Expression<String>? stamp,
    Expression<int>? seq,
    Expression<String>? origin,
  }) {
    return RawValuesInsertable({
      if (recordId != null) 'record_id': recordId,
      if (field != null) 'field': field,
      if (value != null) 'value': value,
      if (stamp != null) 'stamp': stamp,
      if (seq != null) 'seq': seq,
      if (origin != null) 'origin': origin,
    });
  }

  RegistersCompanion copyWith({
    Value<String>? recordId,
    Value<String>? field,
    Value<String>? value,
    Value<String>? stamp,
    Value<int>? seq,
    Value<String?>? origin,
  }) {
    return RegistersCompanion(
      recordId: recordId ?? this.recordId,
      field: field ?? this.field,
      value: value ?? this.value,
      stamp: stamp ?? this.stamp,
      seq: seq ?? this.seq,
      origin: origin ?? this.origin,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (recordId.present) {
      map['record_id'] = Variable<String>(recordId.value);
    }
    if (field.present) {
      map['field'] = Variable<String>(field.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (stamp.present) {
      map['stamp'] = Variable<String>(stamp.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RegistersCompanion(')
          ..write('recordId: $recordId, ')
          ..write('field: $field, ')
          ..write('value: $value, ')
          ..write('stamp: $stamp, ')
          ..write('seq: $seq, ')
          ..write('origin: $origin')
          ..write(')'))
        .toString();
  }
}

class $PurgesTable extends Purges with TableInfo<$PurgesTable, PurgeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PurgesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stampMeta = const VerificationMeta('stamp');
  @override
  late final GeneratedColumn<String> stamp = GeneratedColumn<String>(
    'stamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, stamp, seq, origin];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'purges';
  @override
  VerificationContext validateIntegrity(
    Insertable<PurgeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('stamp')) {
      context.handle(
        _stampMeta,
        stamp.isAcceptableOrUnknown(data['stamp']!, _stampMeta),
      );
    } else if (isInserting) {
      context.missing(_stampMeta);
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    } else if (isInserting) {
      context.missing(_seqMeta);
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PurgeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PurgeRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      stamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stamp'],
      )!,
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      ),
    );
  }

  @override
  $PurgesTable createAlias(String alias) {
    return $PurgesTable(attachedDatabase, alias);
  }

  @override
  bool get withoutRowId => true;
}

class PurgeRow extends DataClass implements Insertable<PurgeRow> {
  final String id;
  final String stamp;
  final int seq;
  final String? origin;
  const PurgeRow({
    required this.id,
    required this.stamp,
    required this.seq,
    this.origin,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['stamp'] = Variable<String>(stamp);
    map['seq'] = Variable<int>(seq);
    if (!nullToAbsent || origin != null) {
      map['origin'] = Variable<String>(origin);
    }
    return map;
  }

  PurgesCompanion toCompanion(bool nullToAbsent) {
    return PurgesCompanion(
      id: Value(id),
      stamp: Value(stamp),
      seq: Value(seq),
      origin: origin == null && nullToAbsent
          ? const Value.absent()
          : Value(origin),
    );
  }

  factory PurgeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PurgeRow(
      id: serializer.fromJson<String>(json['id']),
      stamp: serializer.fromJson<String>(json['stamp']),
      seq: serializer.fromJson<int>(json['seq']),
      origin: serializer.fromJson<String?>(json['origin']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'stamp': serializer.toJson<String>(stamp),
      'seq': serializer.toJson<int>(seq),
      'origin': serializer.toJson<String?>(origin),
    };
  }

  PurgeRow copyWith({
    String? id,
    String? stamp,
    int? seq,
    Value<String?> origin = const Value.absent(),
  }) => PurgeRow(
    id: id ?? this.id,
    stamp: stamp ?? this.stamp,
    seq: seq ?? this.seq,
    origin: origin.present ? origin.value : this.origin,
  );
  PurgeRow copyWithCompanion(PurgesCompanion data) {
    return PurgeRow(
      id: data.id.present ? data.id.value : this.id,
      stamp: data.stamp.present ? data.stamp.value : this.stamp,
      seq: data.seq.present ? data.seq.value : this.seq,
      origin: data.origin.present ? data.origin.value : this.origin,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PurgeRow(')
          ..write('id: $id, ')
          ..write('stamp: $stamp, ')
          ..write('seq: $seq, ')
          ..write('origin: $origin')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, stamp, seq, origin);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PurgeRow &&
          other.id == this.id &&
          other.stamp == this.stamp &&
          other.seq == this.seq &&
          other.origin == this.origin);
}

class PurgesCompanion extends UpdateCompanion<PurgeRow> {
  final Value<String> id;
  final Value<String> stamp;
  final Value<int> seq;
  final Value<String?> origin;
  const PurgesCompanion({
    this.id = const Value.absent(),
    this.stamp = const Value.absent(),
    this.seq = const Value.absent(),
    this.origin = const Value.absent(),
  });
  PurgesCompanion.insert({
    required String id,
    required String stamp,
    required int seq,
    this.origin = const Value.absent(),
  }) : id = Value(id),
       stamp = Value(stamp),
       seq = Value(seq);
  static Insertable<PurgeRow> custom({
    Expression<String>? id,
    Expression<String>? stamp,
    Expression<int>? seq,
    Expression<String>? origin,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (stamp != null) 'stamp': stamp,
      if (seq != null) 'seq': seq,
      if (origin != null) 'origin': origin,
    });
  }

  PurgesCompanion copyWith({
    Value<String>? id,
    Value<String>? stamp,
    Value<int>? seq,
    Value<String?>? origin,
  }) {
    return PurgesCompanion(
      id: id ?? this.id,
      stamp: stamp ?? this.stamp,
      seq: seq ?? this.seq,
      origin: origin ?? this.origin,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (stamp.present) {
      map['stamp'] = Variable<String>(stamp.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PurgesCompanion(')
          ..write('id: $id, ')
          ..write('stamp: $stamp, ')
          ..write('seq: $seq, ')
          ..write('origin: $origin')
          ..write(')'))
        .toString();
  }
}

class $ChangesTable extends Changes with TableInfo<$ChangesTable, ChangeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChangesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _recordIdMeta = const VerificationMeta(
    'recordId',
  );
  @override
  late final GeneratedColumn<String> recordId = GeneratedColumn<String>(
    'record_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fieldMeta = const VerificationMeta('field');
  @override
  late final GeneratedColumn<String> field = GeneratedColumn<String>(
    'field',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _oldValueMeta = const VerificationMeta(
    'oldValue',
  );
  @override
  late final GeneratedColumn<String> oldValue = GeneratedColumn<String>(
    'old_value',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _newValueMeta = const VerificationMeta(
    'newValue',
  );
  @override
  late final GeneratedColumn<String> newValue = GeneratedColumn<String>(
    'new_value',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stampMeta = const VerificationMeta('stamp');
  @override
  late final GeneratedColumn<String> stamp = GeneratedColumn<String>(
    'stamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lostMeta = const VerificationMeta('lost');
  @override
  late final GeneratedColumn<bool> lost = GeneratedColumn<bool>(
    'lost',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("lost" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    recordId,
    kind,
    field,
    oldValue,
    newValue,
    stamp,
    lost,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'changes';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChangeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('record_id')) {
      context.handle(
        _recordIdMeta,
        recordId.isAcceptableOrUnknown(data['record_id']!, _recordIdMeta),
      );
    } else if (isInserting) {
      context.missing(_recordIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('field')) {
      context.handle(
        _fieldMeta,
        field.isAcceptableOrUnknown(data['field']!, _fieldMeta),
      );
    } else if (isInserting) {
      context.missing(_fieldMeta);
    }
    if (data.containsKey('old_value')) {
      context.handle(
        _oldValueMeta,
        oldValue.isAcceptableOrUnknown(data['old_value']!, _oldValueMeta),
      );
    }
    if (data.containsKey('new_value')) {
      context.handle(
        _newValueMeta,
        newValue.isAcceptableOrUnknown(data['new_value']!, _newValueMeta),
      );
    }
    if (data.containsKey('stamp')) {
      context.handle(
        _stampMeta,
        stamp.isAcceptableOrUnknown(data['stamp']!, _stampMeta),
      );
    } else if (isInserting) {
      context.missing(_stampMeta);
    }
    if (data.containsKey('lost')) {
      context.handle(
        _lostMeta,
        lost.isAcceptableOrUnknown(data['lost']!, _lostMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ChangeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChangeRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      recordId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      field: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field'],
      )!,
      oldValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}old_value'],
      ),
      newValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}new_value'],
      ),
      stamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stamp'],
      )!,
      lost: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}lost'],
      )!,
    );
  }

  @override
  $ChangesTable createAlias(String alias) {
    return $ChangesTable(attachedDatabase, alias);
  }
}

class ChangeRow extends DataClass implements Insertable<ChangeRow> {
  final int id;
  final String recordId;
  final String kind;

  /// The name of the field. A star means that the change made the record.
  final String field;
  final String? oldValue;
  final String? newValue;
  final String stamp;

  /// True if a later change from a different device won.
  final bool lost;
  const ChangeRow({
    required this.id,
    required this.recordId,
    required this.kind,
    required this.field,
    this.oldValue,
    this.newValue,
    required this.stamp,
    required this.lost,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['record_id'] = Variable<String>(recordId);
    map['kind'] = Variable<String>(kind);
    map['field'] = Variable<String>(field);
    if (!nullToAbsent || oldValue != null) {
      map['old_value'] = Variable<String>(oldValue);
    }
    if (!nullToAbsent || newValue != null) {
      map['new_value'] = Variable<String>(newValue);
    }
    map['stamp'] = Variable<String>(stamp);
    map['lost'] = Variable<bool>(lost);
    return map;
  }

  ChangesCompanion toCompanion(bool nullToAbsent) {
    return ChangesCompanion(
      id: Value(id),
      recordId: Value(recordId),
      kind: Value(kind),
      field: Value(field),
      oldValue: oldValue == null && nullToAbsent
          ? const Value.absent()
          : Value(oldValue),
      newValue: newValue == null && nullToAbsent
          ? const Value.absent()
          : Value(newValue),
      stamp: Value(stamp),
      lost: Value(lost),
    );
  }

  factory ChangeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChangeRow(
      id: serializer.fromJson<int>(json['id']),
      recordId: serializer.fromJson<String>(json['recordId']),
      kind: serializer.fromJson<String>(json['kind']),
      field: serializer.fromJson<String>(json['field']),
      oldValue: serializer.fromJson<String?>(json['oldValue']),
      newValue: serializer.fromJson<String?>(json['newValue']),
      stamp: serializer.fromJson<String>(json['stamp']),
      lost: serializer.fromJson<bool>(json['lost']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'recordId': serializer.toJson<String>(recordId),
      'kind': serializer.toJson<String>(kind),
      'field': serializer.toJson<String>(field),
      'oldValue': serializer.toJson<String?>(oldValue),
      'newValue': serializer.toJson<String?>(newValue),
      'stamp': serializer.toJson<String>(stamp),
      'lost': serializer.toJson<bool>(lost),
    };
  }

  ChangeRow copyWith({
    int? id,
    String? recordId,
    String? kind,
    String? field,
    Value<String?> oldValue = const Value.absent(),
    Value<String?> newValue = const Value.absent(),
    String? stamp,
    bool? lost,
  }) => ChangeRow(
    id: id ?? this.id,
    recordId: recordId ?? this.recordId,
    kind: kind ?? this.kind,
    field: field ?? this.field,
    oldValue: oldValue.present ? oldValue.value : this.oldValue,
    newValue: newValue.present ? newValue.value : this.newValue,
    stamp: stamp ?? this.stamp,
    lost: lost ?? this.lost,
  );
  ChangeRow copyWithCompanion(ChangesCompanion data) {
    return ChangeRow(
      id: data.id.present ? data.id.value : this.id,
      recordId: data.recordId.present ? data.recordId.value : this.recordId,
      kind: data.kind.present ? data.kind.value : this.kind,
      field: data.field.present ? data.field.value : this.field,
      oldValue: data.oldValue.present ? data.oldValue.value : this.oldValue,
      newValue: data.newValue.present ? data.newValue.value : this.newValue,
      stamp: data.stamp.present ? data.stamp.value : this.stamp,
      lost: data.lost.present ? data.lost.value : this.lost,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChangeRow(')
          ..write('id: $id, ')
          ..write('recordId: $recordId, ')
          ..write('kind: $kind, ')
          ..write('field: $field, ')
          ..write('oldValue: $oldValue, ')
          ..write('newValue: $newValue, ')
          ..write('stamp: $stamp, ')
          ..write('lost: $lost')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, recordId, kind, field, oldValue, newValue, stamp, lost);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChangeRow &&
          other.id == this.id &&
          other.recordId == this.recordId &&
          other.kind == this.kind &&
          other.field == this.field &&
          other.oldValue == this.oldValue &&
          other.newValue == this.newValue &&
          other.stamp == this.stamp &&
          other.lost == this.lost);
}

class ChangesCompanion extends UpdateCompanion<ChangeRow> {
  final Value<int> id;
  final Value<String> recordId;
  final Value<String> kind;
  final Value<String> field;
  final Value<String?> oldValue;
  final Value<String?> newValue;
  final Value<String> stamp;
  final Value<bool> lost;
  const ChangesCompanion({
    this.id = const Value.absent(),
    this.recordId = const Value.absent(),
    this.kind = const Value.absent(),
    this.field = const Value.absent(),
    this.oldValue = const Value.absent(),
    this.newValue = const Value.absent(),
    this.stamp = const Value.absent(),
    this.lost = const Value.absent(),
  });
  ChangesCompanion.insert({
    this.id = const Value.absent(),
    required String recordId,
    required String kind,
    required String field,
    this.oldValue = const Value.absent(),
    this.newValue = const Value.absent(),
    required String stamp,
    this.lost = const Value.absent(),
  }) : recordId = Value(recordId),
       kind = Value(kind),
       field = Value(field),
       stamp = Value(stamp);
  static Insertable<ChangeRow> custom({
    Expression<int>? id,
    Expression<String>? recordId,
    Expression<String>? kind,
    Expression<String>? field,
    Expression<String>? oldValue,
    Expression<String>? newValue,
    Expression<String>? stamp,
    Expression<bool>? lost,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (recordId != null) 'record_id': recordId,
      if (kind != null) 'kind': kind,
      if (field != null) 'field': field,
      if (oldValue != null) 'old_value': oldValue,
      if (newValue != null) 'new_value': newValue,
      if (stamp != null) 'stamp': stamp,
      if (lost != null) 'lost': lost,
    });
  }

  ChangesCompanion copyWith({
    Value<int>? id,
    Value<String>? recordId,
    Value<String>? kind,
    Value<String>? field,
    Value<String?>? oldValue,
    Value<String?>? newValue,
    Value<String>? stamp,
    Value<bool>? lost,
  }) {
    return ChangesCompanion(
      id: id ?? this.id,
      recordId: recordId ?? this.recordId,
      kind: kind ?? this.kind,
      field: field ?? this.field,
      oldValue: oldValue ?? this.oldValue,
      newValue: newValue ?? this.newValue,
      stamp: stamp ?? this.stamp,
      lost: lost ?? this.lost,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (recordId.present) {
      map['record_id'] = Variable<String>(recordId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (field.present) {
      map['field'] = Variable<String>(field.value);
    }
    if (oldValue.present) {
      map['old_value'] = Variable<String>(oldValue.value);
    }
    if (newValue.present) {
      map['new_value'] = Variable<String>(newValue.value);
    }
    if (stamp.present) {
      map['stamp'] = Variable<String>(stamp.value);
    }
    if (lost.present) {
      map['lost'] = Variable<bool>(lost.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChangesCompanion(')
          ..write('id: $id, ')
          ..write('recordId: $recordId, ')
          ..write('kind: $kind, ')
          ..write('field: $field, ')
          ..write('oldValue: $oldValue, ')
          ..write('newValue: $newValue, ')
          ..write('stamp: $stamp, ')
          ..write('lost: $lost')
          ..write(')'))
        .toString();
  }
}

class $NoticesTable extends Notices with TableInfo<$NoticesTable, NoticeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NoticesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordIdMeta = const VerificationMeta(
    'recordId',
  );
  @override
  late final GeneratedColumn<String> recordId = GeneratedColumn<String>(
    'record_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _detailMeta = const VerificationMeta('detail');
  @override
  late final GeneratedColumn<String> detail = GeneratedColumn<String>(
    'detail',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<int> at = GeneratedColumn<int>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, kind, recordId, detail, at];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notices';
  @override
  VerificationContext validateIntegrity(
    Insertable<NoticeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('record_id')) {
      context.handle(
        _recordIdMeta,
        recordId.isAcceptableOrUnknown(data['record_id']!, _recordIdMeta),
      );
    }
    if (data.containsKey('detail')) {
      context.handle(
        _detailMeta,
        detail.isAcceptableOrUnknown(data['detail']!, _detailMeta),
      );
    } else if (isInserting) {
      context.missing(_detailMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NoticeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NoticeRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      recordId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_id'],
      ),
      detail: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}detail'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}at'],
      )!,
    );
  }

  @override
  $NoticesTable createAlias(String alias) {
    return $NoticesTable(attachedDatabase, alias);
  }
}

class NoticeRow extends DataClass implements Insertable<NoticeRow> {
  final int id;
  final String kind;
  final String? recordId;
  final String detail;
  final int at;
  const NoticeRow({
    required this.id,
    required this.kind,
    this.recordId,
    required this.detail,
    required this.at,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || recordId != null) {
      map['record_id'] = Variable<String>(recordId);
    }
    map['detail'] = Variable<String>(detail);
    map['at'] = Variable<int>(at);
    return map;
  }

  NoticesCompanion toCompanion(bool nullToAbsent) {
    return NoticesCompanion(
      id: Value(id),
      kind: Value(kind),
      recordId: recordId == null && nullToAbsent
          ? const Value.absent()
          : Value(recordId),
      detail: Value(detail),
      at: Value(at),
    );
  }

  factory NoticeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NoticeRow(
      id: serializer.fromJson<int>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      recordId: serializer.fromJson<String?>(json['recordId']),
      detail: serializer.fromJson<String>(json['detail']),
      at: serializer.fromJson<int>(json['at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'kind': serializer.toJson<String>(kind),
      'recordId': serializer.toJson<String?>(recordId),
      'detail': serializer.toJson<String>(detail),
      'at': serializer.toJson<int>(at),
    };
  }

  NoticeRow copyWith({
    int? id,
    String? kind,
    Value<String?> recordId = const Value.absent(),
    String? detail,
    int? at,
  }) => NoticeRow(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    recordId: recordId.present ? recordId.value : this.recordId,
    detail: detail ?? this.detail,
    at: at ?? this.at,
  );
  NoticeRow copyWithCompanion(NoticesCompanion data) {
    return NoticeRow(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      recordId: data.recordId.present ? data.recordId.value : this.recordId,
      detail: data.detail.present ? data.detail.value : this.detail,
      at: data.at.present ? data.at.value : this.at,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NoticeRow(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('recordId: $recordId, ')
          ..write('detail: $detail, ')
          ..write('at: $at')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, kind, recordId, detail, at);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NoticeRow &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.recordId == this.recordId &&
          other.detail == this.detail &&
          other.at == this.at);
}

class NoticesCompanion extends UpdateCompanion<NoticeRow> {
  final Value<int> id;
  final Value<String> kind;
  final Value<String?> recordId;
  final Value<String> detail;
  final Value<int> at;
  const NoticesCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.recordId = const Value.absent(),
    this.detail = const Value.absent(),
    this.at = const Value.absent(),
  });
  NoticesCompanion.insert({
    this.id = const Value.absent(),
    required String kind,
    this.recordId = const Value.absent(),
    required String detail,
    required int at,
  }) : kind = Value(kind),
       detail = Value(detail),
       at = Value(at);
  static Insertable<NoticeRow> custom({
    Expression<int>? id,
    Expression<String>? kind,
    Expression<String>? recordId,
    Expression<String>? detail,
    Expression<int>? at,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (recordId != null) 'record_id': recordId,
      if (detail != null) 'detail': detail,
      if (at != null) 'at': at,
    });
  }

  NoticesCompanion copyWith({
    Value<int>? id,
    Value<String>? kind,
    Value<String?>? recordId,
    Value<String>? detail,
    Value<int>? at,
  }) {
    return NoticesCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      recordId: recordId ?? this.recordId,
      detail: detail ?? this.detail,
      at: at ?? this.at,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (recordId.present) {
      map['record_id'] = Variable<String>(recordId.value);
    }
    if (detail.present) {
      map['detail'] = Variable<String>(detail.value);
    }
    if (at.present) {
      map['at'] = Variable<int>(at.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NoticesCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('recordId: $recordId, ')
          ..write('detail: $detail, ')
          ..write('at: $at')
          ..write(')'))
        .toString();
  }
}

class $MetaTable extends Meta with TableInfo<$MetaTable, MetaRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MetaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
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
  @override
  List<GeneratedColumn> get $columns => [name, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'meta';
  @override
  VerificationContext validateIntegrity(
    Insertable<MetaRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {name};
  @override
  MetaRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MetaRow(
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $MetaTable createAlias(String alias) {
    return $MetaTable(attachedDatabase, alias);
  }
}

class MetaRow extends DataClass implements Insertable<MetaRow> {
  final String name;
  final String value;
  const MetaRow({required this.name, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['name'] = Variable<String>(name);
    map['value'] = Variable<String>(value);
    return map;
  }

  MetaCompanion toCompanion(bool nullToAbsent) {
    return MetaCompanion(name: Value(name), value: Value(value));
  }

  factory MetaRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MetaRow(
      name: serializer.fromJson<String>(json['name']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'name': serializer.toJson<String>(name),
      'value': serializer.toJson<String>(value),
    };
  }

  MetaRow copyWith({String? name, String? value}) =>
      MetaRow(name: name ?? this.name, value: value ?? this.value);
  MetaRow copyWithCompanion(MetaCompanion data) {
    return MetaRow(
      name: data.name.present ? data.name.value : this.name,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MetaRow(')
          ..write('name: $name, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(name, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MetaRow &&
          other.name == this.name &&
          other.value == this.value);
}

class MetaCompanion extends UpdateCompanion<MetaRow> {
  final Value<String> name;
  final Value<String> value;
  final Value<int> rowid;
  const MetaCompanion({
    this.name = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MetaCompanion.insert({
    required String name,
    required String value,
    this.rowid = const Value.absent(),
  }) : name = Value(name),
       value = Value(value);
  static Insertable<MetaRow> custom({
    Expression<String>? name,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (name != null) 'name': name,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MetaCompanion copyWith({
    Value<String>? name,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return MetaCompanion(
      name: name ?? this.name,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MetaCompanion(')
          ..write('name: $name, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PeersTable extends Peers with TableInfo<$PeersTable, PeerRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PeersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _deviceMeta = const VerificationMeta('device');
  @override
  late final GeneratedColumn<String> device = GeneratedColumn<String>(
    'device',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _publicKeyMeta = const VerificationMeta(
    'publicKey',
  );
  @override
  late final GeneratedColumn<String> publicKey = GeneratedColumn<String>(
    'public_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _databaseMeta = const VerificationMeta(
    'database',
  );
  @override
  late final GeneratedColumn<String> database = GeneratedColumn<String>(
    'database',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _receivedMeta = const VerificationMeta(
    'received',
  );
  @override
  late final GeneratedColumn<int> received = GeneratedColumn<int>(
    'received',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastSyncMeta = const VerificationMeta(
    'lastSync',
  );
  @override
  late final GeneratedColumn<int> lastSync = GeneratedColumn<int>(
    'last_sync',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addressMeta = const VerificationMeta(
    'address',
  );
  @override
  late final GeneratedColumn<String> address = GeneratedColumn<String>(
    'address',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    device,
    name,
    publicKey,
    database,
    received,
    lastSync,
    address,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'peers';
  @override
  VerificationContext validateIntegrity(
    Insertable<PeerRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('device')) {
      context.handle(
        _deviceMeta,
        device.isAcceptableOrUnknown(data['device']!, _deviceMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('public_key')) {
      context.handle(
        _publicKeyMeta,
        publicKey.isAcceptableOrUnknown(data['public_key']!, _publicKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_publicKeyMeta);
    }
    if (data.containsKey('database')) {
      context.handle(
        _databaseMeta,
        database.isAcceptableOrUnknown(data['database']!, _databaseMeta),
      );
    }
    if (data.containsKey('received')) {
      context.handle(
        _receivedMeta,
        received.isAcceptableOrUnknown(data['received']!, _receivedMeta),
      );
    }
    if (data.containsKey('last_sync')) {
      context.handle(
        _lastSyncMeta,
        lastSync.isAcceptableOrUnknown(data['last_sync']!, _lastSyncMeta),
      );
    }
    if (data.containsKey('address')) {
      context.handle(
        _addressMeta,
        address.isAcceptableOrUnknown(data['address']!, _addressMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {device};
  @override
  PeerRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PeerRow(
      device: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      publicKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}public_key'],
      )!,
      database: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}database'],
      ),
      received: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}received'],
      )!,
      lastSync: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_sync'],
      ),
      address: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}address'],
      ),
    );
  }

  @override
  $PeersTable createAlias(String alias) {
    return $PeersTable(attachedDatabase, alias);
  }
}

class PeerRow extends DataClass implements Insertable<PeerRow> {
  final String device;
  final String name;
  final String publicKey;

  /// The id of the database that the other device had at the last sync.
  final String? database;

  /// The last row that this device received from the other device.
  final int received;
  final int? lastSync;
  final String? address;
  const PeerRow({
    required this.device,
    required this.name,
    required this.publicKey,
    this.database,
    required this.received,
    this.lastSync,
    this.address,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['device'] = Variable<String>(device);
    map['name'] = Variable<String>(name);
    map['public_key'] = Variable<String>(publicKey);
    if (!nullToAbsent || database != null) {
      map['database'] = Variable<String>(database);
    }
    map['received'] = Variable<int>(received);
    if (!nullToAbsent || lastSync != null) {
      map['last_sync'] = Variable<int>(lastSync);
    }
    if (!nullToAbsent || address != null) {
      map['address'] = Variable<String>(address);
    }
    return map;
  }

  PeersCompanion toCompanion(bool nullToAbsent) {
    return PeersCompanion(
      device: Value(device),
      name: Value(name),
      publicKey: Value(publicKey),
      database: database == null && nullToAbsent
          ? const Value.absent()
          : Value(database),
      received: Value(received),
      lastSync: lastSync == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSync),
      address: address == null && nullToAbsent
          ? const Value.absent()
          : Value(address),
    );
  }

  factory PeerRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PeerRow(
      device: serializer.fromJson<String>(json['device']),
      name: serializer.fromJson<String>(json['name']),
      publicKey: serializer.fromJson<String>(json['publicKey']),
      database: serializer.fromJson<String?>(json['database']),
      received: serializer.fromJson<int>(json['received']),
      lastSync: serializer.fromJson<int?>(json['lastSync']),
      address: serializer.fromJson<String?>(json['address']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'device': serializer.toJson<String>(device),
      'name': serializer.toJson<String>(name),
      'publicKey': serializer.toJson<String>(publicKey),
      'database': serializer.toJson<String?>(database),
      'received': serializer.toJson<int>(received),
      'lastSync': serializer.toJson<int?>(lastSync),
      'address': serializer.toJson<String?>(address),
    };
  }

  PeerRow copyWith({
    String? device,
    String? name,
    String? publicKey,
    Value<String?> database = const Value.absent(),
    int? received,
    Value<int?> lastSync = const Value.absent(),
    Value<String?> address = const Value.absent(),
  }) => PeerRow(
    device: device ?? this.device,
    name: name ?? this.name,
    publicKey: publicKey ?? this.publicKey,
    database: database.present ? database.value : this.database,
    received: received ?? this.received,
    lastSync: lastSync.present ? lastSync.value : this.lastSync,
    address: address.present ? address.value : this.address,
  );
  PeerRow copyWithCompanion(PeersCompanion data) {
    return PeerRow(
      device: data.device.present ? data.device.value : this.device,
      name: data.name.present ? data.name.value : this.name,
      publicKey: data.publicKey.present ? data.publicKey.value : this.publicKey,
      database: data.database.present ? data.database.value : this.database,
      received: data.received.present ? data.received.value : this.received,
      lastSync: data.lastSync.present ? data.lastSync.value : this.lastSync,
      address: data.address.present ? data.address.value : this.address,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PeerRow(')
          ..write('device: $device, ')
          ..write('name: $name, ')
          ..write('publicKey: $publicKey, ')
          ..write('database: $database, ')
          ..write('received: $received, ')
          ..write('lastSync: $lastSync, ')
          ..write('address: $address')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    device,
    name,
    publicKey,
    database,
    received,
    lastSync,
    address,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PeerRow &&
          other.device == this.device &&
          other.name == this.name &&
          other.publicKey == this.publicKey &&
          other.database == this.database &&
          other.received == this.received &&
          other.lastSync == this.lastSync &&
          other.address == this.address);
}

class PeersCompanion extends UpdateCompanion<PeerRow> {
  final Value<String> device;
  final Value<String> name;
  final Value<String> publicKey;
  final Value<String?> database;
  final Value<int> received;
  final Value<int?> lastSync;
  final Value<String?> address;
  final Value<int> rowid;
  const PeersCompanion({
    this.device = const Value.absent(),
    this.name = const Value.absent(),
    this.publicKey = const Value.absent(),
    this.database = const Value.absent(),
    this.received = const Value.absent(),
    this.lastSync = const Value.absent(),
    this.address = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PeersCompanion.insert({
    required String device,
    required String name,
    required String publicKey,
    this.database = const Value.absent(),
    this.received = const Value.absent(),
    this.lastSync = const Value.absent(),
    this.address = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : device = Value(device),
       name = Value(name),
       publicKey = Value(publicKey);
  static Insertable<PeerRow> custom({
    Expression<String>? device,
    Expression<String>? name,
    Expression<String>? publicKey,
    Expression<String>? database,
    Expression<int>? received,
    Expression<int>? lastSync,
    Expression<String>? address,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (device != null) 'device': device,
      if (name != null) 'name': name,
      if (publicKey != null) 'public_key': publicKey,
      if (database != null) 'database': database,
      if (received != null) 'received': received,
      if (lastSync != null) 'last_sync': lastSync,
      if (address != null) 'address': address,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PeersCompanion copyWith({
    Value<String>? device,
    Value<String>? name,
    Value<String>? publicKey,
    Value<String?>? database,
    Value<int>? received,
    Value<int?>? lastSync,
    Value<String?>? address,
    Value<int>? rowid,
  }) {
    return PeersCompanion(
      device: device ?? this.device,
      name: name ?? this.name,
      publicKey: publicKey ?? this.publicKey,
      database: database ?? this.database,
      received: received ?? this.received,
      lastSync: lastSync ?? this.lastSync,
      address: address ?? this.address,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (device.present) {
      map['device'] = Variable<String>(device.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (publicKey.present) {
      map['public_key'] = Variable<String>(publicKey.value);
    }
    if (database.present) {
      map['database'] = Variable<String>(database.value);
    }
    if (received.present) {
      map['received'] = Variable<int>(received.value);
    }
    if (lastSync.present) {
      map['last_sync'] = Variable<int>(lastSync.value);
    }
    if (address.present) {
      map['address'] = Variable<String>(address.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PeersCompanion(')
          ..write('device: $device, ')
          ..write('name: $name, ')
          ..write('publicKey: $publicKey, ')
          ..write('database: $database, ')
          ..write('received: $received, ')
          ..write('lastSync: $lastSync, ')
          ..write('address: $address, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TypesTable extends Types with TableInfo<$TypesTable, TypeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TypesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _definitionMeta = const VerificationMeta(
    'definition',
  );
  @override
  late final GeneratedColumn<String> definition = GeneratedColumn<String>(
    'definition',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _aliveMeta = const VerificationMeta('alive');
  @override
  late final GeneratedColumn<bool> alive = GeneratedColumn<bool>(
    'alive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alive" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, definition, alive];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'types';
  @override
  VerificationContext validateIntegrity(
    Insertable<TypeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('definition')) {
      context.handle(
        _definitionMeta,
        definition.isAcceptableOrUnknown(data['definition']!, _definitionMeta),
      );
    } else if (isInserting) {
      context.missing(_definitionMeta);
    }
    if (data.containsKey('alive')) {
      context.handle(
        _aliveMeta,
        alive.isAcceptableOrUnknown(data['alive']!, _aliveMeta),
      );
    } else if (isInserting) {
      context.missing(_aliveMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TypeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TypeRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      definition: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}definition'],
      )!,
      alive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alive'],
      )!,
    );
  }

  @override
  $TypesTable createAlias(String alias) {
    return $TypesTable(attachedDatabase, alias);
  }
}

class TypeRow extends DataClass implements Insertable<TypeRow> {
  final String id;
  final String name;
  final String definition;
  final bool alive;
  const TypeRow({
    required this.id,
    required this.name,
    required this.definition,
    required this.alive,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['definition'] = Variable<String>(definition);
    map['alive'] = Variable<bool>(alive);
    return map;
  }

  TypesCompanion toCompanion(bool nullToAbsent) {
    return TypesCompanion(
      id: Value(id),
      name: Value(name),
      definition: Value(definition),
      alive: Value(alive),
    );
  }

  factory TypeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TypeRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      definition: serializer.fromJson<String>(json['definition']),
      alive: serializer.fromJson<bool>(json['alive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'definition': serializer.toJson<String>(definition),
      'alive': serializer.toJson<bool>(alive),
    };
  }

  TypeRow copyWith({
    String? id,
    String? name,
    String? definition,
    bool? alive,
  }) => TypeRow(
    id: id ?? this.id,
    name: name ?? this.name,
    definition: definition ?? this.definition,
    alive: alive ?? this.alive,
  );
  TypeRow copyWithCompanion(TypesCompanion data) {
    return TypeRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      definition: data.definition.present
          ? data.definition.value
          : this.definition,
      alive: data.alive.present ? data.alive.value : this.alive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TypeRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('definition: $definition, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, definition, alive);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TypeRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.definition == this.definition &&
          other.alive == this.alive);
}

class TypesCompanion extends UpdateCompanion<TypeRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> definition;
  final Value<bool> alive;
  final Value<int> rowid;
  const TypesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.definition = const Value.absent(),
    this.alive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TypesCompanion.insert({
    required String id,
    required String name,
    required String definition,
    required bool alive,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       definition = Value(definition),
       alive = Value(alive);
  static Insertable<TypeRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? definition,
    Expression<bool>? alive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (definition != null) 'definition': definition,
      if (alive != null) 'alive': alive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TypesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? definition,
    Value<bool>? alive,
    Value<int>? rowid,
  }) {
    return TypesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      definition: definition ?? this.definition,
      alive: alive ?? this.alive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (definition.present) {
      map['definition'] = Variable<String>(definition.value);
    }
    if (alive.present) {
      map['alive'] = Variable<bool>(alive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TypesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('definition: $definition, ')
          ..write('alive: $alive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CollectionsTable extends Collections
    with TableInfo<$CollectionsTable, CollectionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CollectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeIdMeta = const VerificationMeta('typeId');
  @override
  late final GeneratedColumn<String> typeId = GeneratedColumn<String>(
    'type_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<double> position = GeneratedColumn<double>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _aliveMeta = const VerificationMeta('alive');
  @override
  late final GeneratedColumn<bool> alive = GeneratedColumn<bool>(
    'alive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alive" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    typeId,
    name,
    color,
    position,
    alive,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'collections';
  @override
  VerificationContext validateIntegrity(
    Insertable<CollectionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('type_id')) {
      context.handle(
        _typeIdMeta,
        typeId.isAcceptableOrUnknown(data['type_id']!, _typeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_typeIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('alive')) {
      context.handle(
        _aliveMeta,
        alive.isAcceptableOrUnknown(data['alive']!, _aliveMeta),
      );
    } else if (isInserting) {
      context.missing(_aliveMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CollectionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CollectionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      typeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color'],
      ),
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}position'],
      )!,
      alive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alive'],
      )!,
    );
  }

  @override
  $CollectionsTable createAlias(String alias) {
    return $CollectionsTable(attachedDatabase, alias);
  }
}

class CollectionRow extends DataClass implements Insertable<CollectionRow> {
  final String id;
  final String typeId;
  final String name;
  final int? color;
  final double position;
  final bool alive;
  const CollectionRow({
    required this.id,
    required this.typeId,
    required this.name,
    this.color,
    required this.position,
    required this.alive,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['type_id'] = Variable<String>(typeId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<int>(color);
    }
    map['position'] = Variable<double>(position);
    map['alive'] = Variable<bool>(alive);
    return map;
  }

  CollectionsCompanion toCompanion(bool nullToAbsent) {
    return CollectionsCompanion(
      id: Value(id),
      typeId: Value(typeId),
      name: Value(name),
      color: color == null && nullToAbsent
          ? const Value.absent()
          : Value(color),
      position: Value(position),
      alive: Value(alive),
    );
  }

  factory CollectionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CollectionRow(
      id: serializer.fromJson<String>(json['id']),
      typeId: serializer.fromJson<String>(json['typeId']),
      name: serializer.fromJson<String>(json['name']),
      color: serializer.fromJson<int?>(json['color']),
      position: serializer.fromJson<double>(json['position']),
      alive: serializer.fromJson<bool>(json['alive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'typeId': serializer.toJson<String>(typeId),
      'name': serializer.toJson<String>(name),
      'color': serializer.toJson<int?>(color),
      'position': serializer.toJson<double>(position),
      'alive': serializer.toJson<bool>(alive),
    };
  }

  CollectionRow copyWith({
    String? id,
    String? typeId,
    String? name,
    Value<int?> color = const Value.absent(),
    double? position,
    bool? alive,
  }) => CollectionRow(
    id: id ?? this.id,
    typeId: typeId ?? this.typeId,
    name: name ?? this.name,
    color: color.present ? color.value : this.color,
    position: position ?? this.position,
    alive: alive ?? this.alive,
  );
  CollectionRow copyWithCompanion(CollectionsCompanion data) {
    return CollectionRow(
      id: data.id.present ? data.id.value : this.id,
      typeId: data.typeId.present ? data.typeId.value : this.typeId,
      name: data.name.present ? data.name.value : this.name,
      color: data.color.present ? data.color.value : this.color,
      position: data.position.present ? data.position.value : this.position,
      alive: data.alive.present ? data.alive.value : this.alive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CollectionRow(')
          ..write('id: $id, ')
          ..write('typeId: $typeId, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('position: $position, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, typeId, name, color, position, alive);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CollectionRow &&
          other.id == this.id &&
          other.typeId == this.typeId &&
          other.name == this.name &&
          other.color == this.color &&
          other.position == this.position &&
          other.alive == this.alive);
}

class CollectionsCompanion extends UpdateCompanion<CollectionRow> {
  final Value<String> id;
  final Value<String> typeId;
  final Value<String> name;
  final Value<int?> color;
  final Value<double> position;
  final Value<bool> alive;
  final Value<int> rowid;
  const CollectionsCompanion({
    this.id = const Value.absent(),
    this.typeId = const Value.absent(),
    this.name = const Value.absent(),
    this.color = const Value.absent(),
    this.position = const Value.absent(),
    this.alive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CollectionsCompanion.insert({
    required String id,
    required String typeId,
    required String name,
    this.color = const Value.absent(),
    required double position,
    required bool alive,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       typeId = Value(typeId),
       name = Value(name),
       position = Value(position),
       alive = Value(alive);
  static Insertable<CollectionRow> custom({
    Expression<String>? id,
    Expression<String>? typeId,
    Expression<String>? name,
    Expression<int>? color,
    Expression<double>? position,
    Expression<bool>? alive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (typeId != null) 'type_id': typeId,
      if (name != null) 'name': name,
      if (color != null) 'color': color,
      if (position != null) 'position': position,
      if (alive != null) 'alive': alive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CollectionsCompanion copyWith({
    Value<String>? id,
    Value<String>? typeId,
    Value<String>? name,
    Value<int?>? color,
    Value<double>? position,
    Value<bool>? alive,
    Value<int>? rowid,
  }) {
    return CollectionsCompanion(
      id: id ?? this.id,
      typeId: typeId ?? this.typeId,
      name: name ?? this.name,
      color: color ?? this.color,
      position: position ?? this.position,
      alive: alive ?? this.alive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (typeId.present) {
      map['type_id'] = Variable<String>(typeId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (position.present) {
      map['position'] = Variable<double>(position.value);
    }
    if (alive.present) {
      map['alive'] = Variable<bool>(alive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CollectionsCompanion(')
          ..write('id: $id, ')
          ..write('typeId: $typeId, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('position: $position, ')
          ..write('alive: $alive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ThingsTable extends Things with TableInfo<$ThingsTable, ThingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ThingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _collectionIdMeta = const VerificationMeta(
    'collectionId',
  );
  @override
  late final GeneratedColumn<String> collectionId = GeneratedColumn<String>(
    'collection_id',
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
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortTitleMeta = const VerificationMeta(
    'sortTitle',
  );
  @override
  late final GeneratedColumn<String> sortTitle = GeneratedColumn<String>(
    'sort_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fieldValuesMeta = const VerificationMeta(
    'fieldValues',
  );
  @override
  late final GeneratedColumn<String> fieldValues = GeneratedColumn<String>(
    'field_values',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _wantedMeta = const VerificationMeta('wanted');
  @override
  late final GeneratedColumn<bool> wanted = GeneratedColumn<bool>(
    'wanted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("wanted" IN (0, 1))',
    ),
  );
  static const VerificationMeta _identityKeyMeta = const VerificationMeta(
    'identityKey',
  );
  @override
  late final GeneratedColumn<String> identityKey = GeneratedColumn<String>(
    'identity_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _aliveMeta = const VerificationMeta('alive');
  @override
  late final GeneratedColumn<bool> alive = GeneratedColumn<bool>(
    'alive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alive" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    collectionId,
    title,
    sortTitle,
    fieldValues,
    wanted,
    identityKey,
    createdAt,
    updatedAt,
    alive,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'things';
  @override
  VerificationContext validateIntegrity(
    Insertable<ThingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('collection_id')) {
      context.handle(
        _collectionIdMeta,
        collectionId.isAcceptableOrUnknown(
          data['collection_id']!,
          _collectionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_collectionIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('sort_title')) {
      context.handle(
        _sortTitleMeta,
        sortTitle.isAcceptableOrUnknown(data['sort_title']!, _sortTitleMeta),
      );
    } else if (isInserting) {
      context.missing(_sortTitleMeta);
    }
    if (data.containsKey('field_values')) {
      context.handle(
        _fieldValuesMeta,
        fieldValues.isAcceptableOrUnknown(
          data['field_values']!,
          _fieldValuesMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fieldValuesMeta);
    }
    if (data.containsKey('wanted')) {
      context.handle(
        _wantedMeta,
        wanted.isAcceptableOrUnknown(data['wanted']!, _wantedMeta),
      );
    } else if (isInserting) {
      context.missing(_wantedMeta);
    }
    if (data.containsKey('identity_key')) {
      context.handle(
        _identityKeyMeta,
        identityKey.isAcceptableOrUnknown(
          data['identity_key']!,
          _identityKeyMeta,
        ),
      );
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
    if (data.containsKey('alive')) {
      context.handle(
        _aliveMeta,
        alive.isAcceptableOrUnknown(data['alive']!, _aliveMeta),
      );
    } else if (isInserting) {
      context.missing(_aliveMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ThingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ThingRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      collectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}collection_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      sortTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_title'],
      )!,
      fieldValues: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field_values'],
      )!,
      wanted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}wanted'],
      )!,
      identityKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}identity_key'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      alive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alive'],
      )!,
    );
  }

  @override
  $ThingsTable createAlias(String alias) {
    return $ThingsTable(attachedDatabase, alias);
  }
}

class ThingRow extends DataClass implements Insertable<ThingRow> {
  final String id;
  final String collectionId;
  final String title;

  /// The title without case and accents, for the sort order.
  final String sortTitle;

  /// The field values and the calculated values as a JSON object.
  final String fieldValues;
  final bool wanted;
  final String? identityKey;
  final int createdAt;
  final int updatedAt;
  final bool alive;
  const ThingRow({
    required this.id,
    required this.collectionId,
    required this.title,
    required this.sortTitle,
    required this.fieldValues,
    required this.wanted,
    this.identityKey,
    required this.createdAt,
    required this.updatedAt,
    required this.alive,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['collection_id'] = Variable<String>(collectionId);
    map['title'] = Variable<String>(title);
    map['sort_title'] = Variable<String>(sortTitle);
    map['field_values'] = Variable<String>(fieldValues);
    map['wanted'] = Variable<bool>(wanted);
    if (!nullToAbsent || identityKey != null) {
      map['identity_key'] = Variable<String>(identityKey);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    map['alive'] = Variable<bool>(alive);
    return map;
  }

  ThingsCompanion toCompanion(bool nullToAbsent) {
    return ThingsCompanion(
      id: Value(id),
      collectionId: Value(collectionId),
      title: Value(title),
      sortTitle: Value(sortTitle),
      fieldValues: Value(fieldValues),
      wanted: Value(wanted),
      identityKey: identityKey == null && nullToAbsent
          ? const Value.absent()
          : Value(identityKey),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      alive: Value(alive),
    );
  }

  factory ThingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ThingRow(
      id: serializer.fromJson<String>(json['id']),
      collectionId: serializer.fromJson<String>(json['collectionId']),
      title: serializer.fromJson<String>(json['title']),
      sortTitle: serializer.fromJson<String>(json['sortTitle']),
      fieldValues: serializer.fromJson<String>(json['fieldValues']),
      wanted: serializer.fromJson<bool>(json['wanted']),
      identityKey: serializer.fromJson<String?>(json['identityKey']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      alive: serializer.fromJson<bool>(json['alive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'collectionId': serializer.toJson<String>(collectionId),
      'title': serializer.toJson<String>(title),
      'sortTitle': serializer.toJson<String>(sortTitle),
      'fieldValues': serializer.toJson<String>(fieldValues),
      'wanted': serializer.toJson<bool>(wanted),
      'identityKey': serializer.toJson<String?>(identityKey),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'alive': serializer.toJson<bool>(alive),
    };
  }

  ThingRow copyWith({
    String? id,
    String? collectionId,
    String? title,
    String? sortTitle,
    String? fieldValues,
    bool? wanted,
    Value<String?> identityKey = const Value.absent(),
    int? createdAt,
    int? updatedAt,
    bool? alive,
  }) => ThingRow(
    id: id ?? this.id,
    collectionId: collectionId ?? this.collectionId,
    title: title ?? this.title,
    sortTitle: sortTitle ?? this.sortTitle,
    fieldValues: fieldValues ?? this.fieldValues,
    wanted: wanted ?? this.wanted,
    identityKey: identityKey.present ? identityKey.value : this.identityKey,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    alive: alive ?? this.alive,
  );
  ThingRow copyWithCompanion(ThingsCompanion data) {
    return ThingRow(
      id: data.id.present ? data.id.value : this.id,
      collectionId: data.collectionId.present
          ? data.collectionId.value
          : this.collectionId,
      title: data.title.present ? data.title.value : this.title,
      sortTitle: data.sortTitle.present ? data.sortTitle.value : this.sortTitle,
      fieldValues: data.fieldValues.present
          ? data.fieldValues.value
          : this.fieldValues,
      wanted: data.wanted.present ? data.wanted.value : this.wanted,
      identityKey: data.identityKey.present
          ? data.identityKey.value
          : this.identityKey,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      alive: data.alive.present ? data.alive.value : this.alive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ThingRow(')
          ..write('id: $id, ')
          ..write('collectionId: $collectionId, ')
          ..write('title: $title, ')
          ..write('sortTitle: $sortTitle, ')
          ..write('fieldValues: $fieldValues, ')
          ..write('wanted: $wanted, ')
          ..write('identityKey: $identityKey, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    collectionId,
    title,
    sortTitle,
    fieldValues,
    wanted,
    identityKey,
    createdAt,
    updatedAt,
    alive,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ThingRow &&
          other.id == this.id &&
          other.collectionId == this.collectionId &&
          other.title == this.title &&
          other.sortTitle == this.sortTitle &&
          other.fieldValues == this.fieldValues &&
          other.wanted == this.wanted &&
          other.identityKey == this.identityKey &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.alive == this.alive);
}

class ThingsCompanion extends UpdateCompanion<ThingRow> {
  final Value<String> id;
  final Value<String> collectionId;
  final Value<String> title;
  final Value<String> sortTitle;
  final Value<String> fieldValues;
  final Value<bool> wanted;
  final Value<String?> identityKey;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<bool> alive;
  final Value<int> rowid;
  const ThingsCompanion({
    this.id = const Value.absent(),
    this.collectionId = const Value.absent(),
    this.title = const Value.absent(),
    this.sortTitle = const Value.absent(),
    this.fieldValues = const Value.absent(),
    this.wanted = const Value.absent(),
    this.identityKey = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.alive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ThingsCompanion.insert({
    required String id,
    required String collectionId,
    required String title,
    required String sortTitle,
    required String fieldValues,
    required bool wanted,
    this.identityKey = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    required bool alive,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       collectionId = Value(collectionId),
       title = Value(title),
       sortTitle = Value(sortTitle),
       fieldValues = Value(fieldValues),
       wanted = Value(wanted),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       alive = Value(alive);
  static Insertable<ThingRow> custom({
    Expression<String>? id,
    Expression<String>? collectionId,
    Expression<String>? title,
    Expression<String>? sortTitle,
    Expression<String>? fieldValues,
    Expression<bool>? wanted,
    Expression<String>? identityKey,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<bool>? alive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (collectionId != null) 'collection_id': collectionId,
      if (title != null) 'title': title,
      if (sortTitle != null) 'sort_title': sortTitle,
      if (fieldValues != null) 'field_values': fieldValues,
      if (wanted != null) 'wanted': wanted,
      if (identityKey != null) 'identity_key': identityKey,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (alive != null) 'alive': alive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ThingsCompanion copyWith({
    Value<String>? id,
    Value<String>? collectionId,
    Value<String>? title,
    Value<String>? sortTitle,
    Value<String>? fieldValues,
    Value<bool>? wanted,
    Value<String?>? identityKey,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<bool>? alive,
    Value<int>? rowid,
  }) {
    return ThingsCompanion(
      id: id ?? this.id,
      collectionId: collectionId ?? this.collectionId,
      title: title ?? this.title,
      sortTitle: sortTitle ?? this.sortTitle,
      fieldValues: fieldValues ?? this.fieldValues,
      wanted: wanted ?? this.wanted,
      identityKey: identityKey ?? this.identityKey,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      alive: alive ?? this.alive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (collectionId.present) {
      map['collection_id'] = Variable<String>(collectionId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (sortTitle.present) {
      map['sort_title'] = Variable<String>(sortTitle.value);
    }
    if (fieldValues.present) {
      map['field_values'] = Variable<String>(fieldValues.value);
    }
    if (wanted.present) {
      map['wanted'] = Variable<bool>(wanted.value);
    }
    if (identityKey.present) {
      map['identity_key'] = Variable<String>(identityKey.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (alive.present) {
      map['alive'] = Variable<bool>(alive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ThingsCompanion(')
          ..write('id: $id, ')
          ..write('collectionId: $collectionId, ')
          ..write('title: $title, ')
          ..write('sortTitle: $sortTitle, ')
          ..write('fieldValues: $fieldValues, ')
          ..write('wanted: $wanted, ')
          ..write('identityKey: $identityKey, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('alive: $alive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CopiesTable extends Copies with TableInfo<$CopiesTable, CopyRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CopiesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _thingIdMeta = const VerificationMeta(
    'thingId',
  );
  @override
  late final GeneratedColumn<String> thingId = GeneratedColumn<String>(
    'thing_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _conditionMeta = const VerificationMeta(
    'condition',
  );
  @override
  late final GeneratedColumn<String> condition = GeneratedColumn<String>(
    'condition',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _paidMinorMeta = const VerificationMeta(
    'paidMinor',
  );
  @override
  late final GeneratedColumn<int> paidMinor = GeneratedColumn<int>(
    'paid_minor',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _paidCurrencyMeta = const VerificationMeta(
    'paidCurrency',
  );
  @override
  late final GeneratedColumn<String> paidCurrency = GeneratedColumn<String>(
    'paid_currency',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _acquiredMeta = const VerificationMeta(
    'acquired',
  );
  @override
  late final GeneratedColumn<String> acquired = GeneratedColumn<String>(
    'acquired',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _locationIdMeta = const VerificationMeta(
    'locationId',
  );
  @override
  late final GeneratedColumn<String> locationId = GeneratedColumn<String>(
    'location_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fieldValuesMeta = const VerificationMeta(
    'fieldValues',
  );
  @override
  late final GeneratedColumn<String> fieldValues = GeneratedColumn<String>(
    'field_values',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _aliveMeta = const VerificationMeta('alive');
  @override
  late final GeneratedColumn<bool> alive = GeneratedColumn<bool>(
    'alive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alive" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    thingId,
    condition,
    paidMinor,
    paidCurrency,
    acquired,
    locationId,
    notes,
    fieldValues,
    createdAt,
    alive,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'copies';
  @override
  VerificationContext validateIntegrity(
    Insertable<CopyRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('thing_id')) {
      context.handle(
        _thingIdMeta,
        thingId.isAcceptableOrUnknown(data['thing_id']!, _thingIdMeta),
      );
    } else if (isInserting) {
      context.missing(_thingIdMeta);
    }
    if (data.containsKey('condition')) {
      context.handle(
        _conditionMeta,
        condition.isAcceptableOrUnknown(data['condition']!, _conditionMeta),
      );
    }
    if (data.containsKey('paid_minor')) {
      context.handle(
        _paidMinorMeta,
        paidMinor.isAcceptableOrUnknown(data['paid_minor']!, _paidMinorMeta),
      );
    }
    if (data.containsKey('paid_currency')) {
      context.handle(
        _paidCurrencyMeta,
        paidCurrency.isAcceptableOrUnknown(
          data['paid_currency']!,
          _paidCurrencyMeta,
        ),
      );
    }
    if (data.containsKey('acquired')) {
      context.handle(
        _acquiredMeta,
        acquired.isAcceptableOrUnknown(data['acquired']!, _acquiredMeta),
      );
    }
    if (data.containsKey('location_id')) {
      context.handle(
        _locationIdMeta,
        locationId.isAcceptableOrUnknown(data['location_id']!, _locationIdMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    } else if (isInserting) {
      context.missing(_notesMeta);
    }
    if (data.containsKey('field_values')) {
      context.handle(
        _fieldValuesMeta,
        fieldValues.isAcceptableOrUnknown(
          data['field_values']!,
          _fieldValuesMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fieldValuesMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('alive')) {
      context.handle(
        _aliveMeta,
        alive.isAcceptableOrUnknown(data['alive']!, _aliveMeta),
      );
    } else if (isInserting) {
      context.missing(_aliveMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CopyRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CopyRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      thingId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}thing_id'],
      )!,
      condition: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}condition'],
      ),
      paidMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}paid_minor'],
      ),
      paidCurrency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}paid_currency'],
      ),
      acquired: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}acquired'],
      ),
      locationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location_id'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      fieldValues: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field_values'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      alive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alive'],
      )!,
    );
  }

  @override
  $CopiesTable createAlias(String alias) {
    return $CopiesTable(attachedDatabase, alias);
  }
}

class CopyRow extends DataClass implements Insertable<CopyRow> {
  final String id;
  final String thingId;
  final String? condition;
  final int? paidMinor;
  final String? paidCurrency;
  final String? acquired;
  final String? locationId;
  final String notes;
  final String fieldValues;
  final int createdAt;
  final bool alive;
  const CopyRow({
    required this.id,
    required this.thingId,
    this.condition,
    this.paidMinor,
    this.paidCurrency,
    this.acquired,
    this.locationId,
    required this.notes,
    required this.fieldValues,
    required this.createdAt,
    required this.alive,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['thing_id'] = Variable<String>(thingId);
    if (!nullToAbsent || condition != null) {
      map['condition'] = Variable<String>(condition);
    }
    if (!nullToAbsent || paidMinor != null) {
      map['paid_minor'] = Variable<int>(paidMinor);
    }
    if (!nullToAbsent || paidCurrency != null) {
      map['paid_currency'] = Variable<String>(paidCurrency);
    }
    if (!nullToAbsent || acquired != null) {
      map['acquired'] = Variable<String>(acquired);
    }
    if (!nullToAbsent || locationId != null) {
      map['location_id'] = Variable<String>(locationId);
    }
    map['notes'] = Variable<String>(notes);
    map['field_values'] = Variable<String>(fieldValues);
    map['created_at'] = Variable<int>(createdAt);
    map['alive'] = Variable<bool>(alive);
    return map;
  }

  CopiesCompanion toCompanion(bool nullToAbsent) {
    return CopiesCompanion(
      id: Value(id),
      thingId: Value(thingId),
      condition: condition == null && nullToAbsent
          ? const Value.absent()
          : Value(condition),
      paidMinor: paidMinor == null && nullToAbsent
          ? const Value.absent()
          : Value(paidMinor),
      paidCurrency: paidCurrency == null && nullToAbsent
          ? const Value.absent()
          : Value(paidCurrency),
      acquired: acquired == null && nullToAbsent
          ? const Value.absent()
          : Value(acquired),
      locationId: locationId == null && nullToAbsent
          ? const Value.absent()
          : Value(locationId),
      notes: Value(notes),
      fieldValues: Value(fieldValues),
      createdAt: Value(createdAt),
      alive: Value(alive),
    );
  }

  factory CopyRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CopyRow(
      id: serializer.fromJson<String>(json['id']),
      thingId: serializer.fromJson<String>(json['thingId']),
      condition: serializer.fromJson<String?>(json['condition']),
      paidMinor: serializer.fromJson<int?>(json['paidMinor']),
      paidCurrency: serializer.fromJson<String?>(json['paidCurrency']),
      acquired: serializer.fromJson<String?>(json['acquired']),
      locationId: serializer.fromJson<String?>(json['locationId']),
      notes: serializer.fromJson<String>(json['notes']),
      fieldValues: serializer.fromJson<String>(json['fieldValues']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      alive: serializer.fromJson<bool>(json['alive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'thingId': serializer.toJson<String>(thingId),
      'condition': serializer.toJson<String?>(condition),
      'paidMinor': serializer.toJson<int?>(paidMinor),
      'paidCurrency': serializer.toJson<String?>(paidCurrency),
      'acquired': serializer.toJson<String?>(acquired),
      'locationId': serializer.toJson<String?>(locationId),
      'notes': serializer.toJson<String>(notes),
      'fieldValues': serializer.toJson<String>(fieldValues),
      'createdAt': serializer.toJson<int>(createdAt),
      'alive': serializer.toJson<bool>(alive),
    };
  }

  CopyRow copyWith({
    String? id,
    String? thingId,
    Value<String?> condition = const Value.absent(),
    Value<int?> paidMinor = const Value.absent(),
    Value<String?> paidCurrency = const Value.absent(),
    Value<String?> acquired = const Value.absent(),
    Value<String?> locationId = const Value.absent(),
    String? notes,
    String? fieldValues,
    int? createdAt,
    bool? alive,
  }) => CopyRow(
    id: id ?? this.id,
    thingId: thingId ?? this.thingId,
    condition: condition.present ? condition.value : this.condition,
    paidMinor: paidMinor.present ? paidMinor.value : this.paidMinor,
    paidCurrency: paidCurrency.present ? paidCurrency.value : this.paidCurrency,
    acquired: acquired.present ? acquired.value : this.acquired,
    locationId: locationId.present ? locationId.value : this.locationId,
    notes: notes ?? this.notes,
    fieldValues: fieldValues ?? this.fieldValues,
    createdAt: createdAt ?? this.createdAt,
    alive: alive ?? this.alive,
  );
  CopyRow copyWithCompanion(CopiesCompanion data) {
    return CopyRow(
      id: data.id.present ? data.id.value : this.id,
      thingId: data.thingId.present ? data.thingId.value : this.thingId,
      condition: data.condition.present ? data.condition.value : this.condition,
      paidMinor: data.paidMinor.present ? data.paidMinor.value : this.paidMinor,
      paidCurrency: data.paidCurrency.present
          ? data.paidCurrency.value
          : this.paidCurrency,
      acquired: data.acquired.present ? data.acquired.value : this.acquired,
      locationId: data.locationId.present
          ? data.locationId.value
          : this.locationId,
      notes: data.notes.present ? data.notes.value : this.notes,
      fieldValues: data.fieldValues.present
          ? data.fieldValues.value
          : this.fieldValues,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      alive: data.alive.present ? data.alive.value : this.alive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CopyRow(')
          ..write('id: $id, ')
          ..write('thingId: $thingId, ')
          ..write('condition: $condition, ')
          ..write('paidMinor: $paidMinor, ')
          ..write('paidCurrency: $paidCurrency, ')
          ..write('acquired: $acquired, ')
          ..write('locationId: $locationId, ')
          ..write('notes: $notes, ')
          ..write('fieldValues: $fieldValues, ')
          ..write('createdAt: $createdAt, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    thingId,
    condition,
    paidMinor,
    paidCurrency,
    acquired,
    locationId,
    notes,
    fieldValues,
    createdAt,
    alive,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CopyRow &&
          other.id == this.id &&
          other.thingId == this.thingId &&
          other.condition == this.condition &&
          other.paidMinor == this.paidMinor &&
          other.paidCurrency == this.paidCurrency &&
          other.acquired == this.acquired &&
          other.locationId == this.locationId &&
          other.notes == this.notes &&
          other.fieldValues == this.fieldValues &&
          other.createdAt == this.createdAt &&
          other.alive == this.alive);
}

class CopiesCompanion extends UpdateCompanion<CopyRow> {
  final Value<String> id;
  final Value<String> thingId;
  final Value<String?> condition;
  final Value<int?> paidMinor;
  final Value<String?> paidCurrency;
  final Value<String?> acquired;
  final Value<String?> locationId;
  final Value<String> notes;
  final Value<String> fieldValues;
  final Value<int> createdAt;
  final Value<bool> alive;
  final Value<int> rowid;
  const CopiesCompanion({
    this.id = const Value.absent(),
    this.thingId = const Value.absent(),
    this.condition = const Value.absent(),
    this.paidMinor = const Value.absent(),
    this.paidCurrency = const Value.absent(),
    this.acquired = const Value.absent(),
    this.locationId = const Value.absent(),
    this.notes = const Value.absent(),
    this.fieldValues = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.alive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CopiesCompanion.insert({
    required String id,
    required String thingId,
    this.condition = const Value.absent(),
    this.paidMinor = const Value.absent(),
    this.paidCurrency = const Value.absent(),
    this.acquired = const Value.absent(),
    this.locationId = const Value.absent(),
    required String notes,
    required String fieldValues,
    required int createdAt,
    required bool alive,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       thingId = Value(thingId),
       notes = Value(notes),
       fieldValues = Value(fieldValues),
       createdAt = Value(createdAt),
       alive = Value(alive);
  static Insertable<CopyRow> custom({
    Expression<String>? id,
    Expression<String>? thingId,
    Expression<String>? condition,
    Expression<int>? paidMinor,
    Expression<String>? paidCurrency,
    Expression<String>? acquired,
    Expression<String>? locationId,
    Expression<String>? notes,
    Expression<String>? fieldValues,
    Expression<int>? createdAt,
    Expression<bool>? alive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (thingId != null) 'thing_id': thingId,
      if (condition != null) 'condition': condition,
      if (paidMinor != null) 'paid_minor': paidMinor,
      if (paidCurrency != null) 'paid_currency': paidCurrency,
      if (acquired != null) 'acquired': acquired,
      if (locationId != null) 'location_id': locationId,
      if (notes != null) 'notes': notes,
      if (fieldValues != null) 'field_values': fieldValues,
      if (createdAt != null) 'created_at': createdAt,
      if (alive != null) 'alive': alive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CopiesCompanion copyWith({
    Value<String>? id,
    Value<String>? thingId,
    Value<String?>? condition,
    Value<int?>? paidMinor,
    Value<String?>? paidCurrency,
    Value<String?>? acquired,
    Value<String?>? locationId,
    Value<String>? notes,
    Value<String>? fieldValues,
    Value<int>? createdAt,
    Value<bool>? alive,
    Value<int>? rowid,
  }) {
    return CopiesCompanion(
      id: id ?? this.id,
      thingId: thingId ?? this.thingId,
      condition: condition ?? this.condition,
      paidMinor: paidMinor ?? this.paidMinor,
      paidCurrency: paidCurrency ?? this.paidCurrency,
      acquired: acquired ?? this.acquired,
      locationId: locationId ?? this.locationId,
      notes: notes ?? this.notes,
      fieldValues: fieldValues ?? this.fieldValues,
      createdAt: createdAt ?? this.createdAt,
      alive: alive ?? this.alive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (thingId.present) {
      map['thing_id'] = Variable<String>(thingId.value);
    }
    if (condition.present) {
      map['condition'] = Variable<String>(condition.value);
    }
    if (paidMinor.present) {
      map['paid_minor'] = Variable<int>(paidMinor.value);
    }
    if (paidCurrency.present) {
      map['paid_currency'] = Variable<String>(paidCurrency.value);
    }
    if (acquired.present) {
      map['acquired'] = Variable<String>(acquired.value);
    }
    if (locationId.present) {
      map['location_id'] = Variable<String>(locationId.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (fieldValues.present) {
      map['field_values'] = Variable<String>(fieldValues.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (alive.present) {
      map['alive'] = Variable<bool>(alive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CopiesCompanion(')
          ..write('id: $id, ')
          ..write('thingId: $thingId, ')
          ..write('condition: $condition, ')
          ..write('paidMinor: $paidMinor, ')
          ..write('paidCurrency: $paidCurrency, ')
          ..write('acquired: $acquired, ')
          ..write('locationId: $locationId, ')
          ..write('notes: $notes, ')
          ..write('fieldValues: $fieldValues, ')
          ..write('createdAt: $createdAt, ')
          ..write('alive: $alive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SetsTable extends Sets with TableInfo<$SetsTable, SetRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _collectionIdMeta = const VerificationMeta(
    'collectionId',
  );
  @override
  late final GeneratedColumn<String> collectionId = GeneratedColumn<String>(
    'collection_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _checklistIdMeta = const VerificationMeta(
    'checklistId',
  );
  @override
  late final GeneratedColumn<String> checklistId = GeneratedColumn<String>(
    'checklist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _checklistVersionMeta = const VerificationMeta(
    'checklistVersion',
  );
  @override
  late final GeneratedColumn<int> checklistVersion = GeneratedColumn<int>(
    'checklist_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _authorMeta = const VerificationMeta('author');
  @override
  late final GeneratedColumn<String> author = GeneratedColumn<String>(
    'author',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _aliveMeta = const VerificationMeta('alive');
  @override
  late final GeneratedColumn<bool> alive = GeneratedColumn<bool>(
    'alive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alive" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    collectionId,
    name,
    checklistId,
    checklistVersion,
    author,
    source,
    createdAt,
    alive,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sets';
  @override
  VerificationContext validateIntegrity(
    Insertable<SetRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('collection_id')) {
      context.handle(
        _collectionIdMeta,
        collectionId.isAcceptableOrUnknown(
          data['collection_id']!,
          _collectionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_collectionIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('checklist_id')) {
      context.handle(
        _checklistIdMeta,
        checklistId.isAcceptableOrUnknown(
          data['checklist_id']!,
          _checklistIdMeta,
        ),
      );
    }
    if (data.containsKey('checklist_version')) {
      context.handle(
        _checklistVersionMeta,
        checklistVersion.isAcceptableOrUnknown(
          data['checklist_version']!,
          _checklistVersionMeta,
        ),
      );
    }
    if (data.containsKey('author')) {
      context.handle(
        _authorMeta,
        author.isAcceptableOrUnknown(data['author']!, _authorMeta),
      );
    } else if (isInserting) {
      context.missing(_authorMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('alive')) {
      context.handle(
        _aliveMeta,
        alive.isAcceptableOrUnknown(data['alive']!, _aliveMeta),
      );
    } else if (isInserting) {
      context.missing(_aliveMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SetRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SetRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      collectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}collection_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      checklistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}checklist_id'],
      ),
      checklistVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}checklist_version'],
      ),
      author: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}author'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      alive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alive'],
      )!,
    );
  }

  @override
  $SetsTable createAlias(String alias) {
    return $SetsTable(attachedDatabase, alias);
  }
}

class SetRow extends DataClass implements Insertable<SetRow> {
  final String id;
  final String collectionId;
  final String name;
  final String? checklistId;
  final int? checklistVersion;
  final String author;

  /// The lookup source of the entries, if there is one.
  final String? source;
  final int createdAt;
  final bool alive;
  const SetRow({
    required this.id,
    required this.collectionId,
    required this.name,
    this.checklistId,
    this.checklistVersion,
    required this.author,
    this.source,
    required this.createdAt,
    required this.alive,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['collection_id'] = Variable<String>(collectionId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || checklistId != null) {
      map['checklist_id'] = Variable<String>(checklistId);
    }
    if (!nullToAbsent || checklistVersion != null) {
      map['checklist_version'] = Variable<int>(checklistVersion);
    }
    map['author'] = Variable<String>(author);
    if (!nullToAbsent || source != null) {
      map['source'] = Variable<String>(source);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['alive'] = Variable<bool>(alive);
    return map;
  }

  SetsCompanion toCompanion(bool nullToAbsent) {
    return SetsCompanion(
      id: Value(id),
      collectionId: Value(collectionId),
      name: Value(name),
      checklistId: checklistId == null && nullToAbsent
          ? const Value.absent()
          : Value(checklistId),
      checklistVersion: checklistVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(checklistVersion),
      author: Value(author),
      source: source == null && nullToAbsent
          ? const Value.absent()
          : Value(source),
      createdAt: Value(createdAt),
      alive: Value(alive),
    );
  }

  factory SetRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SetRow(
      id: serializer.fromJson<String>(json['id']),
      collectionId: serializer.fromJson<String>(json['collectionId']),
      name: serializer.fromJson<String>(json['name']),
      checklistId: serializer.fromJson<String?>(json['checklistId']),
      checklistVersion: serializer.fromJson<int?>(json['checklistVersion']),
      author: serializer.fromJson<String>(json['author']),
      source: serializer.fromJson<String?>(json['source']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      alive: serializer.fromJson<bool>(json['alive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'collectionId': serializer.toJson<String>(collectionId),
      'name': serializer.toJson<String>(name),
      'checklistId': serializer.toJson<String?>(checklistId),
      'checklistVersion': serializer.toJson<int?>(checklistVersion),
      'author': serializer.toJson<String>(author),
      'source': serializer.toJson<String?>(source),
      'createdAt': serializer.toJson<int>(createdAt),
      'alive': serializer.toJson<bool>(alive),
    };
  }

  SetRow copyWith({
    String? id,
    String? collectionId,
    String? name,
    Value<String?> checklistId = const Value.absent(),
    Value<int?> checklistVersion = const Value.absent(),
    String? author,
    Value<String?> source = const Value.absent(),
    int? createdAt,
    bool? alive,
  }) => SetRow(
    id: id ?? this.id,
    collectionId: collectionId ?? this.collectionId,
    name: name ?? this.name,
    checklistId: checklistId.present ? checklistId.value : this.checklistId,
    checklistVersion: checklistVersion.present
        ? checklistVersion.value
        : this.checklistVersion,
    author: author ?? this.author,
    source: source.present ? source.value : this.source,
    createdAt: createdAt ?? this.createdAt,
    alive: alive ?? this.alive,
  );
  SetRow copyWithCompanion(SetsCompanion data) {
    return SetRow(
      id: data.id.present ? data.id.value : this.id,
      collectionId: data.collectionId.present
          ? data.collectionId.value
          : this.collectionId,
      name: data.name.present ? data.name.value : this.name,
      checklistId: data.checklistId.present
          ? data.checklistId.value
          : this.checklistId,
      checklistVersion: data.checklistVersion.present
          ? data.checklistVersion.value
          : this.checklistVersion,
      author: data.author.present ? data.author.value : this.author,
      source: data.source.present ? data.source.value : this.source,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      alive: data.alive.present ? data.alive.value : this.alive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SetRow(')
          ..write('id: $id, ')
          ..write('collectionId: $collectionId, ')
          ..write('name: $name, ')
          ..write('checklistId: $checklistId, ')
          ..write('checklistVersion: $checklistVersion, ')
          ..write('author: $author, ')
          ..write('source: $source, ')
          ..write('createdAt: $createdAt, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    collectionId,
    name,
    checklistId,
    checklistVersion,
    author,
    source,
    createdAt,
    alive,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SetRow &&
          other.id == this.id &&
          other.collectionId == this.collectionId &&
          other.name == this.name &&
          other.checklistId == this.checklistId &&
          other.checklistVersion == this.checklistVersion &&
          other.author == this.author &&
          other.source == this.source &&
          other.createdAt == this.createdAt &&
          other.alive == this.alive);
}

class SetsCompanion extends UpdateCompanion<SetRow> {
  final Value<String> id;
  final Value<String> collectionId;
  final Value<String> name;
  final Value<String?> checklistId;
  final Value<int?> checklistVersion;
  final Value<String> author;
  final Value<String?> source;
  final Value<int> createdAt;
  final Value<bool> alive;
  final Value<int> rowid;
  const SetsCompanion({
    this.id = const Value.absent(),
    this.collectionId = const Value.absent(),
    this.name = const Value.absent(),
    this.checklistId = const Value.absent(),
    this.checklistVersion = const Value.absent(),
    this.author = const Value.absent(),
    this.source = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.alive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SetsCompanion.insert({
    required String id,
    required String collectionId,
    required String name,
    this.checklistId = const Value.absent(),
    this.checklistVersion = const Value.absent(),
    required String author,
    this.source = const Value.absent(),
    required int createdAt,
    required bool alive,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       collectionId = Value(collectionId),
       name = Value(name),
       author = Value(author),
       createdAt = Value(createdAt),
       alive = Value(alive);
  static Insertable<SetRow> custom({
    Expression<String>? id,
    Expression<String>? collectionId,
    Expression<String>? name,
    Expression<String>? checklistId,
    Expression<int>? checklistVersion,
    Expression<String>? author,
    Expression<String>? source,
    Expression<int>? createdAt,
    Expression<bool>? alive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (collectionId != null) 'collection_id': collectionId,
      if (name != null) 'name': name,
      if (checklistId != null) 'checklist_id': checklistId,
      if (checklistVersion != null) 'checklist_version': checklistVersion,
      if (author != null) 'author': author,
      if (source != null) 'source': source,
      if (createdAt != null) 'created_at': createdAt,
      if (alive != null) 'alive': alive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SetsCompanion copyWith({
    Value<String>? id,
    Value<String>? collectionId,
    Value<String>? name,
    Value<String?>? checklistId,
    Value<int?>? checklistVersion,
    Value<String>? author,
    Value<String?>? source,
    Value<int>? createdAt,
    Value<bool>? alive,
    Value<int>? rowid,
  }) {
    return SetsCompanion(
      id: id ?? this.id,
      collectionId: collectionId ?? this.collectionId,
      name: name ?? this.name,
      checklistId: checklistId ?? this.checklistId,
      checklistVersion: checklistVersion ?? this.checklistVersion,
      author: author ?? this.author,
      source: source ?? this.source,
      createdAt: createdAt ?? this.createdAt,
      alive: alive ?? this.alive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (collectionId.present) {
      map['collection_id'] = Variable<String>(collectionId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (checklistId.present) {
      map['checklist_id'] = Variable<String>(checklistId.value);
    }
    if (checklistVersion.present) {
      map['checklist_version'] = Variable<int>(checklistVersion.value);
    }
    if (author.present) {
      map['author'] = Variable<String>(author.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (alive.present) {
      map['alive'] = Variable<bool>(alive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SetsCompanion(')
          ..write('id: $id, ')
          ..write('collectionId: $collectionId, ')
          ..write('name: $name, ')
          ..write('checklistId: $checklistId, ')
          ..write('checklistVersion: $checklistVersion, ')
          ..write('author: $author, ')
          ..write('source: $source, ')
          ..write('createdAt: $createdAt, ')
          ..write('alive: $alive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SetEntriesTable extends SetEntries
    with TableInfo<$SetEntriesTable, EntryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SetEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _setIdMeta = const VerificationMeta('setId');
  @override
  late final GeneratedColumn<String> setId = GeneratedColumn<String>(
    'set_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _checklistEntryIdMeta = const VerificationMeta(
    'checklistEntryId',
  );
  @override
  late final GeneratedColumn<String> checklistEntryId = GeneratedColumn<String>(
    'checklist_entry_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _numberMeta = const VerificationMeta('number');
  @override
  late final GeneratedColumn<String> number = GeneratedColumn<String>(
    'number',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _variantMeta = const VerificationMeta(
    'variant',
  );
  @override
  late final GeneratedColumn<String> variant = GeneratedColumn<String>(
    'variant',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fieldValuesMeta = const VerificationMeta(
    'fieldValues',
  );
  @override
  late final GeneratedColumn<String> fieldValues = GeneratedColumn<String>(
    'field_values',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _thingIdMeta = const VerificationMeta(
    'thingId',
  );
  @override
  late final GeneratedColumn<String> thingId = GeneratedColumn<String>(
    'thing_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<double> position = GeneratedColumn<double>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _aliveMeta = const VerificationMeta('alive');
  @override
  late final GeneratedColumn<bool> alive = GeneratedColumn<bool>(
    'alive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alive" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    setId,
    checklistEntryId,
    label,
    number,
    variant,
    fieldValues,
    thingId,
    position,
    alive,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'set_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<EntryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('set_id')) {
      context.handle(
        _setIdMeta,
        setId.isAcceptableOrUnknown(data['set_id']!, _setIdMeta),
      );
    } else if (isInserting) {
      context.missing(_setIdMeta);
    }
    if (data.containsKey('checklist_entry_id')) {
      context.handle(
        _checklistEntryIdMeta,
        checklistEntryId.isAcceptableOrUnknown(
          data['checklist_entry_id']!,
          _checklistEntryIdMeta,
        ),
      );
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    if (data.containsKey('number')) {
      context.handle(
        _numberMeta,
        number.isAcceptableOrUnknown(data['number']!, _numberMeta),
      );
    }
    if (data.containsKey('variant')) {
      context.handle(
        _variantMeta,
        variant.isAcceptableOrUnknown(data['variant']!, _variantMeta),
      );
    }
    if (data.containsKey('field_values')) {
      context.handle(
        _fieldValuesMeta,
        fieldValues.isAcceptableOrUnknown(
          data['field_values']!,
          _fieldValuesMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fieldValuesMeta);
    }
    if (data.containsKey('thing_id')) {
      context.handle(
        _thingIdMeta,
        thingId.isAcceptableOrUnknown(data['thing_id']!, _thingIdMeta),
      );
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('alive')) {
      context.handle(
        _aliveMeta,
        alive.isAcceptableOrUnknown(data['alive']!, _aliveMeta),
      );
    } else if (isInserting) {
      context.missing(_aliveMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EntryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EntryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      setId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}set_id'],
      )!,
      checklistEntryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}checklist_entry_id'],
      ),
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
      number: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}number'],
      ),
      variant: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variant'],
      ),
      fieldValues: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field_values'],
      )!,
      thingId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}thing_id'],
      ),
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}position'],
      )!,
      alive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alive'],
      )!,
    );
  }

  @override
  $SetEntriesTable createAlias(String alias) {
    return $SetEntriesTable(attachedDatabase, alias);
  }
}

class EntryRow extends DataClass implements Insertable<EntryRow> {
  final String id;
  final String setId;
  final String? checklistEntryId;
  final String label;
  final String? number;
  final String? variant;
  final String fieldValues;
  final String? thingId;
  final double position;
  final bool alive;
  const EntryRow({
    required this.id,
    required this.setId,
    this.checklistEntryId,
    required this.label,
    this.number,
    this.variant,
    required this.fieldValues,
    this.thingId,
    required this.position,
    required this.alive,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['set_id'] = Variable<String>(setId);
    if (!nullToAbsent || checklistEntryId != null) {
      map['checklist_entry_id'] = Variable<String>(checklistEntryId);
    }
    map['label'] = Variable<String>(label);
    if (!nullToAbsent || number != null) {
      map['number'] = Variable<String>(number);
    }
    if (!nullToAbsent || variant != null) {
      map['variant'] = Variable<String>(variant);
    }
    map['field_values'] = Variable<String>(fieldValues);
    if (!nullToAbsent || thingId != null) {
      map['thing_id'] = Variable<String>(thingId);
    }
    map['position'] = Variable<double>(position);
    map['alive'] = Variable<bool>(alive);
    return map;
  }

  SetEntriesCompanion toCompanion(bool nullToAbsent) {
    return SetEntriesCompanion(
      id: Value(id),
      setId: Value(setId),
      checklistEntryId: checklistEntryId == null && nullToAbsent
          ? const Value.absent()
          : Value(checklistEntryId),
      label: Value(label),
      number: number == null && nullToAbsent
          ? const Value.absent()
          : Value(number),
      variant: variant == null && nullToAbsent
          ? const Value.absent()
          : Value(variant),
      fieldValues: Value(fieldValues),
      thingId: thingId == null && nullToAbsent
          ? const Value.absent()
          : Value(thingId),
      position: Value(position),
      alive: Value(alive),
    );
  }

  factory EntryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EntryRow(
      id: serializer.fromJson<String>(json['id']),
      setId: serializer.fromJson<String>(json['setId']),
      checklistEntryId: serializer.fromJson<String?>(json['checklistEntryId']),
      label: serializer.fromJson<String>(json['label']),
      number: serializer.fromJson<String?>(json['number']),
      variant: serializer.fromJson<String?>(json['variant']),
      fieldValues: serializer.fromJson<String>(json['fieldValues']),
      thingId: serializer.fromJson<String?>(json['thingId']),
      position: serializer.fromJson<double>(json['position']),
      alive: serializer.fromJson<bool>(json['alive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'setId': serializer.toJson<String>(setId),
      'checklistEntryId': serializer.toJson<String?>(checklistEntryId),
      'label': serializer.toJson<String>(label),
      'number': serializer.toJson<String?>(number),
      'variant': serializer.toJson<String?>(variant),
      'fieldValues': serializer.toJson<String>(fieldValues),
      'thingId': serializer.toJson<String?>(thingId),
      'position': serializer.toJson<double>(position),
      'alive': serializer.toJson<bool>(alive),
    };
  }

  EntryRow copyWith({
    String? id,
    String? setId,
    Value<String?> checklistEntryId = const Value.absent(),
    String? label,
    Value<String?> number = const Value.absent(),
    Value<String?> variant = const Value.absent(),
    String? fieldValues,
    Value<String?> thingId = const Value.absent(),
    double? position,
    bool? alive,
  }) => EntryRow(
    id: id ?? this.id,
    setId: setId ?? this.setId,
    checklistEntryId: checklistEntryId.present
        ? checklistEntryId.value
        : this.checklistEntryId,
    label: label ?? this.label,
    number: number.present ? number.value : this.number,
    variant: variant.present ? variant.value : this.variant,
    fieldValues: fieldValues ?? this.fieldValues,
    thingId: thingId.present ? thingId.value : this.thingId,
    position: position ?? this.position,
    alive: alive ?? this.alive,
  );
  EntryRow copyWithCompanion(SetEntriesCompanion data) {
    return EntryRow(
      id: data.id.present ? data.id.value : this.id,
      setId: data.setId.present ? data.setId.value : this.setId,
      checklistEntryId: data.checklistEntryId.present
          ? data.checklistEntryId.value
          : this.checklistEntryId,
      label: data.label.present ? data.label.value : this.label,
      number: data.number.present ? data.number.value : this.number,
      variant: data.variant.present ? data.variant.value : this.variant,
      fieldValues: data.fieldValues.present
          ? data.fieldValues.value
          : this.fieldValues,
      thingId: data.thingId.present ? data.thingId.value : this.thingId,
      position: data.position.present ? data.position.value : this.position,
      alive: data.alive.present ? data.alive.value : this.alive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EntryRow(')
          ..write('id: $id, ')
          ..write('setId: $setId, ')
          ..write('checklistEntryId: $checklistEntryId, ')
          ..write('label: $label, ')
          ..write('number: $number, ')
          ..write('variant: $variant, ')
          ..write('fieldValues: $fieldValues, ')
          ..write('thingId: $thingId, ')
          ..write('position: $position, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    setId,
    checklistEntryId,
    label,
    number,
    variant,
    fieldValues,
    thingId,
    position,
    alive,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EntryRow &&
          other.id == this.id &&
          other.setId == this.setId &&
          other.checklistEntryId == this.checklistEntryId &&
          other.label == this.label &&
          other.number == this.number &&
          other.variant == this.variant &&
          other.fieldValues == this.fieldValues &&
          other.thingId == this.thingId &&
          other.position == this.position &&
          other.alive == this.alive);
}

class SetEntriesCompanion extends UpdateCompanion<EntryRow> {
  final Value<String> id;
  final Value<String> setId;
  final Value<String?> checklistEntryId;
  final Value<String> label;
  final Value<String?> number;
  final Value<String?> variant;
  final Value<String> fieldValues;
  final Value<String?> thingId;
  final Value<double> position;
  final Value<bool> alive;
  final Value<int> rowid;
  const SetEntriesCompanion({
    this.id = const Value.absent(),
    this.setId = const Value.absent(),
    this.checklistEntryId = const Value.absent(),
    this.label = const Value.absent(),
    this.number = const Value.absent(),
    this.variant = const Value.absent(),
    this.fieldValues = const Value.absent(),
    this.thingId = const Value.absent(),
    this.position = const Value.absent(),
    this.alive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SetEntriesCompanion.insert({
    required String id,
    required String setId,
    this.checklistEntryId = const Value.absent(),
    required String label,
    this.number = const Value.absent(),
    this.variant = const Value.absent(),
    required String fieldValues,
    this.thingId = const Value.absent(),
    required double position,
    required bool alive,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       setId = Value(setId),
       label = Value(label),
       fieldValues = Value(fieldValues),
       position = Value(position),
       alive = Value(alive);
  static Insertable<EntryRow> custom({
    Expression<String>? id,
    Expression<String>? setId,
    Expression<String>? checklistEntryId,
    Expression<String>? label,
    Expression<String>? number,
    Expression<String>? variant,
    Expression<String>? fieldValues,
    Expression<String>? thingId,
    Expression<double>? position,
    Expression<bool>? alive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (setId != null) 'set_id': setId,
      if (checklistEntryId != null) 'checklist_entry_id': checklistEntryId,
      if (label != null) 'label': label,
      if (number != null) 'number': number,
      if (variant != null) 'variant': variant,
      if (fieldValues != null) 'field_values': fieldValues,
      if (thingId != null) 'thing_id': thingId,
      if (position != null) 'position': position,
      if (alive != null) 'alive': alive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SetEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? setId,
    Value<String?>? checklistEntryId,
    Value<String>? label,
    Value<String?>? number,
    Value<String?>? variant,
    Value<String>? fieldValues,
    Value<String?>? thingId,
    Value<double>? position,
    Value<bool>? alive,
    Value<int>? rowid,
  }) {
    return SetEntriesCompanion(
      id: id ?? this.id,
      setId: setId ?? this.setId,
      checklistEntryId: checklistEntryId ?? this.checklistEntryId,
      label: label ?? this.label,
      number: number ?? this.number,
      variant: variant ?? this.variant,
      fieldValues: fieldValues ?? this.fieldValues,
      thingId: thingId ?? this.thingId,
      position: position ?? this.position,
      alive: alive ?? this.alive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (setId.present) {
      map['set_id'] = Variable<String>(setId.value);
    }
    if (checklistEntryId.present) {
      map['checklist_entry_id'] = Variable<String>(checklistEntryId.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (number.present) {
      map['number'] = Variable<String>(number.value);
    }
    if (variant.present) {
      map['variant'] = Variable<String>(variant.value);
    }
    if (fieldValues.present) {
      map['field_values'] = Variable<String>(fieldValues.value);
    }
    if (thingId.present) {
      map['thing_id'] = Variable<String>(thingId.value);
    }
    if (position.present) {
      map['position'] = Variable<double>(position.value);
    }
    if (alive.present) {
      map['alive'] = Variable<bool>(alive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SetEntriesCompanion(')
          ..write('id: $id, ')
          ..write('setId: $setId, ')
          ..write('checklistEntryId: $checklistEntryId, ')
          ..write('label: $label, ')
          ..write('number: $number, ')
          ..write('variant: $variant, ')
          ..write('fieldValues: $fieldValues, ')
          ..write('thingId: $thingId, ')
          ..write('position: $position, ')
          ..write('alive: $alive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocationsTable extends Locations
    with TableInfo<$LocationsTable, LocationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _parentIdMeta = const VerificationMeta(
    'parentId',
  );
  @override
  late final GeneratedColumn<String> parentId = GeneratedColumn<String>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _freedMeta = const VerificationMeta('freed');
  @override
  late final GeneratedColumn<bool> freed = GeneratedColumn<bool>(
    'freed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("freed" IN (0, 1))',
    ),
  );
  static const VerificationMeta _aliveMeta = const VerificationMeta('alive');
  @override
  late final GeneratedColumn<bool> alive = GeneratedColumn<bool>(
    'alive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alive" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, parentId, freed, alive];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'locations';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    if (data.containsKey('freed')) {
      context.handle(
        _freedMeta,
        freed.isAcceptableOrUnknown(data['freed']!, _freedMeta),
      );
    } else if (isInserting) {
      context.missing(_freedMeta);
    }
    if (data.containsKey('alive')) {
      context.handle(
        _aliveMeta,
        alive.isAcceptableOrUnknown(data['alive']!, _aliveMeta),
      );
    } else if (isInserting) {
      context.missing(_aliveMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocationRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_id'],
      ),
      freed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}freed'],
      )!,
      alive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alive'],
      )!,
    );
  }

  @override
  $LocationsTable createAlias(String alias) {
    return $LocationsTable(attachedDatabase, alias);
  }
}

class LocationRow extends DataClass implements Insertable<LocationRow> {
  final String id;
  final String name;

  /// The parent after the app breaks each loop.
  final String? parentId;

  /// True if the app put this location at the top level to break a loop.
  final bool freed;
  final bool alive;
  const LocationRow({
    required this.id,
    required this.name,
    this.parentId,
    required this.freed,
    required this.alive,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<String>(parentId);
    }
    map['freed'] = Variable<bool>(freed);
    map['alive'] = Variable<bool>(alive);
    return map;
  }

  LocationsCompanion toCompanion(bool nullToAbsent) {
    return LocationsCompanion(
      id: Value(id),
      name: Value(name),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      freed: Value(freed),
      alive: Value(alive),
    );
  }

  factory LocationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocationRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      parentId: serializer.fromJson<String?>(json['parentId']),
      freed: serializer.fromJson<bool>(json['freed']),
      alive: serializer.fromJson<bool>(json['alive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'parentId': serializer.toJson<String?>(parentId),
      'freed': serializer.toJson<bool>(freed),
      'alive': serializer.toJson<bool>(alive),
    };
  }

  LocationRow copyWith({
    String? id,
    String? name,
    Value<String?> parentId = const Value.absent(),
    bool? freed,
    bool? alive,
  }) => LocationRow(
    id: id ?? this.id,
    name: name ?? this.name,
    parentId: parentId.present ? parentId.value : this.parentId,
    freed: freed ?? this.freed,
    alive: alive ?? this.alive,
  );
  LocationRow copyWithCompanion(LocationsCompanion data) {
    return LocationRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      freed: data.freed.present ? data.freed.value : this.freed,
      alive: data.alive.present ? data.alive.value : this.alive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocationRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('parentId: $parentId, ')
          ..write('freed: $freed, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, parentId, freed, alive);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocationRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.parentId == this.parentId &&
          other.freed == this.freed &&
          other.alive == this.alive);
}

class LocationsCompanion extends UpdateCompanion<LocationRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String?> parentId;
  final Value<bool> freed;
  final Value<bool> alive;
  final Value<int> rowid;
  const LocationsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.parentId = const Value.absent(),
    this.freed = const Value.absent(),
    this.alive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocationsCompanion.insert({
    required String id,
    required String name,
    this.parentId = const Value.absent(),
    required bool freed,
    required bool alive,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       freed = Value(freed),
       alive = Value(alive);
  static Insertable<LocationRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? parentId,
    Expression<bool>? freed,
    Expression<bool>? alive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (parentId != null) 'parent_id': parentId,
      if (freed != null) 'freed': freed,
      if (alive != null) 'alive': alive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocationsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String?>? parentId,
    Value<bool>? freed,
    Value<bool>? alive,
    Value<int>? rowid,
  }) {
    return LocationsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      parentId: parentId ?? this.parentId,
      freed: freed ?? this.freed,
      alive: alive ?? this.alive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<String>(parentId.value);
    }
    if (freed.present) {
      map['freed'] = Variable<bool>(freed.value);
    }
    if (alive.present) {
      map['alive'] = Variable<bool>(alive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocationsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('parentId: $parentId, ')
          ..write('freed: $freed, ')
          ..write('alive: $alive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LoansTable extends Loans with TableInfo<$LoansTable, LoanRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LoansTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _copyIdMeta = const VerificationMeta('copyId');
  @override
  late final GeneratedColumn<String> copyId = GeneratedColumn<String>(
    'copy_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _borrowerMeta = const VerificationMeta(
    'borrower',
  );
  @override
  late final GeneratedColumn<String> borrower = GeneratedColumn<String>(
    'borrower',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateOutMeta = const VerificationMeta(
    'dateOut',
  );
  @override
  late final GeneratedColumn<String> dateOut = GeneratedColumn<String>(
    'date_out',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateDueMeta = const VerificationMeta(
    'dateDue',
  );
  @override
  late final GeneratedColumn<String> dateDue = GeneratedColumn<String>(
    'date_due',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dateReturnedMeta = const VerificationMeta(
    'dateReturned',
  );
  @override
  late final GeneratedColumn<String> dateReturned = GeneratedColumn<String>(
    'date_returned',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _aliveMeta = const VerificationMeta('alive');
  @override
  late final GeneratedColumn<bool> alive = GeneratedColumn<bool>(
    'alive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alive" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    copyId,
    borrower,
    dateOut,
    dateDue,
    dateReturned,
    alive,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'loans';
  @override
  VerificationContext validateIntegrity(
    Insertable<LoanRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('copy_id')) {
      context.handle(
        _copyIdMeta,
        copyId.isAcceptableOrUnknown(data['copy_id']!, _copyIdMeta),
      );
    } else if (isInserting) {
      context.missing(_copyIdMeta);
    }
    if (data.containsKey('borrower')) {
      context.handle(
        _borrowerMeta,
        borrower.isAcceptableOrUnknown(data['borrower']!, _borrowerMeta),
      );
    } else if (isInserting) {
      context.missing(_borrowerMeta);
    }
    if (data.containsKey('date_out')) {
      context.handle(
        _dateOutMeta,
        dateOut.isAcceptableOrUnknown(data['date_out']!, _dateOutMeta),
      );
    } else if (isInserting) {
      context.missing(_dateOutMeta);
    }
    if (data.containsKey('date_due')) {
      context.handle(
        _dateDueMeta,
        dateDue.isAcceptableOrUnknown(data['date_due']!, _dateDueMeta),
      );
    }
    if (data.containsKey('date_returned')) {
      context.handle(
        _dateReturnedMeta,
        dateReturned.isAcceptableOrUnknown(
          data['date_returned']!,
          _dateReturnedMeta,
        ),
      );
    }
    if (data.containsKey('alive')) {
      context.handle(
        _aliveMeta,
        alive.isAcceptableOrUnknown(data['alive']!, _aliveMeta),
      );
    } else if (isInserting) {
      context.missing(_aliveMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LoanRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LoanRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      copyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}copy_id'],
      )!,
      borrower: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}borrower'],
      )!,
      dateOut: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_out'],
      )!,
      dateDue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_due'],
      ),
      dateReturned: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_returned'],
      ),
      alive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alive'],
      )!,
    );
  }

  @override
  $LoansTable createAlias(String alias) {
    return $LoansTable(attachedDatabase, alias);
  }
}

class LoanRow extends DataClass implements Insertable<LoanRow> {
  final String id;
  final String copyId;
  final String borrower;
  final String dateOut;
  final String? dateDue;
  final String? dateReturned;
  final bool alive;
  const LoanRow({
    required this.id,
    required this.copyId,
    required this.borrower,
    required this.dateOut,
    this.dateDue,
    this.dateReturned,
    required this.alive,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['copy_id'] = Variable<String>(copyId);
    map['borrower'] = Variable<String>(borrower);
    map['date_out'] = Variable<String>(dateOut);
    if (!nullToAbsent || dateDue != null) {
      map['date_due'] = Variable<String>(dateDue);
    }
    if (!nullToAbsent || dateReturned != null) {
      map['date_returned'] = Variable<String>(dateReturned);
    }
    map['alive'] = Variable<bool>(alive);
    return map;
  }

  LoansCompanion toCompanion(bool nullToAbsent) {
    return LoansCompanion(
      id: Value(id),
      copyId: Value(copyId),
      borrower: Value(borrower),
      dateOut: Value(dateOut),
      dateDue: dateDue == null && nullToAbsent
          ? const Value.absent()
          : Value(dateDue),
      dateReturned: dateReturned == null && nullToAbsent
          ? const Value.absent()
          : Value(dateReturned),
      alive: Value(alive),
    );
  }

  factory LoanRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LoanRow(
      id: serializer.fromJson<String>(json['id']),
      copyId: serializer.fromJson<String>(json['copyId']),
      borrower: serializer.fromJson<String>(json['borrower']),
      dateOut: serializer.fromJson<String>(json['dateOut']),
      dateDue: serializer.fromJson<String?>(json['dateDue']),
      dateReturned: serializer.fromJson<String?>(json['dateReturned']),
      alive: serializer.fromJson<bool>(json['alive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'copyId': serializer.toJson<String>(copyId),
      'borrower': serializer.toJson<String>(borrower),
      'dateOut': serializer.toJson<String>(dateOut),
      'dateDue': serializer.toJson<String?>(dateDue),
      'dateReturned': serializer.toJson<String?>(dateReturned),
      'alive': serializer.toJson<bool>(alive),
    };
  }

  LoanRow copyWith({
    String? id,
    String? copyId,
    String? borrower,
    String? dateOut,
    Value<String?> dateDue = const Value.absent(),
    Value<String?> dateReturned = const Value.absent(),
    bool? alive,
  }) => LoanRow(
    id: id ?? this.id,
    copyId: copyId ?? this.copyId,
    borrower: borrower ?? this.borrower,
    dateOut: dateOut ?? this.dateOut,
    dateDue: dateDue.present ? dateDue.value : this.dateDue,
    dateReturned: dateReturned.present ? dateReturned.value : this.dateReturned,
    alive: alive ?? this.alive,
  );
  LoanRow copyWithCompanion(LoansCompanion data) {
    return LoanRow(
      id: data.id.present ? data.id.value : this.id,
      copyId: data.copyId.present ? data.copyId.value : this.copyId,
      borrower: data.borrower.present ? data.borrower.value : this.borrower,
      dateOut: data.dateOut.present ? data.dateOut.value : this.dateOut,
      dateDue: data.dateDue.present ? data.dateDue.value : this.dateDue,
      dateReturned: data.dateReturned.present
          ? data.dateReturned.value
          : this.dateReturned,
      alive: data.alive.present ? data.alive.value : this.alive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LoanRow(')
          ..write('id: $id, ')
          ..write('copyId: $copyId, ')
          ..write('borrower: $borrower, ')
          ..write('dateOut: $dateOut, ')
          ..write('dateDue: $dateDue, ')
          ..write('dateReturned: $dateReturned, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, copyId, borrower, dateOut, dateDue, dateReturned, alive);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LoanRow &&
          other.id == this.id &&
          other.copyId == this.copyId &&
          other.borrower == this.borrower &&
          other.dateOut == this.dateOut &&
          other.dateDue == this.dateDue &&
          other.dateReturned == this.dateReturned &&
          other.alive == this.alive);
}

class LoansCompanion extends UpdateCompanion<LoanRow> {
  final Value<String> id;
  final Value<String> copyId;
  final Value<String> borrower;
  final Value<String> dateOut;
  final Value<String?> dateDue;
  final Value<String?> dateReturned;
  final Value<bool> alive;
  final Value<int> rowid;
  const LoansCompanion({
    this.id = const Value.absent(),
    this.copyId = const Value.absent(),
    this.borrower = const Value.absent(),
    this.dateOut = const Value.absent(),
    this.dateDue = const Value.absent(),
    this.dateReturned = const Value.absent(),
    this.alive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LoansCompanion.insert({
    required String id,
    required String copyId,
    required String borrower,
    required String dateOut,
    this.dateDue = const Value.absent(),
    this.dateReturned = const Value.absent(),
    required bool alive,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       copyId = Value(copyId),
       borrower = Value(borrower),
       dateOut = Value(dateOut),
       alive = Value(alive);
  static Insertable<LoanRow> custom({
    Expression<String>? id,
    Expression<String>? copyId,
    Expression<String>? borrower,
    Expression<String>? dateOut,
    Expression<String>? dateDue,
    Expression<String>? dateReturned,
    Expression<bool>? alive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (copyId != null) 'copy_id': copyId,
      if (borrower != null) 'borrower': borrower,
      if (dateOut != null) 'date_out': dateOut,
      if (dateDue != null) 'date_due': dateDue,
      if (dateReturned != null) 'date_returned': dateReturned,
      if (alive != null) 'alive': alive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LoansCompanion copyWith({
    Value<String>? id,
    Value<String>? copyId,
    Value<String>? borrower,
    Value<String>? dateOut,
    Value<String?>? dateDue,
    Value<String?>? dateReturned,
    Value<bool>? alive,
    Value<int>? rowid,
  }) {
    return LoansCompanion(
      id: id ?? this.id,
      copyId: copyId ?? this.copyId,
      borrower: borrower ?? this.borrower,
      dateOut: dateOut ?? this.dateOut,
      dateDue: dateDue ?? this.dateDue,
      dateReturned: dateReturned ?? this.dateReturned,
      alive: alive ?? this.alive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (copyId.present) {
      map['copy_id'] = Variable<String>(copyId.value);
    }
    if (borrower.present) {
      map['borrower'] = Variable<String>(borrower.value);
    }
    if (dateOut.present) {
      map['date_out'] = Variable<String>(dateOut.value);
    }
    if (dateDue.present) {
      map['date_due'] = Variable<String>(dateDue.value);
    }
    if (dateReturned.present) {
      map['date_returned'] = Variable<String>(dateReturned.value);
    }
    if (alive.present) {
      map['alive'] = Variable<bool>(alive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LoansCompanion(')
          ..write('id: $id, ')
          ..write('copyId: $copyId, ')
          ..write('borrower: $borrower, ')
          ..write('dateOut: $dateOut, ')
          ..write('dateDue: $dateDue, ')
          ..write('dateReturned: $dateReturned, ')
          ..write('alive: $alive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CopyValuesTable extends CopyValues
    with TableInfo<$CopyValuesTable, ValueRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CopyValuesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _copyIdMeta = const VerificationMeta('copyId');
  @override
  late final GeneratedColumn<String> copyId = GeneratedColumn<String>(
    'copy_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _minorMeta = const VerificationMeta('minor');
  @override
  late final GeneratedColumn<int> minor = GeneratedColumn<int>(
    'minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _aliveMeta = const VerificationMeta('alive');
  @override
  late final GeneratedColumn<bool> alive = GeneratedColumn<bool>(
    'alive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alive" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    copyId,
    minor,
    currency,
    date,
    source,
    alive,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'copy_values';
  @override
  VerificationContext validateIntegrity(
    Insertable<ValueRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('copy_id')) {
      context.handle(
        _copyIdMeta,
        copyId.isAcceptableOrUnknown(data['copy_id']!, _copyIdMeta),
      );
    } else if (isInserting) {
      context.missing(_copyIdMeta);
    }
    if (data.containsKey('minor')) {
      context.handle(
        _minorMeta,
        minor.isAcceptableOrUnknown(data['minor']!, _minorMeta),
      );
    } else if (isInserting) {
      context.missing(_minorMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    } else if (isInserting) {
      context.missing(_currencyMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('alive')) {
      context.handle(
        _aliveMeta,
        alive.isAcceptableOrUnknown(data['alive']!, _aliveMeta),
      );
    } else if (isInserting) {
      context.missing(_aliveMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ValueRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ValueRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      copyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}copy_id'],
      )!,
      minor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}minor'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      alive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alive'],
      )!,
    );
  }

  @override
  $CopyValuesTable createAlias(String alias) {
    return $CopyValuesTable(attachedDatabase, alias);
  }
}

class ValueRow extends DataClass implements Insertable<ValueRow> {
  final String id;
  final String copyId;
  final int minor;
  final String currency;
  final String date;
  final String source;
  final bool alive;
  const ValueRow({
    required this.id,
    required this.copyId,
    required this.minor,
    required this.currency,
    required this.date,
    required this.source,
    required this.alive,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['copy_id'] = Variable<String>(copyId);
    map['minor'] = Variable<int>(minor);
    map['currency'] = Variable<String>(currency);
    map['date'] = Variable<String>(date);
    map['source'] = Variable<String>(source);
    map['alive'] = Variable<bool>(alive);
    return map;
  }

  CopyValuesCompanion toCompanion(bool nullToAbsent) {
    return CopyValuesCompanion(
      id: Value(id),
      copyId: Value(copyId),
      minor: Value(minor),
      currency: Value(currency),
      date: Value(date),
      source: Value(source),
      alive: Value(alive),
    );
  }

  factory ValueRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ValueRow(
      id: serializer.fromJson<String>(json['id']),
      copyId: serializer.fromJson<String>(json['copyId']),
      minor: serializer.fromJson<int>(json['minor']),
      currency: serializer.fromJson<String>(json['currency']),
      date: serializer.fromJson<String>(json['date']),
      source: serializer.fromJson<String>(json['source']),
      alive: serializer.fromJson<bool>(json['alive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'copyId': serializer.toJson<String>(copyId),
      'minor': serializer.toJson<int>(minor),
      'currency': serializer.toJson<String>(currency),
      'date': serializer.toJson<String>(date),
      'source': serializer.toJson<String>(source),
      'alive': serializer.toJson<bool>(alive),
    };
  }

  ValueRow copyWith({
    String? id,
    String? copyId,
    int? minor,
    String? currency,
    String? date,
    String? source,
    bool? alive,
  }) => ValueRow(
    id: id ?? this.id,
    copyId: copyId ?? this.copyId,
    minor: minor ?? this.minor,
    currency: currency ?? this.currency,
    date: date ?? this.date,
    source: source ?? this.source,
    alive: alive ?? this.alive,
  );
  ValueRow copyWithCompanion(CopyValuesCompanion data) {
    return ValueRow(
      id: data.id.present ? data.id.value : this.id,
      copyId: data.copyId.present ? data.copyId.value : this.copyId,
      minor: data.minor.present ? data.minor.value : this.minor,
      currency: data.currency.present ? data.currency.value : this.currency,
      date: data.date.present ? data.date.value : this.date,
      source: data.source.present ? data.source.value : this.source,
      alive: data.alive.present ? data.alive.value : this.alive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ValueRow(')
          ..write('id: $id, ')
          ..write('copyId: $copyId, ')
          ..write('minor: $minor, ')
          ..write('currency: $currency, ')
          ..write('date: $date, ')
          ..write('source: $source, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, copyId, minor, currency, date, source, alive);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ValueRow &&
          other.id == this.id &&
          other.copyId == this.copyId &&
          other.minor == this.minor &&
          other.currency == this.currency &&
          other.date == this.date &&
          other.source == this.source &&
          other.alive == this.alive);
}

class CopyValuesCompanion extends UpdateCompanion<ValueRow> {
  final Value<String> id;
  final Value<String> copyId;
  final Value<int> minor;
  final Value<String> currency;
  final Value<String> date;
  final Value<String> source;
  final Value<bool> alive;
  final Value<int> rowid;
  const CopyValuesCompanion({
    this.id = const Value.absent(),
    this.copyId = const Value.absent(),
    this.minor = const Value.absent(),
    this.currency = const Value.absent(),
    this.date = const Value.absent(),
    this.source = const Value.absent(),
    this.alive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CopyValuesCompanion.insert({
    required String id,
    required String copyId,
    required int minor,
    required String currency,
    required String date,
    required String source,
    required bool alive,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       copyId = Value(copyId),
       minor = Value(minor),
       currency = Value(currency),
       date = Value(date),
       source = Value(source),
       alive = Value(alive);
  static Insertable<ValueRow> custom({
    Expression<String>? id,
    Expression<String>? copyId,
    Expression<int>? minor,
    Expression<String>? currency,
    Expression<String>? date,
    Expression<String>? source,
    Expression<bool>? alive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (copyId != null) 'copy_id': copyId,
      if (minor != null) 'minor': minor,
      if (currency != null) 'currency': currency,
      if (date != null) 'date': date,
      if (source != null) 'source': source,
      if (alive != null) 'alive': alive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CopyValuesCompanion copyWith({
    Value<String>? id,
    Value<String>? copyId,
    Value<int>? minor,
    Value<String>? currency,
    Value<String>? date,
    Value<String>? source,
    Value<bool>? alive,
    Value<int>? rowid,
  }) {
    return CopyValuesCompanion(
      id: id ?? this.id,
      copyId: copyId ?? this.copyId,
      minor: minor ?? this.minor,
      currency: currency ?? this.currency,
      date: date ?? this.date,
      source: source ?? this.source,
      alive: alive ?? this.alive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (copyId.present) {
      map['copy_id'] = Variable<String>(copyId.value);
    }
    if (minor.present) {
      map['minor'] = Variable<int>(minor.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (alive.present) {
      map['alive'] = Variable<bool>(alive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CopyValuesCompanion(')
          ..write('id: $id, ')
          ..write('copyId: $copyId, ')
          ..write('minor: $minor, ')
          ..write('currency: $currency, ')
          ..write('date: $date, ')
          ..write('source: $source, ')
          ..write('alive: $alive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PhotosTable extends Photos with TableInfo<$PhotosTable, PhotoRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PhotosTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _hashMeta = const VerificationMeta('hash');
  @override
  late final GeneratedColumn<String> hash = GeneratedColumn<String>(
    'hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<double> position = GeneratedColumn<double>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _aliveMeta = const VerificationMeta('alive');
  @override
  late final GeneratedColumn<bool> alive = GeneratedColumn<bool>(
    'alive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alive" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [id, ownerId, hash, position, alive];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'photos';
  @override
  VerificationContext validateIntegrity(
    Insertable<PhotoRow> instance, {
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
    if (data.containsKey('hash')) {
      context.handle(
        _hashMeta,
        hash.isAcceptableOrUnknown(data['hash']!, _hashMeta),
      );
    } else if (isInserting) {
      context.missing(_hashMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('alive')) {
      context.handle(
        _aliveMeta,
        alive.isAcceptableOrUnknown(data['alive']!, _aliveMeta),
      );
    } else if (isInserting) {
      context.missing(_aliveMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PhotoRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PhotoRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      )!,
      hash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hash'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}position'],
      )!,
      alive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alive'],
      )!,
    );
  }

  @override
  $PhotosTable createAlias(String alias) {
    return $PhotosTable(attachedDatabase, alias);
  }
}

class PhotoRow extends DataClass implements Insertable<PhotoRow> {
  final String id;
  final String ownerId;
  final String hash;
  final double position;
  final bool alive;
  const PhotoRow({
    required this.id,
    required this.ownerId,
    required this.hash,
    required this.position,
    required this.alive,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['owner_id'] = Variable<String>(ownerId);
    map['hash'] = Variable<String>(hash);
    map['position'] = Variable<double>(position);
    map['alive'] = Variable<bool>(alive);
    return map;
  }

  PhotosCompanion toCompanion(bool nullToAbsent) {
    return PhotosCompanion(
      id: Value(id),
      ownerId: Value(ownerId),
      hash: Value(hash),
      position: Value(position),
      alive: Value(alive),
    );
  }

  factory PhotoRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PhotoRow(
      id: serializer.fromJson<String>(json['id']),
      ownerId: serializer.fromJson<String>(json['ownerId']),
      hash: serializer.fromJson<String>(json['hash']),
      position: serializer.fromJson<double>(json['position']),
      alive: serializer.fromJson<bool>(json['alive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'ownerId': serializer.toJson<String>(ownerId),
      'hash': serializer.toJson<String>(hash),
      'position': serializer.toJson<double>(position),
      'alive': serializer.toJson<bool>(alive),
    };
  }

  PhotoRow copyWith({
    String? id,
    String? ownerId,
    String? hash,
    double? position,
    bool? alive,
  }) => PhotoRow(
    id: id ?? this.id,
    ownerId: ownerId ?? this.ownerId,
    hash: hash ?? this.hash,
    position: position ?? this.position,
    alive: alive ?? this.alive,
  );
  PhotoRow copyWithCompanion(PhotosCompanion data) {
    return PhotoRow(
      id: data.id.present ? data.id.value : this.id,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      hash: data.hash.present ? data.hash.value : this.hash,
      position: data.position.present ? data.position.value : this.position,
      alive: data.alive.present ? data.alive.value : this.alive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PhotoRow(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('hash: $hash, ')
          ..write('position: $position, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, ownerId, hash, position, alive);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PhotoRow &&
          other.id == this.id &&
          other.ownerId == this.ownerId &&
          other.hash == this.hash &&
          other.position == this.position &&
          other.alive == this.alive);
}

class PhotosCompanion extends UpdateCompanion<PhotoRow> {
  final Value<String> id;
  final Value<String> ownerId;
  final Value<String> hash;
  final Value<double> position;
  final Value<bool> alive;
  final Value<int> rowid;
  const PhotosCompanion({
    this.id = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.hash = const Value.absent(),
    this.position = const Value.absent(),
    this.alive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PhotosCompanion.insert({
    required String id,
    required String ownerId,
    required String hash,
    required double position,
    required bool alive,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       ownerId = Value(ownerId),
       hash = Value(hash),
       position = Value(position),
       alive = Value(alive);
  static Insertable<PhotoRow> custom({
    Expression<String>? id,
    Expression<String>? ownerId,
    Expression<String>? hash,
    Expression<double>? position,
    Expression<bool>? alive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerId != null) 'owner_id': ownerId,
      if (hash != null) 'hash': hash,
      if (position != null) 'position': position,
      if (alive != null) 'alive': alive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PhotosCompanion copyWith({
    Value<String>? id,
    Value<String>? ownerId,
    Value<String>? hash,
    Value<double>? position,
    Value<bool>? alive,
    Value<int>? rowid,
  }) {
    return PhotosCompanion(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      hash: hash ?? this.hash,
      position: position ?? this.position,
      alive: alive ?? this.alive,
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
    if (hash.present) {
      map['hash'] = Variable<String>(hash.value);
    }
    if (position.present) {
      map['position'] = Variable<double>(position.value);
    }
    if (alive.present) {
      map['alive'] = Variable<bool>(alive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PhotosCompanion(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('hash: $hash, ')
          ..write('position: $position, ')
          ..write('alive: $alive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TagsTable extends Tags with TableInfo<$TagsTable, TagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _aliveMeta = const VerificationMeta('alive');
  @override
  late final GeneratedColumn<bool> alive = GeneratedColumn<bool>(
    'alive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alive" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, alive];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tags';
  @override
  VerificationContext validateIntegrity(
    Insertable<TagRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('alive')) {
      context.handle(
        _aliveMeta,
        alive.isAcceptableOrUnknown(data['alive']!, _aliveMeta),
      );
    } else if (isInserting) {
      context.missing(_aliveMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TagRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      alive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alive'],
      )!,
    );
  }

  @override
  $TagsTable createAlias(String alias) {
    return $TagsTable(attachedDatabase, alias);
  }
}

class TagRow extends DataClass implements Insertable<TagRow> {
  final String id;
  final String name;
  final bool alive;
  const TagRow({required this.id, required this.name, required this.alive});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['alive'] = Variable<bool>(alive);
    return map;
  }

  TagsCompanion toCompanion(bool nullToAbsent) {
    return TagsCompanion(id: Value(id), name: Value(name), alive: Value(alive));
  }

  factory TagRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TagRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      alive: serializer.fromJson<bool>(json['alive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'alive': serializer.toJson<bool>(alive),
    };
  }

  TagRow copyWith({String? id, String? name, bool? alive}) => TagRow(
    id: id ?? this.id,
    name: name ?? this.name,
    alive: alive ?? this.alive,
  );
  TagRow copyWithCompanion(TagsCompanion data) {
    return TagRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      alive: data.alive.present ? data.alive.value : this.alive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TagRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, alive);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TagRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.alive == this.alive);
}

class TagsCompanion extends UpdateCompanion<TagRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<bool> alive;
  final Value<int> rowid;
  const TagsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.alive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TagsCompanion.insert({
    required String id,
    required String name,
    required bool alive,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       alive = Value(alive);
  static Insertable<TagRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<bool>? alive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (alive != null) 'alive': alive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TagsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<bool>? alive,
    Value<int>? rowid,
  }) {
    return TagsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      alive: alive ?? this.alive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (alive.present) {
      map['alive'] = Variable<bool>(alive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TagsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('alive: $alive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ThingTagsTable extends ThingTags
    with TableInfo<$ThingTagsTable, ThingTagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ThingTagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _thingIdMeta = const VerificationMeta(
    'thingId',
  );
  @override
  late final GeneratedColumn<String> thingId = GeneratedColumn<String>(
    'thing_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tagIdMeta = const VerificationMeta('tagId');
  @override
  late final GeneratedColumn<String> tagId = GeneratedColumn<String>(
    'tag_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [thingId, tagId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'thing_tags';
  @override
  VerificationContext validateIntegrity(
    Insertable<ThingTagRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('thing_id')) {
      context.handle(
        _thingIdMeta,
        thingId.isAcceptableOrUnknown(data['thing_id']!, _thingIdMeta),
      );
    } else if (isInserting) {
      context.missing(_thingIdMeta);
    }
    if (data.containsKey('tag_id')) {
      context.handle(
        _tagIdMeta,
        tagId.isAcceptableOrUnknown(data['tag_id']!, _tagIdMeta),
      );
    } else if (isInserting) {
      context.missing(_tagIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {thingId, tagId};
  @override
  ThingTagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ThingTagRow(
      thingId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}thing_id'],
      )!,
      tagId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tag_id'],
      )!,
    );
  }

  @override
  $ThingTagsTable createAlias(String alias) {
    return $ThingTagsTable(attachedDatabase, alias);
  }
}

class ThingTagRow extends DataClass implements Insertable<ThingTagRow> {
  final String thingId;
  final String tagId;
  const ThingTagRow({required this.thingId, required this.tagId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['thing_id'] = Variable<String>(thingId);
    map['tag_id'] = Variable<String>(tagId);
    return map;
  }

  ThingTagsCompanion toCompanion(bool nullToAbsent) {
    return ThingTagsCompanion(thingId: Value(thingId), tagId: Value(tagId));
  }

  factory ThingTagRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ThingTagRow(
      thingId: serializer.fromJson<String>(json['thingId']),
      tagId: serializer.fromJson<String>(json['tagId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'thingId': serializer.toJson<String>(thingId),
      'tagId': serializer.toJson<String>(tagId),
    };
  }

  ThingTagRow copyWith({String? thingId, String? tagId}) =>
      ThingTagRow(thingId: thingId ?? this.thingId, tagId: tagId ?? this.tagId);
  ThingTagRow copyWithCompanion(ThingTagsCompanion data) {
    return ThingTagRow(
      thingId: data.thingId.present ? data.thingId.value : this.thingId,
      tagId: data.tagId.present ? data.tagId.value : this.tagId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ThingTagRow(')
          ..write('thingId: $thingId, ')
          ..write('tagId: $tagId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(thingId, tagId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ThingTagRow &&
          other.thingId == this.thingId &&
          other.tagId == this.tagId);
}

class ThingTagsCompanion extends UpdateCompanion<ThingTagRow> {
  final Value<String> thingId;
  final Value<String> tagId;
  final Value<int> rowid;
  const ThingTagsCompanion({
    this.thingId = const Value.absent(),
    this.tagId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ThingTagsCompanion.insert({
    required String thingId,
    required String tagId,
    this.rowid = const Value.absent(),
  }) : thingId = Value(thingId),
       tagId = Value(tagId);
  static Insertable<ThingTagRow> custom({
    Expression<String>? thingId,
    Expression<String>? tagId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (thingId != null) 'thing_id': thingId,
      if (tagId != null) 'tag_id': tagId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ThingTagsCompanion copyWith({
    Value<String>? thingId,
    Value<String>? tagId,
    Value<int>? rowid,
  }) {
    return ThingTagsCompanion(
      thingId: thingId ?? this.thingId,
      tagId: tagId ?? this.tagId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (thingId.present) {
      map['thing_id'] = Variable<String>(thingId.value);
    }
    if (tagId.present) {
      map['tag_id'] = Variable<String>(tagId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ThingTagsCompanion(')
          ..write('thingId: $thingId, ')
          ..write('tagId: $tagId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SavedViewsTable extends SavedViews
    with TableInfo<$SavedViewsTable, ViewRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SavedViewsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _collectionIdMeta = const VerificationMeta(
    'collectionId',
  );
  @override
  late final GeneratedColumn<String> collectionId = GeneratedColumn<String>(
    'collection_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _definitionMeta = const VerificationMeta(
    'definition',
  );
  @override
  late final GeneratedColumn<String> definition = GeneratedColumn<String>(
    'definition',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _aliveMeta = const VerificationMeta('alive');
  @override
  late final GeneratedColumn<bool> alive = GeneratedColumn<bool>(
    'alive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alive" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    collectionId,
    name,
    definition,
    alive,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'saved_views';
  @override
  VerificationContext validateIntegrity(
    Insertable<ViewRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('collection_id')) {
      context.handle(
        _collectionIdMeta,
        collectionId.isAcceptableOrUnknown(
          data['collection_id']!,
          _collectionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_collectionIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('definition')) {
      context.handle(
        _definitionMeta,
        definition.isAcceptableOrUnknown(data['definition']!, _definitionMeta),
      );
    } else if (isInserting) {
      context.missing(_definitionMeta);
    }
    if (data.containsKey('alive')) {
      context.handle(
        _aliveMeta,
        alive.isAcceptableOrUnknown(data['alive']!, _aliveMeta),
      );
    } else if (isInserting) {
      context.missing(_aliveMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ViewRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ViewRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      collectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}collection_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      definition: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}definition'],
      )!,
      alive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alive'],
      )!,
    );
  }

  @override
  $SavedViewsTable createAlias(String alias) {
    return $SavedViewsTable(attachedDatabase, alias);
  }
}

class ViewRow extends DataClass implements Insertable<ViewRow> {
  final String id;
  final String collectionId;
  final String name;
  final String definition;
  final bool alive;
  const ViewRow({
    required this.id,
    required this.collectionId,
    required this.name,
    required this.definition,
    required this.alive,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['collection_id'] = Variable<String>(collectionId);
    map['name'] = Variable<String>(name);
    map['definition'] = Variable<String>(definition);
    map['alive'] = Variable<bool>(alive);
    return map;
  }

  SavedViewsCompanion toCompanion(bool nullToAbsent) {
    return SavedViewsCompanion(
      id: Value(id),
      collectionId: Value(collectionId),
      name: Value(name),
      definition: Value(definition),
      alive: Value(alive),
    );
  }

  factory ViewRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ViewRow(
      id: serializer.fromJson<String>(json['id']),
      collectionId: serializer.fromJson<String>(json['collectionId']),
      name: serializer.fromJson<String>(json['name']),
      definition: serializer.fromJson<String>(json['definition']),
      alive: serializer.fromJson<bool>(json['alive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'collectionId': serializer.toJson<String>(collectionId),
      'name': serializer.toJson<String>(name),
      'definition': serializer.toJson<String>(definition),
      'alive': serializer.toJson<bool>(alive),
    };
  }

  ViewRow copyWith({
    String? id,
    String? collectionId,
    String? name,
    String? definition,
    bool? alive,
  }) => ViewRow(
    id: id ?? this.id,
    collectionId: collectionId ?? this.collectionId,
    name: name ?? this.name,
    definition: definition ?? this.definition,
    alive: alive ?? this.alive,
  );
  ViewRow copyWithCompanion(SavedViewsCompanion data) {
    return ViewRow(
      id: data.id.present ? data.id.value : this.id,
      collectionId: data.collectionId.present
          ? data.collectionId.value
          : this.collectionId,
      name: data.name.present ? data.name.value : this.name,
      definition: data.definition.present
          ? data.definition.value
          : this.definition,
      alive: data.alive.present ? data.alive.value : this.alive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ViewRow(')
          ..write('id: $id, ')
          ..write('collectionId: $collectionId, ')
          ..write('name: $name, ')
          ..write('definition: $definition, ')
          ..write('alive: $alive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, collectionId, name, definition, alive);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ViewRow &&
          other.id == this.id &&
          other.collectionId == this.collectionId &&
          other.name == this.name &&
          other.definition == this.definition &&
          other.alive == this.alive);
}

class SavedViewsCompanion extends UpdateCompanion<ViewRow> {
  final Value<String> id;
  final Value<String> collectionId;
  final Value<String> name;
  final Value<String> definition;
  final Value<bool> alive;
  final Value<int> rowid;
  const SavedViewsCompanion({
    this.id = const Value.absent(),
    this.collectionId = const Value.absent(),
    this.name = const Value.absent(),
    this.definition = const Value.absent(),
    this.alive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SavedViewsCompanion.insert({
    required String id,
    required String collectionId,
    required String name,
    required String definition,
    required bool alive,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       collectionId = Value(collectionId),
       name = Value(name),
       definition = Value(definition),
       alive = Value(alive);
  static Insertable<ViewRow> custom({
    Expression<String>? id,
    Expression<String>? collectionId,
    Expression<String>? name,
    Expression<String>? definition,
    Expression<bool>? alive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (collectionId != null) 'collection_id': collectionId,
      if (name != null) 'name': name,
      if (definition != null) 'definition': definition,
      if (alive != null) 'alive': alive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SavedViewsCompanion copyWith({
    Value<String>? id,
    Value<String>? collectionId,
    Value<String>? name,
    Value<String>? definition,
    Value<bool>? alive,
    Value<int>? rowid,
  }) {
    return SavedViewsCompanion(
      id: id ?? this.id,
      collectionId: collectionId ?? this.collectionId,
      name: name ?? this.name,
      definition: definition ?? this.definition,
      alive: alive ?? this.alive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (collectionId.present) {
      map['collection_id'] = Variable<String>(collectionId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (definition.present) {
      map['definition'] = Variable<String>(definition.value);
    }
    if (alive.present) {
      map['alive'] = Variable<bool>(alive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SavedViewsCompanion(')
          ..write('id: $id, ')
          ..write('collectionId: $collectionId, ')
          ..write('name: $name, ')
          ..write('definition: $definition, ')
          ..write('alive: $alive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DevicesTable extends Devices with TableInfo<$DevicesTable, DeviceRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DevicesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _removedMeta = const VerificationMeta(
    'removed',
  );
  @override
  late final GeneratedColumn<bool> removed = GeneratedColumn<bool>(
    'removed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("removed" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, removed];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'devices';
  @override
  VerificationContext validateIntegrity(
    Insertable<DeviceRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('removed')) {
      context.handle(
        _removedMeta,
        removed.isAcceptableOrUnknown(data['removed']!, _removedMeta),
      );
    } else if (isInserting) {
      context.missing(_removedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DeviceRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DeviceRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      removed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}removed'],
      )!,
    );
  }

  @override
  $DevicesTable createAlias(String alias) {
    return $DevicesTable(attachedDatabase, alias);
  }
}

class DeviceRow extends DataClass implements Insertable<DeviceRow> {
  final String id;
  final String name;
  final bool removed;
  const DeviceRow({
    required this.id,
    required this.name,
    required this.removed,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['removed'] = Variable<bool>(removed);
    return map;
  }

  DevicesCompanion toCompanion(bool nullToAbsent) {
    return DevicesCompanion(
      id: Value(id),
      name: Value(name),
      removed: Value(removed),
    );
  }

  factory DeviceRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DeviceRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      removed: serializer.fromJson<bool>(json['removed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'removed': serializer.toJson<bool>(removed),
    };
  }

  DeviceRow copyWith({String? id, String? name, bool? removed}) => DeviceRow(
    id: id ?? this.id,
    name: name ?? this.name,
    removed: removed ?? this.removed,
  );
  DeviceRow copyWithCompanion(DevicesCompanion data) {
    return DeviceRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      removed: data.removed.present ? data.removed.value : this.removed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DeviceRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('removed: $removed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, removed);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DeviceRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.removed == this.removed);
}

class DevicesCompanion extends UpdateCompanion<DeviceRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<bool> removed;
  final Value<int> rowid;
  const DevicesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.removed = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DevicesCompanion.insert({
    required String id,
    required String name,
    required bool removed,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       removed = Value(removed);
  static Insertable<DeviceRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<bool>? removed,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (removed != null) 'removed': removed,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DevicesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<bool>? removed,
    Value<int>? rowid,
  }) {
    return DevicesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      removed: removed ?? this.removed,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (removed.present) {
      map['removed'] = Variable<bool>(removed.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DevicesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('removed: $removed, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$KabinettDatabase extends GeneratedDatabase {
  _$KabinettDatabase(QueryExecutor e) : super(e);
  $KabinettDatabaseManager get managers => $KabinettDatabaseManager(this);
  late final $RecordsTable records = $RecordsTable(this);
  late final $RegistersTable registers = $RegistersTable(this);
  late final $PurgesTable purges = $PurgesTable(this);
  late final $ChangesTable changes = $ChangesTable(this);
  late final $NoticesTable notices = $NoticesTable(this);
  late final $MetaTable meta = $MetaTable(this);
  late final $PeersTable peers = $PeersTable(this);
  late final $TypesTable types = $TypesTable(this);
  late final $CollectionsTable collections = $CollectionsTable(this);
  late final $ThingsTable things = $ThingsTable(this);
  late final $CopiesTable copies = $CopiesTable(this);
  late final $SetsTable sets = $SetsTable(this);
  late final $SetEntriesTable setEntries = $SetEntriesTable(this);
  late final $LocationsTable locations = $LocationsTable(this);
  late final $LoansTable loans = $LoansTable(this);
  late final $CopyValuesTable copyValues = $CopyValuesTable(this);
  late final $PhotosTable photos = $PhotosTable(this);
  late final $TagsTable tags = $TagsTable(this);
  late final $ThingTagsTable thingTags = $ThingTagsTable(this);
  late final $SavedViewsTable savedViews = $SavedViewsTable(this);
  late final $DevicesTable devices = $DevicesTable(this);
  late final Index recordsOwner = Index(
    'records_owner',
    'CREATE INDEX records_owner ON records (owner)',
  );
  late final Index registersSeq = Index(
    'registers_seq',
    'CREATE INDEX registers_seq ON registers (seq)',
  );
  late final Index purgesSeq = Index(
    'purges_seq',
    'CREATE INDEX purges_seq ON purges (seq)',
  );
  late final Index changesOnce = Index(
    'changes_once',
    'CREATE UNIQUE INDEX changes_once ON changes (record_id, field, stamp)',
  );
  late final Index collectionsType = Index(
    'collections_type',
    'CREATE INDEX collections_type ON collections (type_id)',
  );
  late final Index thingsCollection = Index(
    'things_collection',
    'CREATE INDEX things_collection ON things (collection_id, alive)',
  );
  late final Index thingsIdentity = Index(
    'things_identity',
    'CREATE INDEX things_identity ON things (collection_id, identity_key)',
  );
  late final Index copiesThing = Index(
    'copies_thing',
    'CREATE INDEX copies_thing ON copies (thing_id, alive)',
  );
  late final Index copiesLocation = Index(
    'copies_location',
    'CREATE INDEX copies_location ON copies (location_id)',
  );
  late final Index setsCollection = Index(
    'sets_collection',
    'CREATE INDEX sets_collection ON sets (collection_id)',
  );
  late final Index entriesSet = Index(
    'entries_set',
    'CREATE INDEX entries_set ON set_entries (set_id, position)',
  );
  late final Index entriesThing = Index(
    'entries_thing',
    'CREATE INDEX entries_thing ON set_entries (thing_id)',
  );
  late final Index loansCopy = Index(
    'loans_copy',
    'CREATE INDEX loans_copy ON loans (copy_id)',
  );
  late final Index valuesCopy = Index(
    'values_copy',
    'CREATE INDEX values_copy ON copy_values (copy_id, date)',
  );
  late final Index photosOwner = Index(
    'photos_owner',
    'CREATE INDEX photos_owner ON photos (owner_id, position)',
  );
  late final Index photosHash = Index(
    'photos_hash',
    'CREATE INDEX photos_hash ON photos (hash)',
  );
  late final Index thingTagsTag = Index(
    'thing_tags_tag',
    'CREATE INDEX thing_tags_tag ON thing_tags (tag_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    records,
    registers,
    purges,
    changes,
    notices,
    meta,
    peers,
    types,
    collections,
    things,
    copies,
    sets,
    setEntries,
    locations,
    loans,
    copyValues,
    photos,
    tags,
    thingTags,
    savedViews,
    devices,
    recordsOwner,
    registersSeq,
    purgesSeq,
    changesOnce,
    collectionsType,
    thingsCollection,
    thingsIdentity,
    copiesThing,
    copiesLocation,
    setsCollection,
    entriesSet,
    entriesThing,
    loansCopy,
    valuesCopy,
    photosOwner,
    photosHash,
    thingTagsTag,
  ];
}

typedef $$RecordsTableCreateCompanionBuilder = RecordsCompanion Function({
  required String id,
  required String kind,
  Value<String?> owner,
  required bool alive,
});
typedef $$RecordsTableUpdateCompanionBuilder = RecordsCompanion Function({
  Value<String> id,
  Value<String> kind,
  Value<String?> owner,
  Value<bool> alive,
});

class $$RecordsTableFilterComposer
    extends Composer<_$KabinettDatabase, $RecordsTable> {
  $$RecordsTableFilterComposer({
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

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get owner => $composableBuilder(
    column: $table.owner,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecordsTableOrderingComposer
    extends Composer<_$KabinettDatabase, $RecordsTable> {
  $$RecordsTableOrderingComposer({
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

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get owner => $composableBuilder(
    column: $table.owner,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecordsTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $RecordsTable> {
  $$RecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get owner =>
      $composableBuilder(column: $table.owner, builder: (column) => column);

  GeneratedColumn<bool> get alive =>
      $composableBuilder(column: $table.alive, builder: (column) => column);
}

class $$RecordsTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $RecordsTable,
          RecordRow,
          $$RecordsTableFilterComposer,
          $$RecordsTableOrderingComposer,
          $$RecordsTableAnnotationComposer,
          $$RecordsTableCreateCompanionBuilder,
          $$RecordsTableUpdateCompanionBuilder,
          (
            RecordRow,
            BaseReferences<_$KabinettDatabase, $RecordsTable, RecordRow>,
          ),
          RecordRow,
          PrefetchHooks Function()
        > {
  $$RecordsTableTableManager(_$KabinettDatabase db, $RecordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> owner = const Value.absent(),
                Value<bool> alive = const Value.absent(),
              }) => RecordsCompanion(
                id: id,
                kind: kind,
                owner: owner,
                alive: alive,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String kind,
                Value<String?> owner = const Value.absent(),
                required bool alive,
              }) => RecordsCompanion.insert(
                id: id,
                kind: kind,
                owner: owner,
                alive: alive,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecordsTable, RecordRow>(table),
                  BaseReferences<_$KabinettDatabase, $RecordsTable, RecordRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $RecordsTable,
      RecordRow,
      $$RecordsTableFilterComposer,
      $$RecordsTableOrderingComposer,
      $$RecordsTableAnnotationComposer,
      $$RecordsTableCreateCompanionBuilder,
      $$RecordsTableUpdateCompanionBuilder,
      (RecordRow, BaseReferences<_$KabinettDatabase, $RecordsTable, RecordRow>),
      RecordRow,
      PrefetchHooks Function()
    >;
typedef $$RegistersTableCreateCompanionBuilder = RegistersCompanion Function({
  required String recordId,
  required String field,
  required String value,
  required String stamp,
  required int seq,
  Value<String?> origin,
});
typedef $$RegistersTableUpdateCompanionBuilder = RegistersCompanion Function({
  Value<String> recordId,
  Value<String> field,
  Value<String> value,
  Value<String> stamp,
  Value<int> seq,
  Value<String?> origin,
});

class $$RegistersTableFilterComposer
    extends Composer<_$KabinettDatabase, $RegistersTable> {
  $$RegistersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get recordId => $composableBuilder(
    column: $table.recordId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stamp => $composableBuilder(
    column: $table.stamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RegistersTableOrderingComposer
    extends Composer<_$KabinettDatabase, $RegistersTable> {
  $$RegistersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get recordId => $composableBuilder(
    column: $table.recordId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stamp => $composableBuilder(
    column: $table.stamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RegistersTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $RegistersTable> {
  $$RegistersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get recordId =>
      $composableBuilder(column: $table.recordId, builder: (column) => column);

  GeneratedColumn<String> get field =>
      $composableBuilder(column: $table.field, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<String> get stamp =>
      $composableBuilder(column: $table.stamp, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);
}

class $$RegistersTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $RegistersTable,
          RegisterRow,
          $$RegistersTableFilterComposer,
          $$RegistersTableOrderingComposer,
          $$RegistersTableAnnotationComposer,
          $$RegistersTableCreateCompanionBuilder,
          $$RegistersTableUpdateCompanionBuilder,
          (
            RegisterRow,
            BaseReferences<_$KabinettDatabase, $RegistersTable, RegisterRow>,
          ),
          RegisterRow,
          PrefetchHooks Function()
        > {
  $$RegistersTableTableManager(_$KabinettDatabase db, $RegistersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RegistersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RegistersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RegistersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> recordId = const Value.absent(),
                Value<String> field = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<String> stamp = const Value.absent(),
                Value<int> seq = const Value.absent(),
                Value<String?> origin = const Value.absent(),
              }) => RegistersCompanion(
                recordId: recordId,
                field: field,
                value: value,
                stamp: stamp,
                seq: seq,
                origin: origin,
              ),
          createCompanionCallback:
              ({
                required String recordId,
                required String field,
                required String value,
                required String stamp,
                required int seq,
                Value<String?> origin = const Value.absent(),
              }) => RegistersCompanion.insert(
                recordId: recordId,
                field: field,
                value: value,
                stamp: stamp,
                seq: seq,
                origin: origin,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RegistersTable, RegisterRow>(table),
                  BaseReferences<
                    _$KabinettDatabase,
                    $RegistersTable,
                    RegisterRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RegistersTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $RegistersTable,
      RegisterRow,
      $$RegistersTableFilterComposer,
      $$RegistersTableOrderingComposer,
      $$RegistersTableAnnotationComposer,
      $$RegistersTableCreateCompanionBuilder,
      $$RegistersTableUpdateCompanionBuilder,
      (
        RegisterRow,
        BaseReferences<_$KabinettDatabase, $RegistersTable, RegisterRow>,
      ),
      RegisterRow,
      PrefetchHooks Function()
    >;
typedef $$PurgesTableCreateCompanionBuilder = PurgesCompanion Function({
  required String id,
  required String stamp,
  required int seq,
  Value<String?> origin,
});
typedef $$PurgesTableUpdateCompanionBuilder = PurgesCompanion Function({
  Value<String> id,
  Value<String> stamp,
  Value<int> seq,
  Value<String?> origin,
});

class $$PurgesTableFilterComposer
    extends Composer<_$KabinettDatabase, $PurgesTable> {
  $$PurgesTableFilterComposer({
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

  ColumnFilters<String> get stamp => $composableBuilder(
    column: $table.stamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PurgesTableOrderingComposer
    extends Composer<_$KabinettDatabase, $PurgesTable> {
  $$PurgesTableOrderingComposer({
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

  ColumnOrderings<String> get stamp => $composableBuilder(
    column: $table.stamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PurgesTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $PurgesTable> {
  $$PurgesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get stamp =>
      $composableBuilder(column: $table.stamp, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);
}

class $$PurgesTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $PurgesTable,
          PurgeRow,
          $$PurgesTableFilterComposer,
          $$PurgesTableOrderingComposer,
          $$PurgesTableAnnotationComposer,
          $$PurgesTableCreateCompanionBuilder,
          $$PurgesTableUpdateCompanionBuilder,
          (
            PurgeRow,
            BaseReferences<_$KabinettDatabase, $PurgesTable, PurgeRow>,
          ),
          PurgeRow,
          PrefetchHooks Function()
        > {
  $$PurgesTableTableManager(_$KabinettDatabase db, $PurgesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PurgesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PurgesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PurgesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> stamp = const Value.absent(),
            Value<int> seq = const Value.absent(),
            Value<String?> origin = const Value.absent(),
          }) => PurgesCompanion(id: id, stamp: stamp, seq: seq, origin: origin),
          createCompanionCallback:
              ({
                required String id,
                required String stamp,
                required int seq,
                Value<String?> origin = const Value.absent(),
              }) => PurgesCompanion.insert(
                id: id,
                stamp: stamp,
                seq: seq,
                origin: origin,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PurgesTable, PurgeRow>(table),
                  BaseReferences<_$KabinettDatabase, $PurgesTable, PurgeRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PurgesTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $PurgesTable,
      PurgeRow,
      $$PurgesTableFilterComposer,
      $$PurgesTableOrderingComposer,
      $$PurgesTableAnnotationComposer,
      $$PurgesTableCreateCompanionBuilder,
      $$PurgesTableUpdateCompanionBuilder,
      (PurgeRow, BaseReferences<_$KabinettDatabase, $PurgesTable, PurgeRow>),
      PurgeRow,
      PrefetchHooks Function()
    >;
typedef $$ChangesTableCreateCompanionBuilder = ChangesCompanion Function({
  Value<int> id,
  required String recordId,
  required String kind,
  required String field,
  Value<String?> oldValue,
  Value<String?> newValue,
  required String stamp,
  Value<bool> lost,
});
typedef $$ChangesTableUpdateCompanionBuilder = ChangesCompanion Function({
  Value<int> id,
  Value<String> recordId,
  Value<String> kind,
  Value<String> field,
  Value<String?> oldValue,
  Value<String?> newValue,
  Value<String> stamp,
  Value<bool> lost,
});

class $$ChangesTableFilterComposer
    extends Composer<_$KabinettDatabase, $ChangesTable> {
  $$ChangesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recordId => $composableBuilder(
    column: $table.recordId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get oldValue => $composableBuilder(
    column: $table.oldValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get newValue => $composableBuilder(
    column: $table.newValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stamp => $composableBuilder(
    column: $table.stamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get lost => $composableBuilder(
    column: $table.lost,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ChangesTableOrderingComposer
    extends Composer<_$KabinettDatabase, $ChangesTable> {
  $$ChangesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recordId => $composableBuilder(
    column: $table.recordId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get oldValue => $composableBuilder(
    column: $table.oldValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get newValue => $composableBuilder(
    column: $table.newValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stamp => $composableBuilder(
    column: $table.stamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get lost => $composableBuilder(
    column: $table.lost,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ChangesTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $ChangesTable> {
  $$ChangesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get recordId =>
      $composableBuilder(column: $table.recordId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get field =>
      $composableBuilder(column: $table.field, builder: (column) => column);

  GeneratedColumn<String> get oldValue =>
      $composableBuilder(column: $table.oldValue, builder: (column) => column);

  GeneratedColumn<String> get newValue =>
      $composableBuilder(column: $table.newValue, builder: (column) => column);

  GeneratedColumn<String> get stamp =>
      $composableBuilder(column: $table.stamp, builder: (column) => column);

  GeneratedColumn<bool> get lost =>
      $composableBuilder(column: $table.lost, builder: (column) => column);
}

class $$ChangesTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $ChangesTable,
          ChangeRow,
          $$ChangesTableFilterComposer,
          $$ChangesTableOrderingComposer,
          $$ChangesTableAnnotationComposer,
          $$ChangesTableCreateCompanionBuilder,
          $$ChangesTableUpdateCompanionBuilder,
          (
            ChangeRow,
            BaseReferences<_$KabinettDatabase, $ChangesTable, ChangeRow>,
          ),
          ChangeRow,
          PrefetchHooks Function()
        > {
  $$ChangesTableTableManager(_$KabinettDatabase db, $ChangesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChangesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChangesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChangesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> recordId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> field = const Value.absent(),
                Value<String?> oldValue = const Value.absent(),
                Value<String?> newValue = const Value.absent(),
                Value<String> stamp = const Value.absent(),
                Value<bool> lost = const Value.absent(),
              }) => ChangesCompanion(
                id: id,
                recordId: recordId,
                kind: kind,
                field: field,
                oldValue: oldValue,
                newValue: newValue,
                stamp: stamp,
                lost: lost,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String recordId,
                required String kind,
                required String field,
                Value<String?> oldValue = const Value.absent(),
                Value<String?> newValue = const Value.absent(),
                required String stamp,
                Value<bool> lost = const Value.absent(),
              }) => ChangesCompanion.insert(
                id: id,
                recordId: recordId,
                kind: kind,
                field: field,
                oldValue: oldValue,
                newValue: newValue,
                stamp: stamp,
                lost: lost,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChangesTable, ChangeRow>(table),
                  BaseReferences<_$KabinettDatabase, $ChangesTable, ChangeRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ChangesTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $ChangesTable,
      ChangeRow,
      $$ChangesTableFilterComposer,
      $$ChangesTableOrderingComposer,
      $$ChangesTableAnnotationComposer,
      $$ChangesTableCreateCompanionBuilder,
      $$ChangesTableUpdateCompanionBuilder,
      (ChangeRow, BaseReferences<_$KabinettDatabase, $ChangesTable, ChangeRow>),
      ChangeRow,
      PrefetchHooks Function()
    >;
typedef $$NoticesTableCreateCompanionBuilder = NoticesCompanion Function({
  Value<int> id,
  required String kind,
  Value<String?> recordId,
  required String detail,
  required int at,
});
typedef $$NoticesTableUpdateCompanionBuilder = NoticesCompanion Function({
  Value<int> id,
  Value<String> kind,
  Value<String?> recordId,
  Value<String> detail,
  Value<int> at,
});

class $$NoticesTableFilterComposer
    extends Composer<_$KabinettDatabase, $NoticesTable> {
  $$NoticesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recordId => $composableBuilder(
    column: $table.recordId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get detail => $composableBuilder(
    column: $table.detail,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NoticesTableOrderingComposer
    extends Composer<_$KabinettDatabase, $NoticesTable> {
  $$NoticesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recordId => $composableBuilder(
    column: $table.recordId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get detail => $composableBuilder(
    column: $table.detail,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NoticesTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $NoticesTable> {
  $$NoticesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get recordId =>
      $composableBuilder(column: $table.recordId, builder: (column) => column);

  GeneratedColumn<String> get detail =>
      $composableBuilder(column: $table.detail, builder: (column) => column);

  GeneratedColumn<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);
}

class $$NoticesTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $NoticesTable,
          NoticeRow,
          $$NoticesTableFilterComposer,
          $$NoticesTableOrderingComposer,
          $$NoticesTableAnnotationComposer,
          $$NoticesTableCreateCompanionBuilder,
          $$NoticesTableUpdateCompanionBuilder,
          (
            NoticeRow,
            BaseReferences<_$KabinettDatabase, $NoticesTable, NoticeRow>,
          ),
          NoticeRow,
          PrefetchHooks Function()
        > {
  $$NoticesTableTableManager(_$KabinettDatabase db, $NoticesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NoticesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NoticesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NoticesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> recordId = const Value.absent(),
                Value<String> detail = const Value.absent(),
                Value<int> at = const Value.absent(),
              }) => NoticesCompanion(
                id: id,
                kind: kind,
                recordId: recordId,
                detail: detail,
                at: at,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String kind,
                Value<String?> recordId = const Value.absent(),
                required String detail,
                required int at,
              }) => NoticesCompanion.insert(
                id: id,
                kind: kind,
                recordId: recordId,
                detail: detail,
                at: at,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NoticesTable, NoticeRow>(table),
                  BaseReferences<_$KabinettDatabase, $NoticesTable, NoticeRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NoticesTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $NoticesTable,
      NoticeRow,
      $$NoticesTableFilterComposer,
      $$NoticesTableOrderingComposer,
      $$NoticesTableAnnotationComposer,
      $$NoticesTableCreateCompanionBuilder,
      $$NoticesTableUpdateCompanionBuilder,
      (NoticeRow, BaseReferences<_$KabinettDatabase, $NoticesTable, NoticeRow>),
      NoticeRow,
      PrefetchHooks Function()
    >;
typedef $$MetaTableCreateCompanionBuilder = MetaCompanion Function({
  required String name,
  required String value,
  Value<int> rowid,
});
typedef $$MetaTableUpdateCompanionBuilder = MetaCompanion Function({
  Value<String> name,
  Value<String> value,
  Value<int> rowid,
});

class $$MetaTableFilterComposer
    extends Composer<_$KabinettDatabase, $MetaTable> {
  $$MetaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MetaTableOrderingComposer
    extends Composer<_$KabinettDatabase, $MetaTable> {
  $$MetaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MetaTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $MetaTable> {
  $$MetaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$MetaTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $MetaTable,
          MetaRow,
          $$MetaTableFilterComposer,
          $$MetaTableOrderingComposer,
          $$MetaTableAnnotationComposer,
          $$MetaTableCreateCompanionBuilder,
          $$MetaTableUpdateCompanionBuilder,
          (MetaRow, BaseReferences<_$KabinettDatabase, $MetaTable, MetaRow>),
          MetaRow,
          PrefetchHooks Function()
        > {
  $$MetaTableTableManager(_$KabinettDatabase db, $MetaTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MetaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MetaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MetaTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> name = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => MetaCompanion(name: name, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String name,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => MetaCompanion.insert(name: name, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MetaTable, MetaRow>(table),
                  BaseReferences<_$KabinettDatabase, $MetaTable, MetaRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MetaTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $MetaTable,
      MetaRow,
      $$MetaTableFilterComposer,
      $$MetaTableOrderingComposer,
      $$MetaTableAnnotationComposer,
      $$MetaTableCreateCompanionBuilder,
      $$MetaTableUpdateCompanionBuilder,
      (MetaRow, BaseReferences<_$KabinettDatabase, $MetaTable, MetaRow>),
      MetaRow,
      PrefetchHooks Function()
    >;
typedef $$PeersTableCreateCompanionBuilder = PeersCompanion Function({
  required String device,
  required String name,
  required String publicKey,
  Value<String?> database,
  Value<int> received,
  Value<int?> lastSync,
  Value<String?> address,
  Value<int> rowid,
});
typedef $$PeersTableUpdateCompanionBuilder = PeersCompanion Function({
  Value<String> device,
  Value<String> name,
  Value<String> publicKey,
  Value<String?> database,
  Value<int> received,
  Value<int?> lastSync,
  Value<String?> address,
  Value<int> rowid,
});

class $$PeersTableFilterComposer
    extends Composer<_$KabinettDatabase, $PeersTable> {
  $$PeersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get device => $composableBuilder(
    column: $table.device,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publicKey => $composableBuilder(
    column: $table.publicKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get database => $composableBuilder(
    column: $table.database,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get received => $composableBuilder(
    column: $table.received,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSync => $composableBuilder(
    column: $table.lastSync,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PeersTableOrderingComposer
    extends Composer<_$KabinettDatabase, $PeersTable> {
  $$PeersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get device => $composableBuilder(
    column: $table.device,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publicKey => $composableBuilder(
    column: $table.publicKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get database => $composableBuilder(
    column: $table.database,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get received => $composableBuilder(
    column: $table.received,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSync => $composableBuilder(
    column: $table.lastSync,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PeersTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $PeersTable> {
  $$PeersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get device =>
      $composableBuilder(column: $table.device, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get publicKey =>
      $composableBuilder(column: $table.publicKey, builder: (column) => column);

  GeneratedColumn<String> get database =>
      $composableBuilder(column: $table.database, builder: (column) => column);

  GeneratedColumn<int> get received =>
      $composableBuilder(column: $table.received, builder: (column) => column);

  GeneratedColumn<int> get lastSync =>
      $composableBuilder(column: $table.lastSync, builder: (column) => column);

  GeneratedColumn<String> get address =>
      $composableBuilder(column: $table.address, builder: (column) => column);
}

class $$PeersTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $PeersTable,
          PeerRow,
          $$PeersTableFilterComposer,
          $$PeersTableOrderingComposer,
          $$PeersTableAnnotationComposer,
          $$PeersTableCreateCompanionBuilder,
          $$PeersTableUpdateCompanionBuilder,
          (PeerRow, BaseReferences<_$KabinettDatabase, $PeersTable, PeerRow>),
          PeerRow,
          PrefetchHooks Function()
        > {
  $$PeersTableTableManager(_$KabinettDatabase db, $PeersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PeersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PeersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PeersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> device = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> publicKey = const Value.absent(),
                Value<String?> database = const Value.absent(),
                Value<int> received = const Value.absent(),
                Value<int?> lastSync = const Value.absent(),
                Value<String?> address = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PeersCompanion(
                device: device,
                name: name,
                publicKey: publicKey,
                database: database,
                received: received,
                lastSync: lastSync,
                address: address,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String device,
                required String name,
                required String publicKey,
                Value<String?> database = const Value.absent(),
                Value<int> received = const Value.absent(),
                Value<int?> lastSync = const Value.absent(),
                Value<String?> address = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PeersCompanion.insert(
                device: device,
                name: name,
                publicKey: publicKey,
                database: database,
                received: received,
                lastSync: lastSync,
                address: address,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PeersTable, PeerRow>(table),
                  BaseReferences<_$KabinettDatabase, $PeersTable, PeerRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PeersTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $PeersTable,
      PeerRow,
      $$PeersTableFilterComposer,
      $$PeersTableOrderingComposer,
      $$PeersTableAnnotationComposer,
      $$PeersTableCreateCompanionBuilder,
      $$PeersTableUpdateCompanionBuilder,
      (PeerRow, BaseReferences<_$KabinettDatabase, $PeersTable, PeerRow>),
      PeerRow,
      PrefetchHooks Function()
    >;
typedef $$TypesTableCreateCompanionBuilder = TypesCompanion Function({
  required String id,
  required String name,
  required String definition,
  required bool alive,
  Value<int> rowid,
});
typedef $$TypesTableUpdateCompanionBuilder = TypesCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> definition,
  Value<bool> alive,
  Value<int> rowid,
});

class $$TypesTableFilterComposer
    extends Composer<_$KabinettDatabase, $TypesTable> {
  $$TypesTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get definition => $composableBuilder(
    column: $table.definition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TypesTableOrderingComposer
    extends Composer<_$KabinettDatabase, $TypesTable> {
  $$TypesTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get definition => $composableBuilder(
    column: $table.definition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TypesTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $TypesTable> {
  $$TypesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get definition => $composableBuilder(
    column: $table.definition,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get alive =>
      $composableBuilder(column: $table.alive, builder: (column) => column);
}

class $$TypesTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $TypesTable,
          TypeRow,
          $$TypesTableFilterComposer,
          $$TypesTableOrderingComposer,
          $$TypesTableAnnotationComposer,
          $$TypesTableCreateCompanionBuilder,
          $$TypesTableUpdateCompanionBuilder,
          (TypeRow, BaseReferences<_$KabinettDatabase, $TypesTable, TypeRow>),
          TypeRow,
          PrefetchHooks Function()
        > {
  $$TypesTableTableManager(_$KabinettDatabase db, $TypesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TypesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TypesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TypesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> definition = const Value.absent(),
                Value<bool> alive = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TypesCompanion(
                id: id,
                name: name,
                definition: definition,
                alive: alive,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String definition,
                required bool alive,
                Value<int> rowid = const Value.absent(),
              }) => TypesCompanion.insert(
                id: id,
                name: name,
                definition: definition,
                alive: alive,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TypesTable, TypeRow>(table),
                  BaseReferences<_$KabinettDatabase, $TypesTable, TypeRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TypesTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $TypesTable,
      TypeRow,
      $$TypesTableFilterComposer,
      $$TypesTableOrderingComposer,
      $$TypesTableAnnotationComposer,
      $$TypesTableCreateCompanionBuilder,
      $$TypesTableUpdateCompanionBuilder,
      (TypeRow, BaseReferences<_$KabinettDatabase, $TypesTable, TypeRow>),
      TypeRow,
      PrefetchHooks Function()
    >;
typedef $$CollectionsTableCreateCompanionBuilder =
    CollectionsCompanion Function({
      required String id,
      required String typeId,
      required String name,
      Value<int?> color,
      required double position,
      required bool alive,
      Value<int> rowid,
    });
typedef $$CollectionsTableUpdateCompanionBuilder =
    CollectionsCompanion Function({
      Value<String> id,
      Value<String> typeId,
      Value<String> name,
      Value<int?> color,
      Value<double> position,
      Value<bool> alive,
      Value<int> rowid,
    });

class $$CollectionsTableFilterComposer
    extends Composer<_$KabinettDatabase, $CollectionsTable> {
  $$CollectionsTableFilterComposer({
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

  ColumnFilters<String> get typeId => $composableBuilder(
    column: $table.typeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CollectionsTableOrderingComposer
    extends Composer<_$KabinettDatabase, $CollectionsTable> {
  $$CollectionsTableOrderingComposer({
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

  ColumnOrderings<String> get typeId => $composableBuilder(
    column: $table.typeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CollectionsTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $CollectionsTable> {
  $$CollectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get typeId =>
      $composableBuilder(column: $table.typeId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<double> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<bool> get alive =>
      $composableBuilder(column: $table.alive, builder: (column) => column);
}

class $$CollectionsTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $CollectionsTable,
          CollectionRow,
          $$CollectionsTableFilterComposer,
          $$CollectionsTableOrderingComposer,
          $$CollectionsTableAnnotationComposer,
          $$CollectionsTableCreateCompanionBuilder,
          $$CollectionsTableUpdateCompanionBuilder,
          (
            CollectionRow,
            BaseReferences<
              _$KabinettDatabase,
              $CollectionsTable,
              CollectionRow
            >,
          ),
          CollectionRow,
          PrefetchHooks Function()
        > {
  $$CollectionsTableTableManager(_$KabinettDatabase db, $CollectionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CollectionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CollectionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CollectionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> typeId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int?> color = const Value.absent(),
                Value<double> position = const Value.absent(),
                Value<bool> alive = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollectionsCompanion(
                id: id,
                typeId: typeId,
                name: name,
                color: color,
                position: position,
                alive: alive,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String typeId,
                required String name,
                Value<int?> color = const Value.absent(),
                required double position,
                required bool alive,
                Value<int> rowid = const Value.absent(),
              }) => CollectionsCompanion.insert(
                id: id,
                typeId: typeId,
                name: name,
                color: color,
                position: position,
                alive: alive,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CollectionsTable, CollectionRow>(table),
                  BaseReferences<
                    _$KabinettDatabase,
                    $CollectionsTable,
                    CollectionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CollectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $CollectionsTable,
      CollectionRow,
      $$CollectionsTableFilterComposer,
      $$CollectionsTableOrderingComposer,
      $$CollectionsTableAnnotationComposer,
      $$CollectionsTableCreateCompanionBuilder,
      $$CollectionsTableUpdateCompanionBuilder,
      (
        CollectionRow,
        BaseReferences<_$KabinettDatabase, $CollectionsTable, CollectionRow>,
      ),
      CollectionRow,
      PrefetchHooks Function()
    >;
typedef $$ThingsTableCreateCompanionBuilder = ThingsCompanion Function({
  required String id,
  required String collectionId,
  required String title,
  required String sortTitle,
  required String fieldValues,
  required bool wanted,
  Value<String?> identityKey,
  required int createdAt,
  required int updatedAt,
  required bool alive,
  Value<int> rowid,
});
typedef $$ThingsTableUpdateCompanionBuilder = ThingsCompanion Function({
  Value<String> id,
  Value<String> collectionId,
  Value<String> title,
  Value<String> sortTitle,
  Value<String> fieldValues,
  Value<bool> wanted,
  Value<String?> identityKey,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<bool> alive,
  Value<int> rowid,
});

class $$ThingsTableFilterComposer
    extends Composer<_$KabinettDatabase, $ThingsTable> {
  $$ThingsTableFilterComposer({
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

  ColumnFilters<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortTitle => $composableBuilder(
    column: $table.sortTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fieldValues => $composableBuilder(
    column: $table.fieldValues,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get wanted => $composableBuilder(
    column: $table.wanted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get identityKey => $composableBuilder(
    column: $table.identityKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ThingsTableOrderingComposer
    extends Composer<_$KabinettDatabase, $ThingsTable> {
  $$ThingsTableOrderingComposer({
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

  ColumnOrderings<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortTitle => $composableBuilder(
    column: $table.sortTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fieldValues => $composableBuilder(
    column: $table.fieldValues,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get wanted => $composableBuilder(
    column: $table.wanted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get identityKey => $composableBuilder(
    column: $table.identityKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ThingsTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $ThingsTable> {
  $$ThingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get sortTitle =>
      $composableBuilder(column: $table.sortTitle, builder: (column) => column);

  GeneratedColumn<String> get fieldValues => $composableBuilder(
    column: $table.fieldValues,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get wanted =>
      $composableBuilder(column: $table.wanted, builder: (column) => column);

  GeneratedColumn<String> get identityKey => $composableBuilder(
    column: $table.identityKey,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get alive =>
      $composableBuilder(column: $table.alive, builder: (column) => column);
}

class $$ThingsTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $ThingsTable,
          ThingRow,
          $$ThingsTableFilterComposer,
          $$ThingsTableOrderingComposer,
          $$ThingsTableAnnotationComposer,
          $$ThingsTableCreateCompanionBuilder,
          $$ThingsTableUpdateCompanionBuilder,
          (
            ThingRow,
            BaseReferences<_$KabinettDatabase, $ThingsTable, ThingRow>,
          ),
          ThingRow,
          PrefetchHooks Function()
        > {
  $$ThingsTableTableManager(_$KabinettDatabase db, $ThingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ThingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ThingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ThingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> collectionId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> sortTitle = const Value.absent(),
                Value<String> fieldValues = const Value.absent(),
                Value<bool> wanted = const Value.absent(),
                Value<String?> identityKey = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<bool> alive = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ThingsCompanion(
                id: id,
                collectionId: collectionId,
                title: title,
                sortTitle: sortTitle,
                fieldValues: fieldValues,
                wanted: wanted,
                identityKey: identityKey,
                createdAt: createdAt,
                updatedAt: updatedAt,
                alive: alive,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String collectionId,
                required String title,
                required String sortTitle,
                required String fieldValues,
                required bool wanted,
                Value<String?> identityKey = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                required bool alive,
                Value<int> rowid = const Value.absent(),
              }) => ThingsCompanion.insert(
                id: id,
                collectionId: collectionId,
                title: title,
                sortTitle: sortTitle,
                fieldValues: fieldValues,
                wanted: wanted,
                identityKey: identityKey,
                createdAt: createdAt,
                updatedAt: updatedAt,
                alive: alive,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ThingsTable, ThingRow>(table),
                  BaseReferences<_$KabinettDatabase, $ThingsTable, ThingRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ThingsTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $ThingsTable,
      ThingRow,
      $$ThingsTableFilterComposer,
      $$ThingsTableOrderingComposer,
      $$ThingsTableAnnotationComposer,
      $$ThingsTableCreateCompanionBuilder,
      $$ThingsTableUpdateCompanionBuilder,
      (ThingRow, BaseReferences<_$KabinettDatabase, $ThingsTable, ThingRow>),
      ThingRow,
      PrefetchHooks Function()
    >;
typedef $$CopiesTableCreateCompanionBuilder = CopiesCompanion Function({
  required String id,
  required String thingId,
  Value<String?> condition,
  Value<int?> paidMinor,
  Value<String?> paidCurrency,
  Value<String?> acquired,
  Value<String?> locationId,
  required String notes,
  required String fieldValues,
  required int createdAt,
  required bool alive,
  Value<int> rowid,
});
typedef $$CopiesTableUpdateCompanionBuilder = CopiesCompanion Function({
  Value<String> id,
  Value<String> thingId,
  Value<String?> condition,
  Value<int?> paidMinor,
  Value<String?> paidCurrency,
  Value<String?> acquired,
  Value<String?> locationId,
  Value<String> notes,
  Value<String> fieldValues,
  Value<int> createdAt,
  Value<bool> alive,
  Value<int> rowid,
});

class $$CopiesTableFilterComposer
    extends Composer<_$KabinettDatabase, $CopiesTable> {
  $$CopiesTableFilterComposer({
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

  ColumnFilters<String> get thingId => $composableBuilder(
    column: $table.thingId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get condition => $composableBuilder(
    column: $table.condition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get paidMinor => $composableBuilder(
    column: $table.paidMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paidCurrency => $composableBuilder(
    column: $table.paidCurrency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get acquired => $composableBuilder(
    column: $table.acquired,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fieldValues => $composableBuilder(
    column: $table.fieldValues,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CopiesTableOrderingComposer
    extends Composer<_$KabinettDatabase, $CopiesTable> {
  $$CopiesTableOrderingComposer({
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

  ColumnOrderings<String> get thingId => $composableBuilder(
    column: $table.thingId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get condition => $composableBuilder(
    column: $table.condition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get paidMinor => $composableBuilder(
    column: $table.paidMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paidCurrency => $composableBuilder(
    column: $table.paidCurrency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get acquired => $composableBuilder(
    column: $table.acquired,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fieldValues => $composableBuilder(
    column: $table.fieldValues,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CopiesTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $CopiesTable> {
  $$CopiesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get thingId =>
      $composableBuilder(column: $table.thingId, builder: (column) => column);

  GeneratedColumn<String> get condition =>
      $composableBuilder(column: $table.condition, builder: (column) => column);

  GeneratedColumn<int> get paidMinor =>
      $composableBuilder(column: $table.paidMinor, builder: (column) => column);

  GeneratedColumn<String> get paidCurrency => $composableBuilder(
    column: $table.paidCurrency,
    builder: (column) => column,
  );

  GeneratedColumn<String> get acquired =>
      $composableBuilder(column: $table.acquired, builder: (column) => column);

  GeneratedColumn<String> get locationId => $composableBuilder(
    column: $table.locationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get fieldValues => $composableBuilder(
    column: $table.fieldValues,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<bool> get alive =>
      $composableBuilder(column: $table.alive, builder: (column) => column);
}

class $$CopiesTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $CopiesTable,
          CopyRow,
          $$CopiesTableFilterComposer,
          $$CopiesTableOrderingComposer,
          $$CopiesTableAnnotationComposer,
          $$CopiesTableCreateCompanionBuilder,
          $$CopiesTableUpdateCompanionBuilder,
          (CopyRow, BaseReferences<_$KabinettDatabase, $CopiesTable, CopyRow>),
          CopyRow,
          PrefetchHooks Function()
        > {
  $$CopiesTableTableManager(_$KabinettDatabase db, $CopiesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CopiesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CopiesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CopiesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> thingId = const Value.absent(),
                Value<String?> condition = const Value.absent(),
                Value<int?> paidMinor = const Value.absent(),
                Value<String?> paidCurrency = const Value.absent(),
                Value<String?> acquired = const Value.absent(),
                Value<String?> locationId = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<String> fieldValues = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<bool> alive = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CopiesCompanion(
                id: id,
                thingId: thingId,
                condition: condition,
                paidMinor: paidMinor,
                paidCurrency: paidCurrency,
                acquired: acquired,
                locationId: locationId,
                notes: notes,
                fieldValues: fieldValues,
                createdAt: createdAt,
                alive: alive,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String thingId,
                Value<String?> condition = const Value.absent(),
                Value<int?> paidMinor = const Value.absent(),
                Value<String?> paidCurrency = const Value.absent(),
                Value<String?> acquired = const Value.absent(),
                Value<String?> locationId = const Value.absent(),
                required String notes,
                required String fieldValues,
                required int createdAt,
                required bool alive,
                Value<int> rowid = const Value.absent(),
              }) => CopiesCompanion.insert(
                id: id,
                thingId: thingId,
                condition: condition,
                paidMinor: paidMinor,
                paidCurrency: paidCurrency,
                acquired: acquired,
                locationId: locationId,
                notes: notes,
                fieldValues: fieldValues,
                createdAt: createdAt,
                alive: alive,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CopiesTable, CopyRow>(table),
                  BaseReferences<_$KabinettDatabase, $CopiesTable, CopyRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CopiesTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $CopiesTable,
      CopyRow,
      $$CopiesTableFilterComposer,
      $$CopiesTableOrderingComposer,
      $$CopiesTableAnnotationComposer,
      $$CopiesTableCreateCompanionBuilder,
      $$CopiesTableUpdateCompanionBuilder,
      (CopyRow, BaseReferences<_$KabinettDatabase, $CopiesTable, CopyRow>),
      CopyRow,
      PrefetchHooks Function()
    >;
typedef $$SetsTableCreateCompanionBuilder = SetsCompanion Function({
  required String id,
  required String collectionId,
  required String name,
  Value<String?> checklistId,
  Value<int?> checklistVersion,
  required String author,
  Value<String?> source,
  required int createdAt,
  required bool alive,
  Value<int> rowid,
});
typedef $$SetsTableUpdateCompanionBuilder = SetsCompanion Function({
  Value<String> id,
  Value<String> collectionId,
  Value<String> name,
  Value<String?> checklistId,
  Value<int?> checklistVersion,
  Value<String> author,
  Value<String?> source,
  Value<int> createdAt,
  Value<bool> alive,
  Value<int> rowid,
});

class $$SetsTableFilterComposer
    extends Composer<_$KabinettDatabase, $SetsTable> {
  $$SetsTableFilterComposer({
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

  ColumnFilters<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get checklistId => $composableBuilder(
    column: $table.checklistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get checklistVersion => $composableBuilder(
    column: $table.checklistVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SetsTableOrderingComposer
    extends Composer<_$KabinettDatabase, $SetsTable> {
  $$SetsTableOrderingComposer({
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

  ColumnOrderings<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get checklistId => $composableBuilder(
    column: $table.checklistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get checklistVersion => $composableBuilder(
    column: $table.checklistVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SetsTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $SetsTable> {
  $$SetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get checklistId => $composableBuilder(
    column: $table.checklistId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get checklistVersion => $composableBuilder(
    column: $table.checklistVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get author =>
      $composableBuilder(column: $table.author, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<bool> get alive =>
      $composableBuilder(column: $table.alive, builder: (column) => column);
}

class $$SetsTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $SetsTable,
          SetRow,
          $$SetsTableFilterComposer,
          $$SetsTableOrderingComposer,
          $$SetsTableAnnotationComposer,
          $$SetsTableCreateCompanionBuilder,
          $$SetsTableUpdateCompanionBuilder,
          (SetRow, BaseReferences<_$KabinettDatabase, $SetsTable, SetRow>),
          SetRow,
          PrefetchHooks Function()
        > {
  $$SetsTableTableManager(_$KabinettDatabase db, $SetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> collectionId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> checklistId = const Value.absent(),
                Value<int?> checklistVersion = const Value.absent(),
                Value<String> author = const Value.absent(),
                Value<String?> source = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<bool> alive = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SetsCompanion(
                id: id,
                collectionId: collectionId,
                name: name,
                checklistId: checklistId,
                checklistVersion: checklistVersion,
                author: author,
                source: source,
                createdAt: createdAt,
                alive: alive,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String collectionId,
                required String name,
                Value<String?> checklistId = const Value.absent(),
                Value<int?> checklistVersion = const Value.absent(),
                required String author,
                Value<String?> source = const Value.absent(),
                required int createdAt,
                required bool alive,
                Value<int> rowid = const Value.absent(),
              }) => SetsCompanion.insert(
                id: id,
                collectionId: collectionId,
                name: name,
                checklistId: checklistId,
                checklistVersion: checklistVersion,
                author: author,
                source: source,
                createdAt: createdAt,
                alive: alive,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SetsTable, SetRow>(table),
                  BaseReferences<_$KabinettDatabase, $SetsTable, SetRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SetsTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $SetsTable,
      SetRow,
      $$SetsTableFilterComposer,
      $$SetsTableOrderingComposer,
      $$SetsTableAnnotationComposer,
      $$SetsTableCreateCompanionBuilder,
      $$SetsTableUpdateCompanionBuilder,
      (SetRow, BaseReferences<_$KabinettDatabase, $SetsTable, SetRow>),
      SetRow,
      PrefetchHooks Function()
    >;
typedef $$SetEntriesTableCreateCompanionBuilder = SetEntriesCompanion Function({
  required String id,
  required String setId,
  Value<String?> checklistEntryId,
  required String label,
  Value<String?> number,
  Value<String?> variant,
  required String fieldValues,
  Value<String?> thingId,
  required double position,
  required bool alive,
  Value<int> rowid,
});
typedef $$SetEntriesTableUpdateCompanionBuilder = SetEntriesCompanion Function({
  Value<String> id,
  Value<String> setId,
  Value<String?> checklistEntryId,
  Value<String> label,
  Value<String?> number,
  Value<String?> variant,
  Value<String> fieldValues,
  Value<String?> thingId,
  Value<double> position,
  Value<bool> alive,
  Value<int> rowid,
});

class $$SetEntriesTableFilterComposer
    extends Composer<_$KabinettDatabase, $SetEntriesTable> {
  $$SetEntriesTableFilterComposer({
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

  ColumnFilters<String> get setId => $composableBuilder(
    column: $table.setId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get checklistEntryId => $composableBuilder(
    column: $table.checklistEntryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variant => $composableBuilder(
    column: $table.variant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fieldValues => $composableBuilder(
    column: $table.fieldValues,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get thingId => $composableBuilder(
    column: $table.thingId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SetEntriesTableOrderingComposer
    extends Composer<_$KabinettDatabase, $SetEntriesTable> {
  $$SetEntriesTableOrderingComposer({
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

  ColumnOrderings<String> get setId => $composableBuilder(
    column: $table.setId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get checklistEntryId => $composableBuilder(
    column: $table.checklistEntryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variant => $composableBuilder(
    column: $table.variant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fieldValues => $composableBuilder(
    column: $table.fieldValues,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get thingId => $composableBuilder(
    column: $table.thingId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SetEntriesTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $SetEntriesTable> {
  $$SetEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get setId =>
      $composableBuilder(column: $table.setId, builder: (column) => column);

  GeneratedColumn<String> get checklistEntryId => $composableBuilder(
    column: $table.checklistEntryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<String> get number =>
      $composableBuilder(column: $table.number, builder: (column) => column);

  GeneratedColumn<String> get variant =>
      $composableBuilder(column: $table.variant, builder: (column) => column);

  GeneratedColumn<String> get fieldValues => $composableBuilder(
    column: $table.fieldValues,
    builder: (column) => column,
  );

  GeneratedColumn<String> get thingId =>
      $composableBuilder(column: $table.thingId, builder: (column) => column);

  GeneratedColumn<double> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<bool> get alive =>
      $composableBuilder(column: $table.alive, builder: (column) => column);
}

class $$SetEntriesTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $SetEntriesTable,
          EntryRow,
          $$SetEntriesTableFilterComposer,
          $$SetEntriesTableOrderingComposer,
          $$SetEntriesTableAnnotationComposer,
          $$SetEntriesTableCreateCompanionBuilder,
          $$SetEntriesTableUpdateCompanionBuilder,
          (
            EntryRow,
            BaseReferences<_$KabinettDatabase, $SetEntriesTable, EntryRow>,
          ),
          EntryRow,
          PrefetchHooks Function()
        > {
  $$SetEntriesTableTableManager(_$KabinettDatabase db, $SetEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SetEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SetEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SetEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> setId = const Value.absent(),
                Value<String?> checklistEntryId = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<String?> number = const Value.absent(),
                Value<String?> variant = const Value.absent(),
                Value<String> fieldValues = const Value.absent(),
                Value<String?> thingId = const Value.absent(),
                Value<double> position = const Value.absent(),
                Value<bool> alive = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SetEntriesCompanion(
                id: id,
                setId: setId,
                checklistEntryId: checklistEntryId,
                label: label,
                number: number,
                variant: variant,
                fieldValues: fieldValues,
                thingId: thingId,
                position: position,
                alive: alive,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String setId,
                Value<String?> checklistEntryId = const Value.absent(),
                required String label,
                Value<String?> number = const Value.absent(),
                Value<String?> variant = const Value.absent(),
                required String fieldValues,
                Value<String?> thingId = const Value.absent(),
                required double position,
                required bool alive,
                Value<int> rowid = const Value.absent(),
              }) => SetEntriesCompanion.insert(
                id: id,
                setId: setId,
                checklistEntryId: checklistEntryId,
                label: label,
                number: number,
                variant: variant,
                fieldValues: fieldValues,
                thingId: thingId,
                position: position,
                alive: alive,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SetEntriesTable, EntryRow>(table),
                  BaseReferences<
                    _$KabinettDatabase,
                    $SetEntriesTable,
                    EntryRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SetEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $SetEntriesTable,
      EntryRow,
      $$SetEntriesTableFilterComposer,
      $$SetEntriesTableOrderingComposer,
      $$SetEntriesTableAnnotationComposer,
      $$SetEntriesTableCreateCompanionBuilder,
      $$SetEntriesTableUpdateCompanionBuilder,
      (
        EntryRow,
        BaseReferences<_$KabinettDatabase, $SetEntriesTable, EntryRow>,
      ),
      EntryRow,
      PrefetchHooks Function()
    >;
typedef $$LocationsTableCreateCompanionBuilder = LocationsCompanion Function({
  required String id,
  required String name,
  Value<String?> parentId,
  required bool freed,
  required bool alive,
  Value<int> rowid,
});
typedef $$LocationsTableUpdateCompanionBuilder = LocationsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String?> parentId,
  Value<bool> freed,
  Value<bool> alive,
  Value<int> rowid,
});

class $$LocationsTableFilterComposer
    extends Composer<_$KabinettDatabase, $LocationsTable> {
  $$LocationsTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get freed => $composableBuilder(
    column: $table.freed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocationsTableOrderingComposer
    extends Composer<_$KabinettDatabase, $LocationsTable> {
  $$LocationsTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get freed => $composableBuilder(
    column: $table.freed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocationsTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $LocationsTable> {
  $$LocationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => column);

  GeneratedColumn<bool> get freed =>
      $composableBuilder(column: $table.freed, builder: (column) => column);

  GeneratedColumn<bool> get alive =>
      $composableBuilder(column: $table.alive, builder: (column) => column);
}

class $$LocationsTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $LocationsTable,
          LocationRow,
          $$LocationsTableFilterComposer,
          $$LocationsTableOrderingComposer,
          $$LocationsTableAnnotationComposer,
          $$LocationsTableCreateCompanionBuilder,
          $$LocationsTableUpdateCompanionBuilder,
          (
            LocationRow,
            BaseReferences<_$KabinettDatabase, $LocationsTable, LocationRow>,
          ),
          LocationRow,
          PrefetchHooks Function()
        > {
  $$LocationsTableTableManager(_$KabinettDatabase db, $LocationsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> parentId = const Value.absent(),
                Value<bool> freed = const Value.absent(),
                Value<bool> alive = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocationsCompanion(
                id: id,
                name: name,
                parentId: parentId,
                freed: freed,
                alive: alive,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String?> parentId = const Value.absent(),
                required bool freed,
                required bool alive,
                Value<int> rowid = const Value.absent(),
              }) => LocationsCompanion.insert(
                id: id,
                name: name,
                parentId: parentId,
                freed: freed,
                alive: alive,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocationsTable, LocationRow>(table),
                  BaseReferences<
                    _$KabinettDatabase,
                    $LocationsTable,
                    LocationRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocationsTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $LocationsTable,
      LocationRow,
      $$LocationsTableFilterComposer,
      $$LocationsTableOrderingComposer,
      $$LocationsTableAnnotationComposer,
      $$LocationsTableCreateCompanionBuilder,
      $$LocationsTableUpdateCompanionBuilder,
      (
        LocationRow,
        BaseReferences<_$KabinettDatabase, $LocationsTable, LocationRow>,
      ),
      LocationRow,
      PrefetchHooks Function()
    >;
typedef $$LoansTableCreateCompanionBuilder = LoansCompanion Function({
  required String id,
  required String copyId,
  required String borrower,
  required String dateOut,
  Value<String?> dateDue,
  Value<String?> dateReturned,
  required bool alive,
  Value<int> rowid,
});
typedef $$LoansTableUpdateCompanionBuilder = LoansCompanion Function({
  Value<String> id,
  Value<String> copyId,
  Value<String> borrower,
  Value<String> dateOut,
  Value<String?> dateDue,
  Value<String?> dateReturned,
  Value<bool> alive,
  Value<int> rowid,
});

class $$LoansTableFilterComposer
    extends Composer<_$KabinettDatabase, $LoansTable> {
  $$LoansTableFilterComposer({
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

  ColumnFilters<String> get copyId => $composableBuilder(
    column: $table.copyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get borrower => $composableBuilder(
    column: $table.borrower,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateOut => $composableBuilder(
    column: $table.dateOut,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateDue => $composableBuilder(
    column: $table.dateDue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateReturned => $composableBuilder(
    column: $table.dateReturned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LoansTableOrderingComposer
    extends Composer<_$KabinettDatabase, $LoansTable> {
  $$LoansTableOrderingComposer({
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

  ColumnOrderings<String> get copyId => $composableBuilder(
    column: $table.copyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get borrower => $composableBuilder(
    column: $table.borrower,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateOut => $composableBuilder(
    column: $table.dateOut,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateDue => $composableBuilder(
    column: $table.dateDue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateReturned => $composableBuilder(
    column: $table.dateReturned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LoansTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $LoansTable> {
  $$LoansTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get copyId =>
      $composableBuilder(column: $table.copyId, builder: (column) => column);

  GeneratedColumn<String> get borrower =>
      $composableBuilder(column: $table.borrower, builder: (column) => column);

  GeneratedColumn<String> get dateOut =>
      $composableBuilder(column: $table.dateOut, builder: (column) => column);

  GeneratedColumn<String> get dateDue =>
      $composableBuilder(column: $table.dateDue, builder: (column) => column);

  GeneratedColumn<String> get dateReturned => $composableBuilder(
    column: $table.dateReturned,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get alive =>
      $composableBuilder(column: $table.alive, builder: (column) => column);
}

class $$LoansTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $LoansTable,
          LoanRow,
          $$LoansTableFilterComposer,
          $$LoansTableOrderingComposer,
          $$LoansTableAnnotationComposer,
          $$LoansTableCreateCompanionBuilder,
          $$LoansTableUpdateCompanionBuilder,
          (LoanRow, BaseReferences<_$KabinettDatabase, $LoansTable, LoanRow>),
          LoanRow,
          PrefetchHooks Function()
        > {
  $$LoansTableTableManager(_$KabinettDatabase db, $LoansTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LoansTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LoansTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LoansTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> copyId = const Value.absent(),
                Value<String> borrower = const Value.absent(),
                Value<String> dateOut = const Value.absent(),
                Value<String?> dateDue = const Value.absent(),
                Value<String?> dateReturned = const Value.absent(),
                Value<bool> alive = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LoansCompanion(
                id: id,
                copyId: copyId,
                borrower: borrower,
                dateOut: dateOut,
                dateDue: dateDue,
                dateReturned: dateReturned,
                alive: alive,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String copyId,
                required String borrower,
                required String dateOut,
                Value<String?> dateDue = const Value.absent(),
                Value<String?> dateReturned = const Value.absent(),
                required bool alive,
                Value<int> rowid = const Value.absent(),
              }) => LoansCompanion.insert(
                id: id,
                copyId: copyId,
                borrower: borrower,
                dateOut: dateOut,
                dateDue: dateDue,
                dateReturned: dateReturned,
                alive: alive,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LoansTable, LoanRow>(table),
                  BaseReferences<_$KabinettDatabase, $LoansTable, LoanRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LoansTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $LoansTable,
      LoanRow,
      $$LoansTableFilterComposer,
      $$LoansTableOrderingComposer,
      $$LoansTableAnnotationComposer,
      $$LoansTableCreateCompanionBuilder,
      $$LoansTableUpdateCompanionBuilder,
      (LoanRow, BaseReferences<_$KabinettDatabase, $LoansTable, LoanRow>),
      LoanRow,
      PrefetchHooks Function()
    >;
typedef $$CopyValuesTableCreateCompanionBuilder = CopyValuesCompanion Function({
  required String id,
  required String copyId,
  required int minor,
  required String currency,
  required String date,
  required String source,
  required bool alive,
  Value<int> rowid,
});
typedef $$CopyValuesTableUpdateCompanionBuilder = CopyValuesCompanion Function({
  Value<String> id,
  Value<String> copyId,
  Value<int> minor,
  Value<String> currency,
  Value<String> date,
  Value<String> source,
  Value<bool> alive,
  Value<int> rowid,
});

class $$CopyValuesTableFilterComposer
    extends Composer<_$KabinettDatabase, $CopyValuesTable> {
  $$CopyValuesTableFilterComposer({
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

  ColumnFilters<String> get copyId => $composableBuilder(
    column: $table.copyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minor => $composableBuilder(
    column: $table.minor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CopyValuesTableOrderingComposer
    extends Composer<_$KabinettDatabase, $CopyValuesTable> {
  $$CopyValuesTableOrderingComposer({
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

  ColumnOrderings<String> get copyId => $composableBuilder(
    column: $table.copyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minor => $composableBuilder(
    column: $table.minor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CopyValuesTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $CopyValuesTable> {
  $$CopyValuesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get copyId =>
      $composableBuilder(column: $table.copyId, builder: (column) => column);

  GeneratedColumn<int> get minor =>
      $composableBuilder(column: $table.minor, builder: (column) => column);

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<bool> get alive =>
      $composableBuilder(column: $table.alive, builder: (column) => column);
}

class $$CopyValuesTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $CopyValuesTable,
          ValueRow,
          $$CopyValuesTableFilterComposer,
          $$CopyValuesTableOrderingComposer,
          $$CopyValuesTableAnnotationComposer,
          $$CopyValuesTableCreateCompanionBuilder,
          $$CopyValuesTableUpdateCompanionBuilder,
          (
            ValueRow,
            BaseReferences<_$KabinettDatabase, $CopyValuesTable, ValueRow>,
          ),
          ValueRow,
          PrefetchHooks Function()
        > {
  $$CopyValuesTableTableManager(_$KabinettDatabase db, $CopyValuesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CopyValuesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CopyValuesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CopyValuesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> copyId = const Value.absent(),
                Value<int> minor = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<bool> alive = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CopyValuesCompanion(
                id: id,
                copyId: copyId,
                minor: minor,
                currency: currency,
                date: date,
                source: source,
                alive: alive,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String copyId,
                required int minor,
                required String currency,
                required String date,
                required String source,
                required bool alive,
                Value<int> rowid = const Value.absent(),
              }) => CopyValuesCompanion.insert(
                id: id,
                copyId: copyId,
                minor: minor,
                currency: currency,
                date: date,
                source: source,
                alive: alive,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CopyValuesTable, ValueRow>(table),
                  BaseReferences<
                    _$KabinettDatabase,
                    $CopyValuesTable,
                    ValueRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CopyValuesTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $CopyValuesTable,
      ValueRow,
      $$CopyValuesTableFilterComposer,
      $$CopyValuesTableOrderingComposer,
      $$CopyValuesTableAnnotationComposer,
      $$CopyValuesTableCreateCompanionBuilder,
      $$CopyValuesTableUpdateCompanionBuilder,
      (
        ValueRow,
        BaseReferences<_$KabinettDatabase, $CopyValuesTable, ValueRow>,
      ),
      ValueRow,
      PrefetchHooks Function()
    >;
typedef $$PhotosTableCreateCompanionBuilder = PhotosCompanion Function({
  required String id,
  required String ownerId,
  required String hash,
  required double position,
  required bool alive,
  Value<int> rowid,
});
typedef $$PhotosTableUpdateCompanionBuilder = PhotosCompanion Function({
  Value<String> id,
  Value<String> ownerId,
  Value<String> hash,
  Value<double> position,
  Value<bool> alive,
  Value<int> rowid,
});

class $$PhotosTableFilterComposer
    extends Composer<_$KabinettDatabase, $PhotosTable> {
  $$PhotosTableFilterComposer({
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

  ColumnFilters<String> get hash => $composableBuilder(
    column: $table.hash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PhotosTableOrderingComposer
    extends Composer<_$KabinettDatabase, $PhotosTable> {
  $$PhotosTableOrderingComposer({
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

  ColumnOrderings<String> get hash => $composableBuilder(
    column: $table.hash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PhotosTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $PhotosTable> {
  $$PhotosTableAnnotationComposer({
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

  GeneratedColumn<String> get hash =>
      $composableBuilder(column: $table.hash, builder: (column) => column);

  GeneratedColumn<double> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<bool> get alive =>
      $composableBuilder(column: $table.alive, builder: (column) => column);
}

class $$PhotosTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $PhotosTable,
          PhotoRow,
          $$PhotosTableFilterComposer,
          $$PhotosTableOrderingComposer,
          $$PhotosTableAnnotationComposer,
          $$PhotosTableCreateCompanionBuilder,
          $$PhotosTableUpdateCompanionBuilder,
          (
            PhotoRow,
            BaseReferences<_$KabinettDatabase, $PhotosTable, PhotoRow>,
          ),
          PhotoRow,
          PrefetchHooks Function()
        > {
  $$PhotosTableTableManager(_$KabinettDatabase db, $PhotosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PhotosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PhotosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PhotosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> ownerId = const Value.absent(),
                Value<String> hash = const Value.absent(),
                Value<double> position = const Value.absent(),
                Value<bool> alive = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PhotosCompanion(
                id: id,
                ownerId: ownerId,
                hash: hash,
                position: position,
                alive: alive,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String ownerId,
                required String hash,
                required double position,
                required bool alive,
                Value<int> rowid = const Value.absent(),
              }) => PhotosCompanion.insert(
                id: id,
                ownerId: ownerId,
                hash: hash,
                position: position,
                alive: alive,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PhotosTable, PhotoRow>(table),
                  BaseReferences<_$KabinettDatabase, $PhotosTable, PhotoRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PhotosTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $PhotosTable,
      PhotoRow,
      $$PhotosTableFilterComposer,
      $$PhotosTableOrderingComposer,
      $$PhotosTableAnnotationComposer,
      $$PhotosTableCreateCompanionBuilder,
      $$PhotosTableUpdateCompanionBuilder,
      (PhotoRow, BaseReferences<_$KabinettDatabase, $PhotosTable, PhotoRow>),
      PhotoRow,
      PrefetchHooks Function()
    >;
typedef $$TagsTableCreateCompanionBuilder = TagsCompanion Function({
  required String id,
  required String name,
  required bool alive,
  Value<int> rowid,
});
typedef $$TagsTableUpdateCompanionBuilder = TagsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<bool> alive,
  Value<int> rowid,
});

class $$TagsTableFilterComposer
    extends Composer<_$KabinettDatabase, $TagsTable> {
  $$TagsTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TagsTableOrderingComposer
    extends Composer<_$KabinettDatabase, $TagsTable> {
  $$TagsTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TagsTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $TagsTable> {
  $$TagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<bool> get alive =>
      $composableBuilder(column: $table.alive, builder: (column) => column);
}

class $$TagsTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $TagsTable,
          TagRow,
          $$TagsTableFilterComposer,
          $$TagsTableOrderingComposer,
          $$TagsTableAnnotationComposer,
          $$TagsTableCreateCompanionBuilder,
          $$TagsTableUpdateCompanionBuilder,
          (TagRow, BaseReferences<_$KabinettDatabase, $TagsTable, TagRow>),
          TagRow,
          PrefetchHooks Function()
        > {
  $$TagsTableTableManager(_$KabinettDatabase db, $TagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<bool> alive = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => TagsCompanion(id: id, name: name, alive: alive, rowid: rowid),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required bool alive,
                Value<int> rowid = const Value.absent(),
              }) => TagsCompanion.insert(
                id: id,
                name: name,
                alive: alive,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TagsTable, TagRow>(table),
                  BaseReferences<_$KabinettDatabase, $TagsTable, TagRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TagsTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $TagsTable,
      TagRow,
      $$TagsTableFilterComposer,
      $$TagsTableOrderingComposer,
      $$TagsTableAnnotationComposer,
      $$TagsTableCreateCompanionBuilder,
      $$TagsTableUpdateCompanionBuilder,
      (TagRow, BaseReferences<_$KabinettDatabase, $TagsTable, TagRow>),
      TagRow,
      PrefetchHooks Function()
    >;
typedef $$ThingTagsTableCreateCompanionBuilder = ThingTagsCompanion Function({
  required String thingId,
  required String tagId,
  Value<int> rowid,
});
typedef $$ThingTagsTableUpdateCompanionBuilder = ThingTagsCompanion Function({
  Value<String> thingId,
  Value<String> tagId,
  Value<int> rowid,
});

class $$ThingTagsTableFilterComposer
    extends Composer<_$KabinettDatabase, $ThingTagsTable> {
  $$ThingTagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get thingId => $composableBuilder(
    column: $table.thingId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tagId => $composableBuilder(
    column: $table.tagId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ThingTagsTableOrderingComposer
    extends Composer<_$KabinettDatabase, $ThingTagsTable> {
  $$ThingTagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get thingId => $composableBuilder(
    column: $table.thingId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tagId => $composableBuilder(
    column: $table.tagId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ThingTagsTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $ThingTagsTable> {
  $$ThingTagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get thingId =>
      $composableBuilder(column: $table.thingId, builder: (column) => column);

  GeneratedColumn<String> get tagId =>
      $composableBuilder(column: $table.tagId, builder: (column) => column);
}

class $$ThingTagsTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $ThingTagsTable,
          ThingTagRow,
          $$ThingTagsTableFilterComposer,
          $$ThingTagsTableOrderingComposer,
          $$ThingTagsTableAnnotationComposer,
          $$ThingTagsTableCreateCompanionBuilder,
          $$ThingTagsTableUpdateCompanionBuilder,
          (
            ThingTagRow,
            BaseReferences<_$KabinettDatabase, $ThingTagsTable, ThingTagRow>,
          ),
          ThingTagRow,
          PrefetchHooks Function()
        > {
  $$ThingTagsTableTableManager(_$KabinettDatabase db, $ThingTagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ThingTagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ThingTagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ThingTagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> thingId = const Value.absent(),
                Value<String> tagId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ThingTagsCompanion(
                thingId: thingId,
                tagId: tagId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String thingId,
                required String tagId,
                Value<int> rowid = const Value.absent(),
              }) => ThingTagsCompanion.insert(
                thingId: thingId,
                tagId: tagId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ThingTagsTable, ThingTagRow>(table),
                  BaseReferences<
                    _$KabinettDatabase,
                    $ThingTagsTable,
                    ThingTagRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ThingTagsTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $ThingTagsTable,
      ThingTagRow,
      $$ThingTagsTableFilterComposer,
      $$ThingTagsTableOrderingComposer,
      $$ThingTagsTableAnnotationComposer,
      $$ThingTagsTableCreateCompanionBuilder,
      $$ThingTagsTableUpdateCompanionBuilder,
      (
        ThingTagRow,
        BaseReferences<_$KabinettDatabase, $ThingTagsTable, ThingTagRow>,
      ),
      ThingTagRow,
      PrefetchHooks Function()
    >;
typedef $$SavedViewsTableCreateCompanionBuilder = SavedViewsCompanion Function({
  required String id,
  required String collectionId,
  required String name,
  required String definition,
  required bool alive,
  Value<int> rowid,
});
typedef $$SavedViewsTableUpdateCompanionBuilder = SavedViewsCompanion Function({
  Value<String> id,
  Value<String> collectionId,
  Value<String> name,
  Value<String> definition,
  Value<bool> alive,
  Value<int> rowid,
});

class $$SavedViewsTableFilterComposer
    extends Composer<_$KabinettDatabase, $SavedViewsTable> {
  $$SavedViewsTableFilterComposer({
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

  ColumnFilters<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get definition => $composableBuilder(
    column: $table.definition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SavedViewsTableOrderingComposer
    extends Composer<_$KabinettDatabase, $SavedViewsTable> {
  $$SavedViewsTableOrderingComposer({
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

  ColumnOrderings<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get definition => $composableBuilder(
    column: $table.definition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alive => $composableBuilder(
    column: $table.alive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SavedViewsTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $SavedViewsTable> {
  $$SavedViewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get collectionId => $composableBuilder(
    column: $table.collectionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get definition => $composableBuilder(
    column: $table.definition,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get alive =>
      $composableBuilder(column: $table.alive, builder: (column) => column);
}

class $$SavedViewsTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $SavedViewsTable,
          ViewRow,
          $$SavedViewsTableFilterComposer,
          $$SavedViewsTableOrderingComposer,
          $$SavedViewsTableAnnotationComposer,
          $$SavedViewsTableCreateCompanionBuilder,
          $$SavedViewsTableUpdateCompanionBuilder,
          (
            ViewRow,
            BaseReferences<_$KabinettDatabase, $SavedViewsTable, ViewRow>,
          ),
          ViewRow,
          PrefetchHooks Function()
        > {
  $$SavedViewsTableTableManager(_$KabinettDatabase db, $SavedViewsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SavedViewsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SavedViewsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SavedViewsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> collectionId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> definition = const Value.absent(),
                Value<bool> alive = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavedViewsCompanion(
                id: id,
                collectionId: collectionId,
                name: name,
                definition: definition,
                alive: alive,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String collectionId,
                required String name,
                required String definition,
                required bool alive,
                Value<int> rowid = const Value.absent(),
              }) => SavedViewsCompanion.insert(
                id: id,
                collectionId: collectionId,
                name: name,
                definition: definition,
                alive: alive,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SavedViewsTable, ViewRow>(table),
                  BaseReferences<_$KabinettDatabase, $SavedViewsTable, ViewRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SavedViewsTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $SavedViewsTable,
      ViewRow,
      $$SavedViewsTableFilterComposer,
      $$SavedViewsTableOrderingComposer,
      $$SavedViewsTableAnnotationComposer,
      $$SavedViewsTableCreateCompanionBuilder,
      $$SavedViewsTableUpdateCompanionBuilder,
      (ViewRow, BaseReferences<_$KabinettDatabase, $SavedViewsTable, ViewRow>),
      ViewRow,
      PrefetchHooks Function()
    >;
typedef $$DevicesTableCreateCompanionBuilder = DevicesCompanion Function({
  required String id,
  required String name,
  required bool removed,
  Value<int> rowid,
});
typedef $$DevicesTableUpdateCompanionBuilder = DevicesCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<bool> removed,
  Value<int> rowid,
});

class $$DevicesTableFilterComposer
    extends Composer<_$KabinettDatabase, $DevicesTable> {
  $$DevicesTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get removed => $composableBuilder(
    column: $table.removed,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DevicesTableOrderingComposer
    extends Composer<_$KabinettDatabase, $DevicesTable> {
  $$DevicesTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get removed => $composableBuilder(
    column: $table.removed,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DevicesTableAnnotationComposer
    extends Composer<_$KabinettDatabase, $DevicesTable> {
  $$DevicesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<bool> get removed =>
      $composableBuilder(column: $table.removed, builder: (column) => column);
}

class $$DevicesTableTableManager
    extends
        RootTableManager<
          _$KabinettDatabase,
          $DevicesTable,
          DeviceRow,
          $$DevicesTableFilterComposer,
          $$DevicesTableOrderingComposer,
          $$DevicesTableAnnotationComposer,
          $$DevicesTableCreateCompanionBuilder,
          $$DevicesTableUpdateCompanionBuilder,
          (
            DeviceRow,
            BaseReferences<_$KabinettDatabase, $DevicesTable, DeviceRow>,
          ),
          DeviceRow,
          PrefetchHooks Function()
        > {
  $$DevicesTableTableManager(_$KabinettDatabase db, $DevicesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DevicesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DevicesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DevicesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<bool> removed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DevicesCompanion(
                id: id,
                name: name,
                removed: removed,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required bool removed,
                Value<int> rowid = const Value.absent(),
              }) => DevicesCompanion.insert(
                id: id,
                name: name,
                removed: removed,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DevicesTable, DeviceRow>(table),
                  BaseReferences<_$KabinettDatabase, $DevicesTable, DeviceRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DevicesTableProcessedTableManager =
    ProcessedTableManager<
      _$KabinettDatabase,
      $DevicesTable,
      DeviceRow,
      $$DevicesTableFilterComposer,
      $$DevicesTableOrderingComposer,
      $$DevicesTableAnnotationComposer,
      $$DevicesTableCreateCompanionBuilder,
      $$DevicesTableUpdateCompanionBuilder,
      (DeviceRow, BaseReferences<_$KabinettDatabase, $DevicesTable, DeviceRow>),
      DeviceRow,
      PrefetchHooks Function()
    >;

class $KabinettDatabaseManager {
  final _$KabinettDatabase _db;
  $KabinettDatabaseManager(this._db);
  $$RecordsTableTableManager get records =>
      $$RecordsTableTableManager(_db, _db.records);
  $$RegistersTableTableManager get registers =>
      $$RegistersTableTableManager(_db, _db.registers);
  $$PurgesTableTableManager get purges =>
      $$PurgesTableTableManager(_db, _db.purges);
  $$ChangesTableTableManager get changes =>
      $$ChangesTableTableManager(_db, _db.changes);
  $$NoticesTableTableManager get notices =>
      $$NoticesTableTableManager(_db, _db.notices);
  $$MetaTableTableManager get meta => $$MetaTableTableManager(_db, _db.meta);
  $$PeersTableTableManager get peers =>
      $$PeersTableTableManager(_db, _db.peers);
  $$TypesTableTableManager get types =>
      $$TypesTableTableManager(_db, _db.types);
  $$CollectionsTableTableManager get collections =>
      $$CollectionsTableTableManager(_db, _db.collections);
  $$ThingsTableTableManager get things =>
      $$ThingsTableTableManager(_db, _db.things);
  $$CopiesTableTableManager get copies =>
      $$CopiesTableTableManager(_db, _db.copies);
  $$SetsTableTableManager get sets => $$SetsTableTableManager(_db, _db.sets);
  $$SetEntriesTableTableManager get setEntries =>
      $$SetEntriesTableTableManager(_db, _db.setEntries);
  $$LocationsTableTableManager get locations =>
      $$LocationsTableTableManager(_db, _db.locations);
  $$LoansTableTableManager get loans =>
      $$LoansTableTableManager(_db, _db.loans);
  $$CopyValuesTableTableManager get copyValues =>
      $$CopyValuesTableTableManager(_db, _db.copyValues);
  $$PhotosTableTableManager get photos =>
      $$PhotosTableTableManager(_db, _db.photos);
  $$TagsTableTableManager get tags => $$TagsTableTableManager(_db, _db.tags);
  $$ThingTagsTableTableManager get thingTags =>
      $$ThingTagsTableTableManager(_db, _db.thingTags);
  $$SavedViewsTableTableManager get savedViews =>
      $$SavedViewsTableTableManager(_db, _db.savedViews);
  $$DevicesTableTableManager get devices =>
      $$DevicesTableTableManager(_db, _db.devices);
}
