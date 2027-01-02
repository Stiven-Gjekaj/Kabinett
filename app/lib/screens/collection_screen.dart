import 'package:flutter/services.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'add_screen.dart';
import 'bulk_edit.dart';
import 'export_screen.dart';
import 'filter_sheet.dart';
import 'import_screen.dart';
import 'new_collection_screen.dart';
import 'sets_view.dart';
import 'type_editor_screen.dart';

class CollectionScreen extends StatelessWidget {
  const CollectionScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => Live(
    stream: () => context.library.watchCollection(id),
    waiting: const Scaffold(),
    builder: (context, found) => found == null
        ? Scaffold(
            appBar: AppBar(),
            body: Empty(
              icon: Icons.delete_outline,
              title: context.t.collectionGone,
            ),
          )
        : ListWithDetails(
            list: _Collection(collection: found.$1, type: found.$2),
          ),
  );
}

class _Collection extends StatefulWidget {
  const _Collection({required this.collection, required this.type});
  final CollectionRow collection;
  final TypeDef type;

  @override
  State<_Collection> createState() => _CollectionState();
}

class _CollectionState extends State<_Collection> {
  late var _query = context.app.settings.viewOf(widget.collection.id);
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _selected = <String>{};
  List<ThingSummary> _shown = const [];
  bool _sets = false;

  String get _id => widget.collection.id;

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _change(ThingQuery next) {
    setState(() {
      _query = next;
      _selected.clear();
    });
    context.app.settings.rememberView(_id, next);
  }

  void _clear() {
    _search.clear();
    _change(
      _query.copyWith(
        text: '',
        quick: QuickFilter.all,
        filters: const [],
        tagId: () => null,
        locationId: () => null,
      ),
    );
  }

  void _toggle(String id) => setState(() {
    if (!_selected.remove(id)) _selected.add(id);
  });

  void _add() =>
      goOver<void>(context, AddScreen(collectionId: _id, onOpen: _openMade));

  void _openMade(String id) => openThing(context, id);

  Future<void> _menu() async {
    final t = context.t;
    final action = await choose<Future<void> Function()>(
      context,
      title: widget.collection.name,
      choices: [
        Choice(_rename, t.editCollection, icon: Icons.edit_outlined),
        Choice(_editType, t.editType, icon: Icons.tune),
        Choice(
          () => importCsv(context, _id),
          t.importCsv,
          icon: Icons.table_chart_outlined,
        ),
        Choice(
          () => exportThings(
            context,
            title: widget.collection.name,
            collectionId: _id,
            ids: [for (final thing in _shown) thing.id],
          ),
          t.exportCollection,
          icon: Icons.ios_share,
        ),
        Choice(_delete, t.deleteCollection, icon: Icons.delete_outline),
      ],
    );
    if (action != null && mounted) await tryTo(context, action);
  }

  Future<void> _rename() async {
    final result = await askCollection(
      context,
      name: widget.collection.name,
      color: widget.collection.color,
      isNew: false,
    );
    if (result == null || !mounted) return;
    await context.app.store.write([
      Edit(RecordKind.collection, _id, {'name': result.$1, 'color': result.$2}),
    ]);
  }

  Future<void> _editType() =>
      goOver<void>(context, TypeEditorScreen(type: widget.type));

  Future<void> _delete() async {
    final t = context.t;
    final store = context.app.store;
    final yes = await confirm(
      context,
      title: t.deleteTitle(name: widget.collection.name),
      text: t.deleteCollectionHelp,
      yes: t.delete,
    );
    if (!yes || !mounted) return;
    await leaveAnd(
      context,
      (_) => store.write([Edit.delete(RecordKind.collection, _id)]),
    );
  }

