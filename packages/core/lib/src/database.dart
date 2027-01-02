import 'dart:io';

import 'package:drift/drift.dart';
// The app runs the database in an isolate, and its faults come in this type.
// ignore: experimental_member_use
import 'package:drift/remote.dart' show DriftRemoteException;
import 'package:sqlite3/common.dart';

import 'money.dart';
import 'text.dart';

part 'database.g.dart';

/// The kind of a record. The names go into files and into the sync, so do not
/// change them.
enum RecordKind {
  type,
  collection,
  thing,
  copy,
  set,
  entry,
  location,
  loan,
  value,
  photo,
  tag,
  view,
  device;

  static RecordKind? of(String name) =>
      values.where((kind) => kind.name == name).firstOrNull;
}

// ---------------------------------------------------------------------------
// The registers hold the truth. All other tables come from them.
// ---------------------------------------------------------------------------

/// One row for each record.
@TableIndex(name: 'records_owner', columns: {#owner})
@DataClassName('RecordRow')
class Records extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get owner => text().nullable()();
  BoolColumn get alive => boolean()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  bool get withoutRowId => true;
}

/// The newest value of each field of each record, with its stamp.
@TableIndex(name: 'registers_seq', columns: {#seq})
@DataClassName('RegisterRow')
class Registers extends Table {
  TextColumn get recordId => text()();
  TextColumn get field => text()();
  TextColumn get value => text()();
  TextColumn get stamp => text()();

  /// The order in which this device learned the value. The sync sends each row
  /// after a number that the other device already has.
  IntColumn get seq => integer()();

  /// The linked device that sent the value. Null means this device.
  TextColumn get origin => text().nullable()();

  @override
  Set<Column> get primaryKey => {recordId, field};

  @override
  bool get withoutRowId => true;
}

/// The deletion markers of erased records.
@TableIndex(name: 'purges_seq', columns: {#seq})
@DataClassName('PurgeRow')
class Purges extends Table {
  TextColumn get id => text()();
  TextColumn get stamp => text()();
  IntColumn get seq => integer()();
  TextColumn get origin => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  bool get withoutRowId => true;
}

/// The history of each edit.
@TableIndex(
  name: 'changes_once',
  columns: {#recordId, #field, #stamp},
  unique: true,
)
@DataClassName('ChangeRow')
class Changes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get recordId => text()();
  TextColumn get kind => text()();

  /// The name of the field. A star means that the change made the record.
  TextColumn get field => text()();
  TextColumn get oldValue => text().nullable()();
  TextColumn get newValue => text().nullable()();
  TextColumn get stamp => text()();

  /// True if a later change from a different device won.
  BoolColumn get lost => boolean().withDefault(const Constant(false))();
}

/// Things that the merge must tell the user.
@DataClassName('NoticeRow')
class Notices extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get kind => text()();
  TextColumn get recordId => text().nullable()();
  TextColumn get detail => text()();
  IntColumn get at => integer()();
}

/// Small facts about this database, for example the id of the device.
@DataClassName('MetaRow')
class Meta extends Table {
  TextColumn get name => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {name};
}

/// The devices that this device linked. This table does not sync.
@DataClassName('PeerRow')
class Peers extends Table {
  TextColumn get device => text()();
  TextColumn get name => text()();
  TextColumn get publicKey => text()();

  /// The id of the database that the other device had at the last sync.
  TextColumn get database => text().nullable()();

  /// The last row that this device received from the other device.
  IntColumn get received => integer().withDefault(const Constant(0))();
  IntColumn get lastSync => integer().nullable()();
  TextColumn get address => text().nullable()();

  @override
  Set<Column> get primaryKey => {device};
}

// ---------------------------------------------------------------------------
// The tables that the screens read.
// ---------------------------------------------------------------------------

@DataClassName('TypeRow')
class Types extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get definition => text()();
  BoolColumn get alive => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'collections_type', columns: {#typeId})
@DataClassName('CollectionRow')
class Collections extends Table {
  TextColumn get id => text()();
  TextColumn get typeId => text()();
  TextColumn get name => text()();
  IntColumn get color => integer().nullable()();
  RealColumn get position => real()();
  BoolColumn get alive => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'things_collection', columns: {#collectionId, #alive})
@TableIndex(name: 'things_identity', columns: {#collectionId, #identityKey})
@DataClassName('ThingRow')
class Things extends Table {
  TextColumn get id => text()();
  TextColumn get collectionId => text()();
  TextColumn get title => text()();

  /// The title without case and accents, for the sort order.
  TextColumn get sortTitle => text()();

  /// The field values and the calculated values as a JSON object.
  TextColumn get fieldValues => text()();
  BoolColumn get wanted => boolean()();
  TextColumn get identityKey => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  BoolColumn get alive => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'copies_thing', columns: {#thingId, #alive})
@TableIndex(name: 'copies_location', columns: {#locationId})
@DataClassName('CopyRow')
class Copies extends Table {
  TextColumn get id => text()();
  TextColumn get thingId => text()();
  TextColumn get condition => text().nullable()();
  IntColumn get paidMinor => integer().nullable()();
  TextColumn get paidCurrency => text().nullable()();
  TextColumn get acquired => text().nullable()();
  TextColumn get locationId => text().nullable()();
  TextColumn get notes => text()();
  TextColumn get fieldValues => text()();
  IntColumn get createdAt => integer()();
  BoolColumn get alive => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'sets_collection', columns: {#collectionId})
@DataClassName('SetRow')
class Sets extends Table {
  TextColumn get id => text()();
  TextColumn get collectionId => text()();
  TextColumn get name => text()();
  TextColumn get checklistId => text().nullable()();
  IntColumn get checklistVersion => integer().nullable()();
  TextColumn get author => text()();

  /// The lookup source of the entries, if there is one.
  TextColumn get source => text().nullable()();
  IntColumn get createdAt => integer()();
  BoolColumn get alive => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'entries_set', columns: {#setId, #position})
@TableIndex(name: 'entries_thing', columns: {#thingId})
@DataClassName('EntryRow')
class SetEntries extends Table {
  TextColumn get id => text()();
  TextColumn get setId => text()();
  TextColumn get checklistEntryId => text().nullable()();
  TextColumn get label => text()();
  TextColumn get number => text().nullable()();
  TextColumn get variant => text().nullable()();
  TextColumn get fieldValues => text()();
  TextColumn get thingId => text().nullable()();
  RealColumn get position => real()();
  BoolColumn get alive => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('LocationRow')
class Locations extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// The parent after the app breaks each loop.
  TextColumn get parentId => text().nullable()();

  /// True if the app put this location at the top level to break a loop.
  BoolColumn get freed => boolean()();
  BoolColumn get alive => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'loans_copy', columns: {#copyId})
@DataClassName('LoanRow')
class Loans extends Table {
  TextColumn get id => text()();
  TextColumn get copyId => text()();
  TextColumn get borrower => text()();
  TextColumn get dateOut => text()();
  TextColumn get dateDue => text().nullable()();
  TextColumn get dateReturned => text().nullable()();
  BoolColumn get alive => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'values_copy', columns: {#copyId, #date})
@DataClassName('ValueRow')
class CopyValues extends Table {
  TextColumn get id => text()();
  TextColumn get copyId => text()();
  IntColumn get minor => integer()();
  TextColumn get currency => text()();
  TextColumn get date => text()();
  TextColumn get source => text()();
  BoolColumn get alive => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'photos_owner', columns: {#ownerId, #position})
@TableIndex(name: 'photos_hash', columns: {#hash})
@DataClassName('PhotoRow')
class Photos extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text()();
  TextColumn get hash => text()();
  RealColumn get position => real()();
  BoolColumn get alive => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TagRow')
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  BoolColumn get alive => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'thing_tags_tag', columns: {#tagId})
@DataClassName('ThingTagRow')
class ThingTags extends Table {
  TextColumn get thingId => text()();
  TextColumn get tagId => text()();

  @override
  Set<Column> get primaryKey => {thingId, tagId};
}

@DataClassName('ViewRow')
class SavedViews extends Table {
  TextColumn get id => text()();
  TextColumn get collectionId => text()();
  TextColumn get name => text()();
  TextColumn get definition => text()();
  BoolColumn get alive => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

/// What all linked devices know about a device. A removal goes to each one.
@DataClassName('DeviceRow')
class Devices extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  BoolColumn get removed => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A newer version of the app wrote this database.
class NewerDatabaseException implements Exception {
  const NewerDatabaseException(this.version);
  final int version;

  @override
  String toString() => 'The data needs a newer version of the app';
}

/// A fault of the database that the user can correct.
enum DatabaseFault {
  full,
  noWrite,
  damaged;

  /// Gives null for a different fault.
  static DatabaseFault? of(Object error) => switch (error) {
    DriftRemoteException(:final remoteCause) => of(remoteCause),
    CouldNotRollBackException(:final cause) => of(cause),
    SqliteException(:final resultCode) => switch (resultCode) {
      SqlError.SQLITE_FULL => full,
      SqlError.SQLITE_PERM ||
      SqlError.SQLITE_READONLY ||
      SqlError.SQLITE_CANTOPEN => noWrite,
      SqlError.SQLITE_CORRUPT || SqlError.SQLITE_NOTADB => damaged,
      _ => null,
    },
    // A photo and a backup need space too. Windows has its own number.
    FileSystemException(osError: OSError(:final errorCode))
        when errorCode == (Platform.isWindows ? 112 : 28) =>
      full,
    _ => null,
  };
}

@DriftDatabase(
  tables: [
    Records, Registers, Purges, Changes, Notices, Meta, Peers, //
    Types, Collections, Things, Copies, Sets, SetEntries, Locations, Loans,
    CopyValues, Photos, Tags, ThingTags, SavedViews, Devices,
  ],
)
class KabinettDatabase extends _$KabinettDatabase {
  KabinettDatabase(super.executor);

  static const currentSchema = 2;

  @override
  int get schemaVersion => currentSchema;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await createSearch();
    },
    onUpgrade: (m, from, to) async {
      if (from > to) throw NewerDatabaseException(from);
      if (from < 2) await _rebuildSearch();
    },
    beforeOpen: (details) async {
      final before = details.versionBefore;
      if (before != null && before > currentSchema) {
        throw NewerDatabaseException(before);
      }
      // An erased item must not stay in the free pages of the file.
      await customStatement('PRAGMA secure_delete = ON');
    },
  );

  /// Writes the text of each item into the index again, in its new form.
  ///
  /// If the app stops in the middle, the old index stays, and the next start
  /// does this again.
  Future<void> _rebuildSearch() async {
    // The old index must not stay in the free pages of the file.
    await customStatement('PRAGMA secure_delete = ON');
    await transaction(() async {
      await customStatement('ALTER TABLE thing_search RENAME TO old_search');
      await createSearch();
      var last = 0;
      while (true) {
        final rows = await customSelect(
          'SELECT rowid AS at, id, body FROM old_search WHERE rowid > ? '
          'ORDER BY rowid LIMIT 1000',
          variables: [Variable(last)],
        ).get();
        if (rows.isEmpty) break;
        last = rows.last.read('at');
        await batch((batch) {
          for (final row in rows) {
            batch.customStatement(
              'INSERT INTO thing_search(id, body) VALUES (?, ?)',
              [row.read<String>('id'), indexText(row.read('body'))],
            );
          }
        });
      }
      await customStatement('DROP TABLE old_search');
    });
  }

  Future<void> createSearch() async {
    await customStatement(
      'CREATE VIRTUAL TABLE thing_search USING fts5('
      'id UNINDEXED, body, tokenize = "unicode61 remove_diacritics 2", '
      'prefix = "2 3")',
    );
    await customStatement(
      "INSERT INTO thing_search(thing_search, rank) VALUES('secure-delete', 1)",
    );
  }
}

extension PaidMoney on CopyRow {
  /// What the user paid, or null if the user did not give it.
  Money? get paid =>
      paidMinor == null ? null : Money(paidMinor!, paidCurrency!);
}

extension ValueMoney on ValueRow {
  Money get money => Money(minor, currency);
}

/// The row of one linked device.
extension PeerRows on KabinettDatabase {
  Future<PeerRow?> peer(String device) =>
      (select(peers)..where((p) => p.device.equals(device))).getSingleOrNull();

  Future<void> updatePeer(String device, PeersCompanion values) =>
      (update(peers)..where((p) => p.device.equals(device))).write(values);
}
