import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:kabinett_core/kabinett_core.dart';

/// One collection on the home screen.
typedef CollectionCard = ({
  CollectionRow row,
  TypeDef type,
  int things,
  int copies,
  int wanted,
  String? cover,
  int owned,
  int total,
});

/// One loan with the item that it is about.
typedef LoanCard = ({LoanRow loan, String thingId, String title});

/// One copy and what belongs to it.
typedef CopyCard = ({
  CopyRow row,
  Map<String, Object?> values,
  List<ValueRow> history,
  LoanRow? loan,
  List<PhotoRow> photos,
});

/// All that the screen of one item shows.
class ThingDetails {
  ThingDetails({
    required this.row,
    required this.values,
    required this.type,
    required this.collection,
    required this.copies,
    required this.photos,
    required this.tags,
    required this.locations,
  });

  final ThingRow row;
  final Map<String, Object?> values;
  final TypeDef type;
  final CollectionRow collection;
  final List<CopyCard> copies;
  final List<PhotoRow> photos;
  final List<TagRow> tags;
  final Map<String, LocationRow> locations;

  Map<String, Object?> get shown => type.calculate(values);
}

Map<String, Object?> readValues(String text) =>
    jsonDecode(text) as Map<String, Object?>;

/// The questions that the screens ask the database.
extension ScreenQueries on Library {
  /// Calls [read] at the start and after each change of one of [tables].
  ///
  /// Changes during a read give one more read, and not one for each change.
  Stream<T> _watch<T>(
    Iterable<TableInfo<Table, dynamic>> tables,
    Future<T> Function() read,
  ) {
    late final StreamController<T> out;
    StreamSubscription<void>? updates;
    var busy = false;
    var again = false;
    Future<void> run() async {
      again = true;
      if (busy) return;
      busy = true;
      while (again && !out.isClosed) {
        again = false;
        try {
          final value = await read();
          if (!out.isClosed) out.add(value);
        } on Object catch (error, trace) {
          if (!out.isClosed) out.addError(error, trace);
        }
      }
      busy = false;
    }

    return (out = StreamController<T>(
      onListen: () {
        updates = db
            .tableUpdates(TableUpdateQuery.onAllTables(tables))
            .listen((_) => unawaited(run()));
        unawaited(run());
      },
      onCancel: () async {
        await updates?.cancel();
        unawaited(out.close());
      },
    )).stream;
  }

  Stream<List<CollectionCard>> watchCollections() => _watch({
    db.collections, db.types, db.things, db.copies, db.photos, //
    db.setEntries, db.sets,
  }, collectionCards);

  Future<List<CollectionCard>> collectionCards() async {
    final rows = await db
        .customSelect(
          'SELECT k.*, '
          '(SELECT count(*) FROM things t WHERE t.collection_id = k.id '
          'AND t.alive) AS things, '
          '(SELECT count(*) FROM copies c JOIN things t ON t.id = c.thing_id '
          'WHERE t.collection_id = k.id AND t.alive AND c.alive) AS copies, '
          '(SELECT count(*) FROM things t WHERE t.collection_id = k.id '
          'AND t.alive AND t.wanted) AS wanted, '
          '(SELECT p.hash FROM photos p JOIN things t ON t.id = p.owner_id '
          'WHERE p.alive AND t.alive AND t.collection_id = k.id '
          'ORDER BY t.updated_at DESC, p.position LIMIT 1) AS cover, '
          '(SELECT count(*) FROM set_entries e JOIN sets s ON s.id = e.set_id '
          'WHERE s.collection_id = k.id AND s.alive AND e.alive) AS total, '
          '(SELECT count(*) FROM set_entries e JOIN sets s ON s.id = e.set_id '
          'WHERE s.collection_id = k.id AND s.alive AND e.alive AND EXISTS('
          'SELECT 1 FROM copies c JOIN things t ON t.id = c.thing_id '
          'WHERE t.id = e.thing_id AND t.alive AND c.alive)) AS owned '
          'FROM collections k WHERE k.alive ORDER BY k.position, k.id',
        )
        .get();
    final types = await _types();
    return [
      for (final row in rows)
        if (types[row.read<String>('type_id')] case final TypeDef type)
          (
            row: db.collections.map(row.data),
            type: type,
            things: row.read('things'),
            copies: row.read('copies'),
            wanted: row.read('wanted'),
            cover: row.readNullable('cover'),
            owned: row.read('owned'),
            total: row.read('total'),
          ),
    ];
  }

  Future<Map<String, TypeDef>> _types() async => {
    for (final row in await db.select(db.types).get())
      row.id: readStoredType(row.definition),
  };

  /// The types in the library. A type stays when no collection uses it.
  Stream<List<TypeDef>> watchTypes() => _watch({db.types}, () async {
    final rows = await (db.select(db.types)..where((t) => t.alive)).get();
    return [for (final row in rows) readStoredType(row.definition)]
      ..sort((a, b) => foldText(a.name).compareTo(foldText(b.name)));
  });