  Future<void> _views() async {
    final t = context.t;
    final library = context.library;
    final rows = await library.watchViews(_id).first;
    if (!mounted) return;
    final picked = await choose<Object>(
      context,
      title: t.savedViews,
      text: rows.isEmpty ? t.savedViewsHelp : null,
      choices: [
        for (final row in rows)
          Choice(row, row.name, icon: Icons.bookmark_outline),
        Choice('save', t.saveView, icon: Icons.bookmark_add_outlined),
        if (rows.isNotEmpty)
          Choice('delete', t.deleteView, icon: Icons.delete_outline),
      ],
    );
    if (picked == null || !mounted) return;
    if (picked is ViewRow) {
      final query = ThingQuery.fromJson(
        readValues(picked.definition),
        collectionId: _id,
      );
      _search.text = query.text;
      return _change(query);
    }
    if (picked == 'save') {
      final name = await askText(context, title: t.saveView, label: t.name);
      if (name == null) return;
      await library.store.write([
        Edit(RecordKind.view, newId(), {
          'owner': _id,
          'name': name,
          'definition': _query.toJson(),
        }),
      ]);
      return;
    }
    final gone = await choose<ViewRow>(
      context,
      title: t.deleteView,
      choices: [for (final row in rows) Choice(row, row.name)],
    );
    if (gone != null) {
      await library.store.write([Edit.delete(RecordKind.view, gone.id)]);
    }
  }

  Future<void> _sort() async {
    final t = context.t;
    final picked = await choose<String>(
      context,
      title: t.sortBy,
      choices: [
        for (final (key, label) in [
          (sortByTitle, t.title),
          (sortByAdded, t.dateAdded),
          (sortByChanged, t.dateChanged),
          for (final field in widget.type.visibleThingFields)
            if (!field.isCalculated && field.key != widget.type.title)
              (field.key, field.label),
        ])
          Choice(
            key,
            label,
            on: _query.sort == key,
            icon: _query.sort != key
                ? null
                : _query.descending
                ? Icons.arrow_downward
                : Icons.arrow_upward,
          ),
      ],
    );
    if (picked != null) _sortBy(picked);
  }

  /// A second tap on the same field turns the order around.
  void _sortBy(String key) => _change(
    _query.copyWith(
      sort: key,
      descending: _query.sort == key
          ? !_query.descending
          : key == sortByAdded || key == sortByChanged,
    ),
  );

  Future<void> _filter() async {
    final next = await askFilters(context, widget.type, _query);
    if (next != null) _change(next);
  }

  Future<void> _bulk() async {
    final done = await editMany(
      context,
      collectionId: _id,
      type: widget.type,
      ids: {..._selected},
    );
    if (done && mounted) setState(_selected.clear);
  }

