import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../widgets/ask.dart';
import '../widgets/fields.dart';
import '../widgets/scope.dart';

/// Lets the user combine filters on the fields, a tag, and a location.
Future<ThingQuery?> askFilters(
  BuildContext context,
  TypeDef type,
  ThingQuery query,
) => showDialog<ThingQuery>(
  context: context,
  builder: (_) => _FilterDialog(type, query),
);

String filterName(BuildContext context, FilterOp op) => switch (op) {
  FilterOp.equals => context.t.opEquals,
  FilterOp.contains => context.t.opContains,
  FilterOp.atLeast => context.t.opAtLeast,
  FilterOp.atMost => context.t.opAtMost,
  FilterOp.isEmpty => context.t.opEmpty,
  FilterOp.isNotEmpty => context.t.opNotEmpty,
};

List<FilterOp> _opsOf(FieldKind kind) => switch (kind) {
  FieldKind.text || FieldKind.longText || FieldKind.link => const [
    FilterOp.contains, FilterOp.equals, FilterOp.isEmpty, //
    FilterOp.isNotEmpty,
  ],
  FieldKind.number || FieldKind.date || FieldKind.rating => const [
    FilterOp.equals, FilterOp.atLeast, FilterOp.atMost, FilterOp.isEmpty, //
    FilterOp.isNotEmpty,
  ],
  _ => const [FilterOp.equals, FilterOp.isEmpty, FilterOp.isNotEmpty],
};

class _FilterDialog extends StatefulWidget {
  const _FilterDialog(this.type, this.query);
  final TypeDef type;
  final ThingQuery query;

  @override
  State<_FilterDialog> createState() => _FilterDialogState();
}

class _FilterDialogState extends State<_FilterDialog> {
  late final _filters = [...widget.query.filters];
  late String? _tag = widget.query.tagId;
  late String? _location = widget.query.locationId;
  List<TagRow> _tags = const [];
  Map<String, LocationRow> _locations = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final tags = await context.library.watchTags().first;
    if (!mounted) return;
    final locations = await context.library.locations();
    if (!mounted) return;
    setState(() {
      _tags = tags;
      _locations = locations;
    });
  }

  FieldDef? _fieldOf(FieldFilter filter) => filter.onCopy
      ? widget.type.copyField(filter.key)
      : widget.type.thingField(filter.key);

  Future<void> _add() async {
    final t = context.t;
    final picked = await choose<(FieldDef, bool)>(
      context,
      title: t.selectField,
      choices: [
        for (final field in widget.type.visibleThingFields)
          if (!field.isCalculated) Choice((field, false), field.label),
        for (final field in widget.type.visibleCopyFields)
          if (!field.isCalculated)
            Choice((field, true), field.label, detail: t.ofTheCopy),
      ],
    );
    if (picked == null || !mounted) return;
    final filter = await showDialog<FieldFilter>(
      context: context,
      builder: (_) => _OneFilter(picked.$1, picked.$2),
    );
    if (filter != null) setState(() => _filters.add(filter));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return AlertDialog(
      title: Text(t.filter),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, filter) in _filters.indexed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_fieldOf(filter)?.label ?? filter.key),
                  subtitle: Text(
                    '${filterName(context, filter.op)} '
                    '${displayText(filter.value)}',
                  ),
                  trailing: IconButton(
                    tooltip: t.remove,
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _filters.removeAt(i)),
                  ),
                ),
              TextButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.add),
                label: Text(t.addFilter),
              ),
              if (_tags.isNotEmpty) ...[
                const SizedBox(height: 16),
                DropdownMenuFormField<String?>(
                  initialSelection: _tag,
                  label: Text(t.tag),
                  expandedInsets: EdgeInsets.zero,
                  onSelected: (id) => _tag = id,
                  dropdownMenuEntries: [
                    DropdownMenuEntry(value: null, label: t.all),
                    for (final tag in _tags)
                      DropdownMenuEntry(value: tag.id, label: tag.name),
                  ],
                ),
              ],
              if (_locations.isNotEmpty) ...[
                const SizedBox(height: 16),
                DropdownMenuFormField<String?>(
                  initialSelection: _location,
                  label: Text(t.location),
                  expandedInsets: EdgeInsets.zero,
                  onSelected: (id) => _location = id,
                  dropdownMenuEntries: [
                    DropdownMenuEntry(value: null, label: t.all),
                    for (final (id, path) in pathsOf(_locations))
                      DropdownMenuEntry(value: id, label: path),
                  ],
                ),
              ],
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
          onPressed: () => Navigator.pop(
            context,
            widget.query.copyWith(
              filters: _filters,
              tagId: () => _tag,
              locationId: () => _location,
            ),
          ),
          child: Text(t.apply),
        ),
      ],
    );
  }
}

/// Each location with its full path, in the order of the paths.
List<(String id, String path)> pathsOf(Map<String, LocationRow> all) =>
    [for (final id in all.keys) (id, Library.pathOf(id, all).join(' / '))]
      ..sort((a, b) => foldText(a.$2).compareTo(foldText(b.$2)));

class _OneFilter extends StatefulWidget {
  const _OneFilter(this.field, this.onCopy);
  final FieldDef field;
  final bool onCopy;

  @override
  State<_OneFilter> createState() => _OneFilterState();
}

class _OneFilterState extends State<_OneFilter> {
  late FilterOp _op = _opsOf(widget.field.kind).first;
  Object? _value;
  String? _problem;

  bool get _needsValue => _op != FilterOp.isEmpty && _op != FilterOp.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    // A filter on a list looks for one entry of the list.
    final field = widget.field.kind == FieldKind.multiChoice
        ? widget.field.copyWith(kind: FieldKind.choice)
        : widget.field.kind == FieldKind.longText ||
              widget.field.kind == FieldKind.link
        ? widget.field.copyWith(kind: FieldKind.text)
        : widget.field;
    return AlertDialog(
      title: Text(widget.field.label),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final op in _opsOf(widget.field.kind))
                    ChoiceChip(
                      label: Text(filterName(context, op)),
                      selected: _op == op,
                      onSelected: (_) => setState(() => _op = op),
                    ),
                ],
              ),
              if (_needsValue) ...[
                const SizedBox(height: 16),
                FieldEditor(
                  field: field,
                  value: _value,
                  problem: _problem,
                  onChanged: (value, problem) => setState(() {
                    _value = value;
                    _problem = problem;
                  }),
                ),
              ],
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
          onPressed: _needsValue && _value == null
              ? null
              : () => Navigator.pop(
                  context,
                  FieldFilter(
                    widget.field.key,
                    _op,
                    _needsValue ? _value : null,
                    widget.onCopy,
                  ),
                ),
          child: Text(t.add),
        ),
      ],
    );
  }
}