  Stream<(CollectionRow, TypeDef)?> watchCollection(String id) =>
      _watch({db.collections, db.types}, () async {
        final row = await (db.select(
          db.collections,
        )..where((c) => c.id.equals(id) & c.alive)).getSingleOrNull();
        if (row == null) return null;
        final type = await this.type(row.typeId);
        return type == null ? null : (row, type);
      });

  Stream<ThingDetails?> watchThing(String id) => _watch({
    db.things, db.copies, db.photos, db.copyValues, db.loans, db.tags, //
    db.thingTags, db.locations, db.types, db.collections,
  }, () => details(id));

  Future<ThingDetails?> details(String id) async {
    final row = await thing(id);
    if (row == null) return null;
    final collection = await (db.select(
      db.collections,
    )..where((c) => c.id.equals(row.collectionId))).getSingleOrNull();
    final type = await typeOfCollection(row.collectionId);
    if (collection == null || type == null) return null;
    final copies = await copiesOf(id);
    final ids = [id, for (final copy in copies) copy.id];
    final photos =
        await (db.select(db.photos)
              ..where((p) => p.ownerId.isIn(ids) & p.alive)
              ..orderBy([
                (p) => OrderingTerm(expression: p.position),
                (p) => OrderingTerm(expression: p.id),
              ]))
            .get();
    final values =
        await (db.select(db.copyValues)
              ..where((v) => v.copyId.isIn(ids) & v.alive)
              ..orderBy([
                (v) => OrderingTerm(expression: v.date),
                (v) => OrderingTerm(expression: v.id),
              ]))
            .get();
    final loans =
        await (db.select(db.loans)..where(
              (l) => l.copyId.isIn(ids) & l.alive & l.dateReturned.isNull(),
            ))
            .get();
    final tags = await db
        .customSelect(
          'SELECT g.* FROM tags g JOIN thing_tags x ON x.tag_id = g.id '
          'WHERE x.thing_id = ? AND g.alive ORDER BY g.name COLLATE NOCASE',
          variables: [Variable(id)],
        )
        .get();
    return ThingDetails(
      row: row,
      values: readValues(row.fieldValues),
      type: type,
      collection: collection,
      photos: [
        for (final photo in photos)
          if (photo.ownerId == id) photo,
      ],
      copies: [
        for (final copy in copies)
          (
            row: copy,
            values: readValues(copy.fieldValues),
            history: [
              for (final value in values)
                if (value.copyId == copy.id) value,
            ],
            loan: loans.where((l) => l.copyId == copy.id).firstOrNull,
            photos: [
              for (final photo in photos)
                if (photo.ownerId == copy.id) photo,
            ],
          ),
      ],
      tags: [for (final tag in tags) db.tags.map(tag.data)],
      locations: await locations(),
    );
  }

  Future<Map<String, LocationRow>> locations() async => {
    for (final row in await (db.select(
      db.locations,
    )..where((l) => l.alive)).get())
      row.id: row,
  };

  /// The locations with the number of copies that are directly in each one.
  Stream<(Map<String, LocationRow>, Map<String, int>)> watchLocations() =>
      _watch({db.locations, db.copies, db.things}, () async {
        final counts = await db
            .customSelect(
              'SELECT c.location_id AS id, count(*) AS n FROM copies c '
              'JOIN things t ON t.id = c.thing_id AND t.alive '
              'WHERE c.alive AND c.location_id IS NOT NULL GROUP BY 1',
            )
            .get();
        return (
          await locations(),
          {
            for (final row in counts)
              row.read<String>('id'): row.read<int>('n'),
          },
        );
      });

  Stream<List<TagRow>> watchTags() =>
      (db.select(db.tags)
            ..where((t) => t.alive)
            ..orderBy([(t) => OrderingTerm(expression: t.name.lower())]))
          .watch();

  Stream<List<LoanCard>> watchLoans({required bool open}) => db
      .customSelect(
        'SELECT l.*, t.id AS thing, t.title AS title FROM loans l '
        'JOIN copies c ON c.id = l.copy_id AND c.alive '
        'JOIN things t ON t.id = c.thing_id AND t.alive WHERE l.alive '
        'AND l.date_returned IS ${open ? '' : 'NOT '}NULL '
        'ORDER BY ${open ? "coalesce(l.date_due, '9999')" : 'l.date_returned DESC'}, '
        'l.id LIMIT 1000',
        readsFrom: {db.loans, db.copies, db.things},
      )
      .watch()
      .map(
        (rows) => [
          for (final row in rows)
            (
              loan: db.loans.map(row.data),
              thingId: row.read<String>('thing'),
              title: row.read<String>('title'),
            ),
        ],
      );