  PreferredSizeWidget _bar() {
    final t = context.t;
    if (_selected.isNotEmpty) {
      return AppBar(
        leading: IconButton(
          tooltip: t.stopSelecting,
          icon: const Icon(Icons.close),
          onPressed: () => setState(_selected.clear),
        ),
        title: Text(t.selected(n: _selected.length)),
        actions: [
          IconButton(
            tooltip: t.selectAll,
            icon: const Icon(Icons.select_all),
            onPressed: () => setState(
              () => _selected.addAll(_shown.map((thing) => thing.id)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(onPressed: _bulk, child: Text(t.edit)),
          ),
        ],
      );
    }
    return AppBar(
      title: BarTitle(widget.collection.name),
      actions: [
        if (!_sets) ...[
          IconButton(
            tooltip: t.savedViews,
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: _views,
          ),
          IconButton(
            tooltip: _query.table ? t.showGrid : t.showTable,
            icon: Icon(_query.table ? Icons.grid_view : Icons.table_rows),
            onPressed: () => _change(_query.copyWith(table: !_query.table)),
          ),
        ],
        IconButton(
          tooltip: t.more,
          icon: const Icon(Icons.more_vert),
          onPressed: _menu,
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final mac = context.theme.platform == TargetPlatform.macOS;
    return PopScope(
      canPop: _selected.isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(_selected.clear);
      },
      child: CallbackShortcuts(
        bindings: {
          SingleActivator(LogicalKeyboardKey.keyF, meta: mac, control: !mac):
              _searchFocus.requestFocus,
        },
        child: Scaffold(
          appBar: _bar(),
          floatingActionButton: _sets || _selected.isNotEmpty
              ? null
              : FloatingActionButton(
                  heroTag: null,
                  tooltip: t.addItem,
                  onPressed: _add,
                  child: const Icon(Icons.add),
                ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Sideways(
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: false, label: Text(t.items)),
                        ButtonSegment(value: true, label: Text(t.sets)),
                      ],
                      selected: {_sets},
                      onSelectionChanged: (now) => setState(() {
                        _sets = now.single;
                        _selected.clear();
                      }),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _sets
                    ? SetsView(collectionId: _id, type: widget.type)
                    : _items(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _items() {
    final t = context.t;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _search,
            focusNode: _searchFocus,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search),
              hintText: t.searchIn(name: widget.collection.name),
              suffixIcon: _query.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: t.clear,
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _search.clear();
                        _change(_query.copyWith(text: ''));
                      },
                    ),
            ),
            onChanged: (text) => _change(_query.copyWith(text: text)),
          ),
        ),
        SizedBox(
          height: 32 + MediaQuery.textScalerOf(context).scale(24),
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              ActionChip(
                avatar: const Icon(Icons.swap_vert, size: 18),
                label: Text(t.sort),
                onPressed: _sort,
              ),
              const SizedBox(width: 8),
              ActionChip(
                avatar: const Icon(Icons.filter_list, size: 18),
                label: Text(
                  _query.filters.isEmpty &&
                          _query.tagId == null &&
                          _query.locationId == null
                      ? t.filter
                      : t.filterCount(
                          n:
                              _query.filters.length +
                              (_query.tagId == null ? 0 : 1) +
                              (_query.locationId == null ? 0 : 1),
                        ),
                ),
                onPressed: _filter,
              ),
              for (final quick in QuickFilter.values)
                if (quick != QuickFilter.all) ...[
                  const SizedBox(width: 8),
                  FilterChip(
                    label: Text(quickName(context, quick)),
                    selected: _query.quick == quick,
                    onSelected: (on) => _change(
                      _query.copyWith(quick: on ? quick : QuickFilter.all),
                    ),
                  ),
                ],
            ],
          ),
        ),
        Expanded(
          child: Live(
            stream: () => context.app.db.queryThings(_query).watch(),
            keys: [_query],
            waiting: _shown.isEmpty ? null : _list(_shown),
            builder: (context, things) {
              _shown = things;
              return _list(things);
            },
          ),
        ),
      ],
    );
  }

  Widget _list(List<ThingSummary> things) {
    final t = context.t;
    if (things.isEmpty) {
      return _query.isPlain
          ? Empty(
              icon: typeIcon(widget.type.icon),
              title: t.emptyCollection,
              text: t.emptyCollectionHelp,
              actions: [
                FilledButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: Text(t.addItem),
                ),
                OutlinedButton(
                  onPressed: () => importCsv(context, _id),
                  child: Text(t.importCsv),
                ),
              ],
            )
          : Empty(
              icon: Icons.search_off,
              title: t.nothingFound,
              actions: [
                OutlinedButton(onPressed: _clear, child: Text(t.showAll)),
              ],
            );
    }
    final choosing = _selected.isNotEmpty;
    void tap(ThingSummary thing) =>
        choosing ? _toggle(thing.id) : openThing(context, thing.id);
    if (_query.table) {
      return ThingTable(
        things: things,
        type: widget.type,
        query: _query,
        selected: _selected,
        choosing: choosing,
        onSort: _sortBy,
        onTap: tap,
        onLongPress: (thing) => _toggle(thing.id),
      );
    }
    final open = DetailHost.maybeOf(context)?.selected;
    return LayoutBuilder(
      builder: (context, size) {
        final ratio = widget.type.shape.ratio;
        final least = ratio > 1 ? 200.0 : 132.0;
        final columns = ((size.maxWidth - 16) / (least + 16)).floor().clamp(
          2,
          12,
        );
        final width = (size.maxWidth - 32 - 16 * (columns - 1)) / columns;
        final scaler = MediaQuery.textScalerOf(context);
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            mainAxisExtent: width / ratio + 10 + scaler.scale(42),
          ),
          itemCount: things.length,
          itemBuilder: (context, i) {
            final thing = things[i];
            return ThingTile(
              thing: thing,
              type: widget.type,
              choosing: choosing,
              selected: _selected.contains(thing.id) || thing.id == open,
              onTap: () => tap(thing),
              onLongPress: () => _toggle(thing.id),
            );
          },
        );
      },
    );
  }
}

