import 'dart:async';
import 'dart:typed_data';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../platform/files.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/camera.dart';
import '../widgets/fields.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'add_screen.dart';
import 'bulk_edit.dart';
import 'export_screen.dart';
import 'history_screen.dart';
import 'import_screen.dart';
import 'loans_screen.dart';

/// One item: photos, facts, and copies. The user edits each part in place.
class ThingScreen extends StatelessWidget {
  const ThingScreen({super.key, required this.id, this.onClose});
  final String id;

  /// Closes the panel next to a list.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Live(
    stream: () => context.library.watchThing(id),
    waiting: const Scaffold(),
    builder: (context, details) => details == null
        ? Scaffold(
            appBar: AppBar(leading: _close(context)),
            body: Empty(
              icon: Icons.delete_outline,
              title: context.t.itemGone,
              text: context.t.itemGoneHelp,
            ),
          )
        : _Thing(details, close: _close(context), onClose: onClose),
  );

  Widget? _close(BuildContext context) => onClose == null
      ? null
      : IconButton(
          tooltip: context.t.close,
          icon: const Icon(Icons.close),
          onPressed: onClose,
        );
}

class _Thing extends StatelessWidget {
  const _Thing(this.details, {this.close, this.onClose});
  final ThingDetails details;
  final Widget? close;
  final VoidCallback? onClose;

  String get _id => details.row.id;

  Future<void> _addPhotos(BuildContext context) async {
    final photos = await askPhotos(context);
    if (!context.mounted || photos.isEmpty) return;
    await savePhotos(context, _id, RecordKind.thing, photos);
  }

  Future<void> _dropped(BuildContext context, DropDoneDetails drop) async {
    final photos = [
      for (final file in drop.files)
        if (!canImport(file.path)) await file.readAsBytes(),
    ];
    if (photos.isEmpty || !context.mounted) return;
    await savePhotos(context, _id, RecordKind.thing, photos);
  }

  Future<void> _menu(BuildContext context) async {
    final t = context.t;
    final app = context.app;
    final action = await choose<Future<void> Function()>(
      context,
      title: details.row.title,
      choices: [
        Choice(
          () => goOver<void>(
            context,
            AddScreen(collectionId: details.collection.id, edit: details),
          ),
          t.editAll,
          icon: Icons.edit_outlined,
        ),
        Choice(
          () => goOver<void>(
            context,
            AddScreen(
              collectionId: details.collection.id,
              like: carriedValues(details.type, details.values),
              onOpen: (id) => openThing(context, id),
            ),
          ),
          t.addLikeThis,
          icon: Icons.copy_all_outlined,
        ),
        Choice(
          () => app.library.editThing(_id, {}, wanted: !details.row.wanted),
          details.row.wanted ? t.leaveWishlist : t.putOnWishlist,
          icon: Icons.favorite_outline,
        ),
        Choice(
          () => go<void>(context, HistoryScreen(thing: details)),
          t.history,
          icon: Icons.history,
        ),
        Choice(
          () => exportThings(
            context,
            title: details.row.title,
            collectionId: details.collection.id,
            ids: [_id],
          ),
          t.export,
          icon: Icons.ios_share,
        ),
        Choice(() => _delete(context), t.delete, icon: Icons.delete_outline),
      ],
    );
    if (action != null && context.mounted) await tryTo(context, action);
  }

  Future<void> _delete(BuildContext context) async {
    final t = context.t;
    Future<void> delete(BuildContext context) =>
        _putInTrash(context, RecordKind.thing, _id, t.movedToTrash);

    final onClose = this.onClose;
    if (onClose == null) return leaveAnd(context, delete);
    final below = Navigator.of(context).context;
    onClose();
    await tryTo(below, () => delete(below));
  }

  Future<void> _editField(BuildContext context, FieldDef field) async {
    if (field.isCalculated) return;
    final value = details.values[field.key];
    final library = context.library;
    final result = await askField(
      context,
      field,
      value: value,
      collectionId: details.collection.id,
      mayBeEmpty: !field.required && field.key != details.type.title,
    );
    if (result == null || !context.mounted) return;
    await tryTo(context, () => library.editThing(_id, {field.key: result.$1}));
  }