  /// The names that the user lent something to before.
  Future<List<String>> borrowers() async => [
    for (final row
        in await db
            .customSelect(
              'SELECT DISTINCT borrower FROM loans WHERE alive '
              'ORDER BY borrower COLLATE NOCASE LIMIT 200',
            )
            .get())
      row.read<String>('borrower'),
  ];

  Stream<List<SetRow>> watchSets(String collectionId) =>
      (db.select(db.sets)
            ..where((s) => s.collectionId.equals(collectionId) & s.alive)
            ..orderBy([(s) => OrderingTerm(expression: s.name.lower())]))
          .watch();

  Stream<SetRow?> watchSet(String id) => (db.select(
    db.sets,
  )..where((s) => s.id.equals(id) & s.alive)).watchSingleOrNull();

  Stream<List<ViewRow>> watchViews(String collectionId) =>
      (db.select(db.savedViews)
            ..where((v) => v.collectionId.equals(collectionId) & v.alive)
            ..orderBy([(v) => OrderingTerm(expression: v.name.lower())]))
          .watch();

  /// The first photo of each thing in a set.
  Stream<Map<String, String>> watchSetCovers(String setId) => db
      .customSelect(
        'SELECT e.thing_id AS id, p.hash AS hash FROM set_entries e '
        'JOIN photos p ON p.owner_id = e.thing_id AND p.alive '
        'WHERE e.set_id = ? AND e.alive ORDER BY p.position DESC',
        variables: [Variable(setId)],
        readsFrom: {db.setEntries, db.photos},
      )
      .watch()
      .map(
        (rows) => {
          for (final row in rows)
            row.read<String>('id'): row.read<String>('hash'),
        },
      );

  /// The changes of a thing, its copies, and what belongs to them.
  Stream<List<ChangeRow>> watchHistory(String thingId, {int limit = 200}) => db
      .customSelect(
        'WITH RECURSIVE family(id) AS (SELECT ? UNION '
        'SELECT r.id FROM records r JOIN family f ON r.owner = f.id) '
        'SELECT h.* FROM changes h JOIN family f ON f.id = h.record_id '
        'ORDER BY h.stamp DESC, h.id DESC LIMIT ?',
        variables: [Variable(thingId), Variable(limit)],
        readsFrom: {db.changes, db.records},
      )
      .watch()
      .map((rows) => [for (final row in rows) db.changes.map(row.data)]);

  /// The newest items of all collections.
  Stream<List<ThingSummary>> watchRecent({String? collectionId}) => db
      .queryThings(
        ThingQuery(
          collectionId: collectionId,
          sort: sortByAdded,
          descending: true,
          limit: 12,
        ),
      )
      .watch();

  Stream<List<ThingSummary>> watchBarcode(String code) => _watch({
    db.things, db.copies, db.photos, db.loans, db.collections, //
  }, () => withBarcode(code));

  /// The things in all collections that have this barcode.
  Future<List<ThingSummary>> withBarcode(String code) async {
    final found = <ThingSummary>[];
    for (final key in const ['barcode', 'isbn']) {
      found.addAll(
        await db
            .queryThings(
              ThingQuery(filters: [FieldFilter(key, FilterOp.equals, code)]),
            )
            .get(),
      );
    }
    return found;
  }

  Stream<List<NoticeRow>> watchNotices() =>
      (db.select(db.notices)
            ..orderBy([
              (n) => OrderingTerm(expression: n.id, mode: OrderingMode.desc),
            ])
            ..limit(50))
          .watch();

  Future<void> clearNotices() => db.delete(db.notices).go();

  /// The values that a text field had before, for suggestions.
  Future<List<String>> suggestions(
    String collectionId,
    String key,
    String typed, {
    bool onCopy = false,
  }) async {
    if (!isFieldKey(key)) return const [];
    final from = onCopy
        ? 'copies c JOIN things t ON t.id = c.thing_id AND t.alive'
        : 'things c';
    final rows = await db
        .customSelect(
          "SELECT json_extract(c.field_values, '\$.$key') AS v, count(*) AS n "
          'FROM $from WHERE c.alive AND '
          '${onCopy ? 't' : 'c'}.collection_id = ? AND v LIKE ? '
          "ESCAPE '\\' GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 8",
          variables: [
            Variable(collectionId),
            Variable(
              '${typed.replaceAllMapped(RegExp(r'[%_\\]'), (m) => '\\${m[0]}')}%',
            ),
          ],
        )
        .get();
    return [for (final row in rows) '${row.data['v']}'];
  }

  /// The number of records in the database, for the storage page.
  Future<(int things, int copies, int photos)> counts() async {
    final row = await db
        .customSelect(
          'SELECT (SELECT count(*) FROM things WHERE alive) AS a, '
          '(SELECT count(*) FROM copies WHERE alive) AS b, '
          '(SELECT count(DISTINCT hash) FROM photos WHERE alive) AS c',
        )
        .getSingle();
    return (row.read<int>('a'), row.read<int>('b'), row.read<int>('c'));
  }
}