String quickName(BuildContext context, QuickFilter quick) => switch (quick) {
  QuickFilter.all => context.t.all,
  QuickFilter.owned => context.t.owned,
  QuickFilter.wanted => context.t.wanted,
  QuickFilter.duplicate => context.t.duplicates,
  QuickFilter.lent => context.t.lent,
  QuickFilter.missingPhoto => context.t.noPhoto,
};

/// The items as rows with one column for each field.
class ThingTable extends StatefulWidget {
  const ThingTable({
    super.key,
    required this.things,
    required this.type,
    required this.query,
    required this.selected,
    required this.choosing,
    required this.onSort,
    required this.onTap,
    required this.onLongPress,
  });

  final List<ThingSummary> things;
  final TypeDef type;
  final ThingQuery query;
  final Set<String> selected;
  final bool choosing;
  final ValueChanged<String> onSort;
  final ValueChanged<ThingSummary> onTap;
  final ValueChanged<ThingSummary> onLongPress;

  @override
  State<ThingTable> createState() => _ThingTableState();
}

class _ThingTableState extends State<ThingTable> {
  final _across = ScrollController();
  final _down = ScrollController();

  @override
  void dispose() {
    _across.dispose();
    _down.dispose();
    super.dispose();
  }

  static double _width(FieldDef field) => switch (field.kind) {
    FieldKind.number || FieldKind.yesNo || FieldKind.rating => 100,
    FieldKind.date => 116,
    FieldKind.longText || FieldKind.multiChoice => 220,
    _ => 160,
  };

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final row = 44.0 * scale.clamp(1, 3);
    final fields = [
      for (final field in widget.type.visibleThingFields)
        if (field.key != widget.type.title) field,
    ];
    const first = 240.0;
    const last = 90.0;
    final total =
        (first + last + fields.fold<double>(0, (w, f) => w + _width(f))) *
            scale +
        32;

    Widget head(String label, String key, double width) => SizedBox(
      width: width * scale,
      child: InkWell(
        onTap: () => widget.onSort(key),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.letters.labelLarge,
                ),
              ),
              if (widget.query.sort == key)
                Icon(
                  widget.query.descending
                      ? Icons.arrow_downward
                      : Icons.arrow_upward,
                  size: 14,
                  semanticLabel: widget.query.descending
                      ? t.descending
                      : t.ascending,
                ),
            ],
          ),
        ),
      ),
    );

    return Scrollbar(
      controller: _across,
      child: SingleChildScrollView(
        controller: _across,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: total,
          child: Column(
            children: [
              SizedBox(
                height: row,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      head(t.title, sortByTitle, first),
                      for (final field in fields)
                        field.isCalculated
                            ? SizedBox(
                                width: _width(field) * scale,
                                child: Text(
                                  field.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.letters.labelLarge,
                                ),
                              )
                            : head(field.label, field.key, _width(field)),
                      SizedBox(
                        width: last * scale,
                        child: Text(
                          t.copies,
                          style: context.letters.labelLarge,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView.builder(
                  controller: _down,
                  itemExtent: row,
                  itemCount: widget.things.length,
                  padding: const EdgeInsets.only(bottom: 96),
                  itemBuilder: (context, i) =>
                      _row(context, widget.things[i], fields, scale),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    ThingSummary thing,
    List<FieldDef> fields,
    double scale,
  ) {
    final values = widget.type.calculate(thing.values);
    final selected = widget.selected.contains(thing.id);
    Widget cell(String text, double width, {TextStyle? style}) => SizedBox(
      width: width * scale,
      child: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    );
    return Material(
      color: selected ? context.cabinet.slot : Colors.transparent,
      child: InkWell(
        onTap: () => widget.onTap(thing),
        onLongPress: () => widget.onLongPress(thing),
        onSecondaryTap: () => widget.onLongPress(thing),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              SizedBox(
                width: 240 * scale,
                child: Row(
                  children: [
                    if (widget.choosing) ...[
                      Icon(
                        selected
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        size: 20,
                        color: selected ? context.colors.primary : null,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Text(
                          thing.title.isEmpty ? context.t.noTitle : thing.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              for (final field in fields)
                cell(field.display(values[field.key]), _width(field)),
              cell(
                thing.copies == 0 && thing.wanted
                    ? context.t.wanted
                    : '${thing.copies}',
                90,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