  Future<void> _addTag(BuildContext context) async {
    final library = context.library;
    final tags = await library.watchTags().first;
    if (!context.mounted) return;
    final have = {for (final tag in details.tags) tag.id};
    final name = await askText(
      context,
      title: context.t.addTag,
      label: context.t.tag,
      yes: context.t.add,
      suggestions: [
        for (final tag in tags)
          if (!have.contains(tag.id)) tag.name,
      ],
    );
    if (name == null || !context.mounted) return;
    await tryTo(
      context,
      () async => library.setTag([_id], await library.tag(name), true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final type = details.type;
    final values = details.shown;
    final filled = [
      for (final field in type.visibleThingFields)
        if (field.key != type.title && _has(values[field.key])) field,
    ];
    final empty = [
      for (final field in type.visibleThingFields)
        if (field.key != type.title &&
            !_has(values[field.key]) &&
            !field.isCalculated)
          field,
    ];
    final body = PageBody(
      width: 640,
      children: [
        _Photos(details, onAdd: () => _addPhotos(context)),
        const SizedBox(height: 16),
        InkWell(
          onTap: () => _editField(context, type.thingField(type.title)!),
          child: Semantics(
            header: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  details.row.title.isEmpty ? t.noTitle : details.row.title,
                  style: context.letters.headlineMedium,
                ),
              ),
            ),
          ),
        ),
        Text(
          [
            details.collection.name,
            if (details.row.wanted) t.wanted,
          ].join(' · '),
          style: context.quiet,
        ),
        const SizedBox(height: 12),
        for (final field in filled)
          FactRow(
            label: field.label,
            text: field.display(values[field.key]),
            stars: field.kind == FieldKind.rating
                ? values[field.key] as int?
                : null,
            link: field.kind == FieldKind.link
                ? Uri.tryParse('${values[field.key]}')
                : null,
            onTap: field.isCalculated ? null : () => _editField(context, field),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final tag in details.tags)
              InputChip(
                label: Text(tag.name),
                deleteButtonTooltipMessage: t.removeTag,
                onDeleted: () => tryTo(
                  context,
                  () => context.library.setTag([_id], tag.id, false),
                ),
              ),
            if (empty.isNotEmpty)
              ActionChip(
                avatar: const Icon(Icons.add, size: 18),
                label: Text(t.addDetail),
                onPressed: () async {
                  final field = await choose<FieldDef>(
                    context,
                    title: t.addDetail,
                    choices: [
                      for (final field in empty) Choice(field, field.label),
                    ],
                  );
                  if (field != null && context.mounted) {
                    await _editField(context, field);
                  }
                },
              ),
            ActionChip(
              avatar: const Icon(Icons.label_outline, size: 18),
              label: Text(t.addTag),
              onPressed: () => _addTag(context),
            ),
          ],
        ),
        Heading(
          t.copiesCount(n: details.copies.length),
          trailing: _AddCopy(details.row),
        ),
        if (details.copies.isEmpty)
          Text(
            details.row.wanted ? t.noCopyWanted : t.noCopy,
            style: context.quiet,
          ),
        for (final (i, copy) in details.copies.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _Copy(details, copy, number: i + 1),
          ),
      ],
    );
    return Scaffold(
      appBar: AppBar(
        leading: close,
        actions: [
          IconButton(
            tooltip: t.addPhoto,
            icon: const Icon(Icons.add_a_photo_outlined),
            onPressed: () => _addPhotos(context),
          ),
          IconButton(
            tooltip: t.more,
            icon: const Icon(Icons.more_vert),
            onPressed: () => _menu(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: isPhone
          ? body
          : DropTarget(
              onDragDone: (drop) => _dropped(context, drop),
              child: body,
            ),
    );
  }
}

/// Deletes one record, says so, and gives a way back.
Future<void> _putInTrash(
  BuildContext context,
  RecordKind kind,
  String id,
  String text,
) async {
  final store = context.app.store;
  final undo = context.t.undo;
  // The part of the page that shows the record goes away with it.
  final page = Navigator.of(context).context;
  await store.write([Edit.delete(kind, id)]);
  if (!page.mounted) return;
  tell(
    page,
    text,
    action: undo,
    onAction: () => store.write([Edit.restore(kind, id)]),
  );
}

/// Adds a copy, and gives a way back.
class _AddCopy extends StatefulWidget {
  const _AddCopy(this.thing);
  final ThingRow thing;

  @override
  State<_AddCopy> createState() => _AddCopyState();
}

class _AddCopyState extends State<_AddCopy> {
  bool _busy = false;

  Future<void> _add() async {
    // The second tap of a double tap is not a second copy.
    if (_busy) return;
    _busy = true;
    final t = context.t;
    final library = context.library;
    final thing = widget.thing;
    await Future.wait([
      tryTo(context, () async {
        final copy = await library.addCopy(thing.id);
        if (!mounted) return;
        tell(
          context,
          t.copyAdded,
          action: t.undo,
          onAction: () => library.store.write([
            Edit.delete(RecordKind.copy, copy),
            Edit(RecordKind.thing, thing.id, {'wanted': thing.wanted}),
          ]),
        );
      }),
      Future<void>.delayed(kDoubleTapTimeout),
    ]);
    _busy = false;
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: _add,
    icon: const Icon(Icons.add),
    label: Text(context.t.addCopy),
  );
}

bool _has(Object? value) =>
    value != null && value != '' && !(value is List && value.isEmpty);

/// The values that "add another like this" keeps.
Map<String, Object?> carriedValues(TypeDef type, Map<String, Object?> values) =>
    {
      for (final key in type.carryOver)
        if (values[key] != null) key: values[key],
    };

/// Saves photos and connects them to an item or a copy.
Future<void> savePhotos(
  BuildContext context,
  String owner,
  RecordKind kind,
  List<List<int>> photos,
) async {
  final app = context.app;
  var bad = 0;
  for (final bytes in photos) {
    try {
      final hash = await app.photos.add(Uint8List.fromList(bytes));
      await app.library.addPhoto(owner, kind, hash);
    } on Exception {
      bad++;
    }
  }
  if (bad > 0 && context.mounted) tell(context, context.t.notAPhoto(n: bad));
}

/// A label with its value, as on a card in a museum.
class FactRow extends StatelessWidget {
  const FactRow({
    super.key,
    required this.label,
    required this.text,
    this.onTap,
    this.stars,
    this.link,
  });

  final String label;
  final String text;
  final VoidCallback? onTap;
  final int? stars;
  final Uri? link;

  @override
  Widget build(BuildContext context) {
    final link = this.link;
    final value = stars == null
        ? Text(text)
        : Align(
            alignment: Alignment.centerLeft,
            child: RatingStars(value: stars!),
          );
    return InkWell(
      onTap: onTap,
      child: Semantics(
        button: onTap != null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (context.hasLargeText)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: context.quiet),
                        value,
                      ],
                    ),
                  )
                else ...[
                  Expanded(flex: 2, child: Text(label, style: context.quiet)),
                  const SizedBox(width: 12),
                  Expanded(flex: 4, child: value),
                ],
                if (link != null)
                  IconButton(
                    tooltip: context.t.openLink,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.open_in_new, size: 20),
                    onPressed: () => openLink(context, link),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Photos extends StatelessWidget {
  const _Photos(this.details, {required this.onAdd});
  final ThingDetails details;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final photos = details.photos;
    final ratio = details.type.shape.ratio;
    if (photos.isEmpty) {
      return Center(
        child: SizedBox(
          height: 180,
          child: AspectRatio(
            aspectRatio: ratio,
            child: Semantics(
              button: true,
              label: context.t.addPhoto,
              child: InkWell(
                onTap: onAdd,
                child: Slot(
                  owned: details.copies.isNotEmpty,
                  icon: Icons.add_a_photo_outlined,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return SizedBox(
      height: 300,
      child: PhotoStrip(photos, height: 300, ratio: ratio),
    );
  }
}

/// The photos of an item or a copy in one row.
class PhotoStrip extends StatelessWidget {
  const PhotoStrip(
    this.photos, {
    super.key,
    required this.height,
    required this.ratio,
  });
  final List<PhotoRow> photos;
  final double height;
  final double ratio;

  Future<void> _menu(BuildContext context, int i) async {
    final t = context.t;
    final store = context.app.store;
    final action = await choose<Future<void> Function()>(
      context,
      title: t.photoOf(n: i + 1, total: photos.length),
      choices: [
        if (i > 0)
          Choice(
            () => store.write([
              Edit(RecordKind.photo, photos[i].id, {
                'position': photos.first.position - 1,
              }),
            ]),
            t.makeCover,
            icon: Icons.star_outline,
          ),
        Choice(
          () => _putInTrash(
            context,
            RecordKind.photo,
            photos[i].id,
            t.photoInTrash,
          ),
          t.deletePhoto,
          icon: Icons.delete_outline,
        ),
      ],
    );
    if (action != null && context.mounted) await tryTo(context, action);
  }

  @override
  Widget build(BuildContext context) => ListView.separated(
    scrollDirection: Axis.horizontal,
    itemCount: photos.length,
    separatorBuilder: (_, _) => const SizedBox(width: 12),
    itemBuilder: (context, i) => AspectRatio(
      aspectRatio: ratio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: PhotoView(photos[i].hash, full: height > 200),
          ),
          Material(
            color: Colors.transparent,
            child: Semantics(
              button: true,
              label: context.t.photoOf(n: i + 1, total: photos.length),
              child: InkWell(
                onTap: () => goOver<void>(
                  context,
                  PhotoScreen(
                    hashes: [for (final photo in photos) photo.hash],
                    start: i,
                  ),
                ),
                onLongPress: () => _menu(context, i),
                onSecondaryTap: () => _menu(context, i),
              ),
            ),
          ),
          Positioned(
            right: 4,
            top: 4,
            child: IconButton(
              tooltip: context.t.photoMenu,
              style: IconButton.styleFrom(
                backgroundColor: context.colors.surface,
              ),
              iconSize: 18,
              icon: const Icon(Icons.more_horiz),
              onPressed: () => _menu(context, i),
            ),
          ),
        ],
      ),
    ),
  );
}

/// One fact of a copy. An empty text means that the user did not give it.
typedef _Fact = ({
  String label,
  String text,
  int? stars,
  Future<void> Function()? edit,
});

class _Copy extends StatelessWidget {
  const _Copy(this.details, this.copy, {required this.number});
  final ThingDetails details;
  final CopyCard copy;
  final int number;

  Future<void> _set(BuildContext context, Map<String, Object?> fields) =>
      tryTo(context, () => context.library.editCopy(copy.row.id, fields));

  Money? get _paid => copy.row.paidMinor == null
      ? null
      : Money(copy.row.paidMinor!, copy.row.paidCurrency!);

  Future<void> _addValue(BuildContext context) async {
    final library = context.library;
    final result = await showDialog<(Money, String, String)>(
      context: context,
      builder: (_) => const _ValueDialog(),
    );
    if (result == null || !context.mounted) return;
    await tryTo(
      context,
      () => library.addValue(
        copy.row.id,
        result.$1,
        date: result.$2,
        source: result.$3,
      ),
    );
  }

  Future<void> _values(BuildContext context) async {
    final t = context.t;
    final store = context.app.store;
    final gone = await choose<String>(
      context,
      title: t.valueHistory,
      text: t.valueHistoryHelp,
      choices: [
        for (final value in copy.history.reversed)
          Choice(
            value.id,
            money(Money(value.minor, value.currency)),
            detail: [
              value.date,
              if (value.source.isNotEmpty) value.source,
            ].join(' · '),
          ),
      ],
    );
    if (gone == null || !context.mounted) return;
    final yes = await confirm(context, title: t.deleteValue, yes: t.delete);
    if (!yes || !context.mounted) return;
    await tryTo(
      context,
      () => store.write([Edit.delete(RecordKind.value, gone)]),
    );
  }

  Future<void> _menu(BuildContext context) async {
    final t = context.t;
    final action = await choose<Future<void> Function()>(
      context,
      title: t.copyNumber(n: number),
      choices: [
        Choice(
          () async {
            final photos = await askPhotos(context);
            if (context.mounted && photos.isNotEmpty) {
              await savePhotos(context, copy.row.id, RecordKind.copy, photos);
            }
          },
          t.addPhoto,
          icon: Icons.add_a_photo_outlined,
        ),
        if (copy.loan == null)
          Choice(
            () => lendCopy(context, copy.row.id),
            t.lend,
            icon: Icons.handshake_outlined,
          ),
        Choice(
          () =>
              _putInTrash(context, RecordKind.copy, copy.row.id, t.copyInTrash),
          t.deleteCopy,
          icon: Icons.delete_outline,
        ),
      ],
    );
    if (action != null && context.mounted) await tryTo(context, action);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final row = copy.row;
    final type = details.type;
    final values = type.calculate(
      copy.values,
      thingValues: details.values,
      forCopy: true,
    );
    final value = copy.history.lastOrNull;
    final now = value == null ? null : Money(value.minor, value.currency);
    final paid = _paid;
    final change = now != null && paid != null && now.currency == paid.currency
        ? Money(now.minor - paid.minor, now.currency)
        : null;
    final loan = copy.loan;
    final facts = <_Fact>[
      (
        label: t.condition,
        text: row.condition ?? '',
        stars: null,
        edit: () async {
          final picked = await askCondition(context, type, row.condition);
          if (picked != null && context.mounted) {
            await _set(context, {'condition': picked.$1});
          }
        },
      ),
      (
        label: t.pricePaid,
        text: paid == null ? '' : money(paid),
        stars: null,
        edit: () async {
          final picked = await askMoney(
            context,
            title: t.pricePaid,
            value: paid,
          );
          if (picked != null && context.mounted) {
            await _set(context, {'paid': picked.$1?.toJson()});
          }
        },
      ),
      if (now != null)
        (
          label: t.value,
          text: [
            money(now),
            [
              value!.date,
              if (value.source.isNotEmpty) value.source,
            ].join(' · '),
            if (change != null)
              t.sinceBought(
                change: '${change.minor > 0 ? '+' : ''}${money(change)}',
              ),
          ].join('\n'),
          stars: null,
          edit: () => _values(context),
        ),
      (
        label: t.acquired,
        text: row.acquired ?? '',
        stars: null,
        edit: () async {
          final picked = await askField(
            context,
            FieldDef(key: 'acquired', label: t.acquired, kind: FieldKind.date),
            value: row.acquired,
          );
          if (picked != null && context.mounted) {
            await _set(context, {'acquired': picked.$1});
          }
        },
      ),
      (
        label: t.location,
        text: Library.pathOf(row.locationId, details.locations).join(' / '),
        stars: null,
        edit: () async {
          final picked = await askLocation(context, now: row.locationId);
          if (picked != null && context.mounted) {
            await _set(context, {'location': picked.$1});
          }
        },
      ),
      for (final field in type.visibleCopyFields)
        (
          label: field.label,
          text: _has(values[field.key]) ? field.display(values[field.key]) : '',
          stars: field.kind == FieldKind.rating
              ? values[field.key] as int?
              : null,
          edit: field.isCalculated
              ? null
              : () async {
                  final picked = await askField(
                    context,
                    field,
                    value: copy.values[field.key],
                    collectionId: details.collection.id,
                    onCopy: true,
                    mayBeEmpty: !field.required,
                  );
                  if (picked != null && context.mounted) {
                    await _set(context, {'v:${field.key}': picked.$1});
                  }
                },
        ),
      (
        label: t.notes,
        text: row.notes,
        stars: null,
        edit: () async {
          final text = await askText(
            context,
            title: t.notes,
            initial: row.notes,
            mayBeEmpty: true,
            lines: 4,
          );
          if (text != null && context.mounted) {
            await _set(context, {'notes': text});
          }
        },
      ),
    ];
    final empty = [
      for (final fact in facts)
        if (fact.text.isEmpty && fact.edit != null) fact,
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    t.copyNumber(n: number),
                    style: context.letters.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: t.copyMenu(n: number),
                  icon: const Icon(Icons.more_vert),
                  onPressed: () => _menu(context),
                ),
              ],
            ),
            if (loan != null) LoanNote(loan),
            if (copy.photos.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: SizedBox(
                  height: 120,
                  child: PhotoStrip(
                    copy.photos,
                    height: 120,
                    ratio: type.shape.ratio,
                  ),
                ),
              ),
            for (final fact in facts)
              if (fact.text.isNotEmpty)
                FactRow(
                  label: fact.label,
                  text: fact.text,
                  stars: fact.stars,
                  onTap: fact.edit,
                ),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (empty.isNotEmpty)
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 18),
                    label: Text(t.addDetail),
                    onPressed: () async {
                      final edit = await choose<Future<void> Function()>(
                        context,
                        title: t.addDetail,
                        choices: [
                          for (final fact in empty)
                            Choice(fact.edit!, fact.label),
                        ],
                      );
                      if (context.mounted) await edit?.call();
                    },
                  ),
                TextButton(
                  onPressed: () => _addValue(context),
                  child: Text(t.recordValue),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for a value, its date, and its source.
class _ValueDialog extends StatefulWidget {
  const _ValueDialog();

  @override
  State<_ValueDialog> createState() => _ValueDialogState();
}

class _ValueDialogState extends State<_ValueDialog> {
  Money? _money;
  String? _problem;
  String _date = today();
  final _source = TextEditingController();

  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return KeepsText(
      changed: _money != null || _problem != null || _source.text.isNotEmpty,
      child: AlertDialog(
        title: Text(t.recordValue),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                MoneyField(
                  label: t.value,
                  value: null,
                  autofocus: true,
                  onChanged: (money, problem) => setState(() {
                    _money = money;
                    _problem = problem;
                  }),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _source,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: t.valueSource,
                    helperText: t.valueSourceHelp,
                    helperMaxLines: 2,
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: Text(_date),
                  onTap: () async {
                    final date = await askDate(context, initial: _date);
                    if (date != null) setState(() => _date = date);
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t.cancel),
          ),
          FilledButton(
            onPressed: _money == null
                ? null
                : () => Navigator.pop(context, (
                    _money!,
                    _date,
                    _source.text.trim(),
                  )),
            child: Text(t.save),
          ),
        ],
      ),
    );
  }
}
