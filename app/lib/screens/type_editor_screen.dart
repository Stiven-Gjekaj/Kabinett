import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import '../platform/files.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/fields.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'gallery_screen.dart';

String kindText(Texts t, FieldKind kind) => switch (kind) {
  FieldKind.text => t.kindText,
  FieldKind.longText => t.kindLongText,
  FieldKind.number => t.kindNumber,
  FieldKind.yesNo => t.kindYesNo,
  FieldKind.date => t.kindDate,
  FieldKind.choice => t.kindChoice,
  FieldKind.multiChoice => t.kindMultiChoice,
  FieldKind.link => t.kindLink,
  FieldKind.rating => t.kindRating,
  FieldKind.calculated => t.kindCalculated,
};

IconData _kindIcon(FieldKind kind) => switch (kind) {
  FieldKind.text => Icons.short_text,
  FieldKind.longText => Icons.notes,
  FieldKind.number => Icons.numbers,
  FieldKind.yesNo => Icons.check_box_outlined,
  FieldKind.date => Icons.calendar_today_outlined,
  FieldKind.choice => Icons.radio_button_checked,
  FieldKind.multiChoice => Icons.checklist,
  FieldKind.link => Icons.link,
  FieldKind.rating => Icons.star_outline,
  FieldKind.calculated => Icons.functions,
};

/// Makes a key for a field from its name.
String keyFor(String label, Iterable<String> taken) {
  final words = foldText(label)
      .split(RegExp('[^a-z0-9]+'))
      .where((word) => word.isNotEmpty)
      .toList();
  var base = [
    for (final (i, word) in words.indexed)
      i == 0 ? word : word[0].toUpperCase() + word.substring(1),
  ].join();
  if (base.length > 30) base = base.substring(0, 30);
  if (!isFieldKey(base)) base = 'field${base.isEmpty ? '' : '_$base'}';
  if (!isFieldKey(base)) base = 'field';
  var key = base;
  for (var n = 2; taken.contains(key); n++) {
    key = '$base$n';
  }
  return key;
}

/// Shows what a new version of a type does, and applies it after a yes.
///
/// It makes a backup first.
Future<bool> applyTypeChange(BuildContext context, TypeDef next) async {
  final t = context.t;
  final app = context.app;
  final change = await app.library.previewType(next);
  if (!context.mounted) return false;
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) {
      Widget part(String title, Iterable<String> lines) => lines.isEmpty
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.letters.titleSmall),
                  for (final line in lines) Text(line),
                ],
              ),
            );
      final nothing =
          change.added.isEmpty &&
          change.removed.isEmpty &&
          change.relabelled.isEmpty &&
          change.conversions.isEmpty;
      return AlertDialog(
        scrollable: true,
        title: Text(t.changesOf(name: next.name)),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (next.notes.isNotEmpty && next.notes != change.before.notes)
              part(t.whatChanged, [next.notes]),
            part(t.newFields, change.added.map((field) => field.label)),
            part(t.goneFields, change.removed.map((field) => field.label)),
            part(t.renamedFields, change.relabelled.map((f) => f.label)),
            part(t.convertedValues, [
              for (final each in change.conversions)
                [
                  '${each.field.label}: ${t.convertedCount(n: each.converted)}',
                  if (each.kept > 0)
                    '${t.keptCount(n: each.kept)} (${each.examples.join(', ')})',
                ].join('. '),
            ]),
            part(t.newHosts, next.hosts.difference(change.before.hosts)),
            if (nothing) Text(t.noFieldChanges),
            if (change.removed.isNotEmpty) Text(t.goneFieldsHelp),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.apply),
          ),
        ],
      );
    },
  );
  if (!(yes ?? false) || !context.mounted) return false;
  final done = await withProgress(context, t.makingBackup, (
    report,
    cancel,
  ) async {
    await app.backUp(
      BackupReason.beforeTypeChange,
      onProgress: report,
      cancel: cancel,
    );
    cancel.check();
    await app.library.applyType(next);
    return true;
  });
  return done ?? false;
}

/// Makes a type, or changes one.
///
/// It gives the type back to the caller when the type is new.
class TypeEditorScreen extends StatefulWidget {
  const TypeEditorScreen({super.key, this.type});
  final TypeDef? type;

  @override
  State<TypeEditorScreen> createState() => _TypeEditorScreenState();
}

class _TypeEditorScreenState extends State<TypeEditorScreen> {
  late TypeDef _type;
  bool _changed = false;
  bool _ready = false;
  final _sample = <String, Object?>{};

  bool get _isNew => widget.type == null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final t = context.t;
    _type =
        widget.type ??
        TypeDef(
          id: newId(),
          version: 1,
          name: '',
          thingFields: [
            FieldDef(
              key: 'name',
              label: t.name,
              kind: FieldKind.text,
              required: true,
            ),
          ],
          title: 'name',
          identity: const ['name'],
        );
  }

  void _set(TypeDef type) => setState(() {
    _type = type;
    _changed = true;
  });

  /// Keeps the references correct after a change of the fields.
  void _setFields({List<FieldDef>? things, List<FieldDef>? copies}) {
    final thingFields = things ?? _type.thingFields;
    final copyFields = copies ?? _type.copyFields;
    final shown = [
      for (final field in thingFields)
        if (!field.hidden) field.key,
    ];
    final all = {
      ...shown,
      for (final field in copyFields)
        if (!field.hidden) field.key,
    };
    String? keep(String? key) => shown.contains(key) ? key : null;
    _set(
      _type.copyWith(
        thingFields: thingFields,
        copyFields: copyFields,
        title: keep(_type.title) ?? shown.first,
        subtitle: () => keep(_type.subtitle),
        badge: () => keep(_type.badge),
        carryOver: _type.carryOver.where(all.contains).toList(),
        identity: _type.identity.where(shown.contains).toList(),
      ),
    );
  }

  Future<void> _editField(FieldDef? field, {required bool onCopy}) async {
    final result = await showDialog<_FieldResult>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _FieldEditorDialog(
        field: field,
        type: _type,
        onCopy: onCopy,
        canRemove:
            field != null && (onCopy || _type.visibleThingFields.length > 1),
        isStored:
            widget.type != null &&
            (widget.type!.thingField(field?.key) ??
                    widget.type!.copyField(field?.key)) !=
                null,
      ),
    );
    if (result == null) return;
    final list = [...(onCopy ? _type.copyFields : _type.thingFields)];
    final at = field == null
        ? -1
        : list.indexWhere((each) => each.key == field.key);
    switch (result) {
      case _Removed():
        final stored =
            widget.type?.thingField(field!.key) ??
            widget.type?.copyField(field!.key);
        if (stored == null) {
          list.removeAt(at);
        } else {
          // The values stay in the items. The user can show the field again.
          list[at] = field!.copyWith(hidden: true);
        }
        if (_readsField(field!.key, list)) {
          if (!mounted) return;
          tell(context, context.t.fieldIsRead(name: field.label));
          return;
        }
      case _Kept(field: final fresh):
        at < 0 ? list.add(fresh) : list[at] = fresh;
    }
    onCopy ? _setFields(copies: list) : _setFields(things: list);
  }

  bool _readsField(String key, List<FieldDef> list) =>
      !list.any((field) => field.key == key) &&
      [..._type.thingFields, ..._type.copyFields].any(
        (field) =>
            field.key != key &&
            field.formula != null &&
            Expression.parse(field.formula!).fields.contains(key),
      );

  Future<void> _save() async {
    final t = context.t;
    final TypeDef type;
    try {
      type = TypeDef.parse(
        _type
            .copyWith(
              version: _isNew ? 1 : _type.version + 1,
              name: _type.name.trim(),
              one: _type.one.trim(),
              many: _type.many.trim(),
            )
            .toFileText(),
      );
    } on InvalidFileException catch (error) {
      if (_type.name.trim().isEmpty) return tell(context, t.typeNeedsName);
      return showProblem(context, error);
    }
    await tryTo(context, () async {
      if (_isNew) {
        await context.library.installType(type);
      } else if (!await applyTypeChange(context, type)) {
        return;
      }
      if (!mounted) return;
      setState(() => _changed = false);
      Navigator.pop(context, _isNew ? type : null);
    });
  }

  Future<void> _more() async {
    final t = context.t;
    final action = await choose<Future<void> Function()>(
      context,
      title: _type.name,
      choices: [
        Choice(
          () async {
            await handOverText(
              _type.toFileText(),
              name: '${fileName(_type.name)}.json',
              work: context.app.work,
            );
          },
          t.shareType,
          detail: t.shareTypeHelp,
          icon: Icons.ios_share,
        ),
        Choice(
          () => publishType(context, _type),
          t.publish,
          icon: Icons.storefront_outlined,
        ),
      ],
    );
    if (action != null && mounted) await tryTo(context, action);
  }

  Future<void> _pickMany(
    String title,
    List<FieldDef> fields,
    List<String> now,
    ValueChanged<List<String>> onPicked,
  ) async {
    final labels = {for (final field in fields) field.label: field.key};
    final picked = await pickOptions(
      context,
      title: title,
      options: labels.keys.toList(),
      selected: {
        for (final field in fields)
          if (now.contains(field.key)) field.label,
      },
      many: true,
    );
    if (picked == null) return;
    onPicked([
      for (final field in fields)
        if (picked.contains(field.label)) field.key,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final fields = _type.visibleThingFields.toList();
    final allFields = [...fields, ..._type.visibleCopyFields];
    String labels(List<String> keys) {
      final text = [
        for (final field in allFields)
          if (keys.contains(field.key)) field.label,
      ].join(', ');
      return text.isEmpty ? t.nothing : text;
    }

    Widget cardField(
      String label,
      String? now,
      ValueChanged<String?> onPicked, {
      bool mayBeEmpty = true,
    }) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(_type.thingField(now)?.label ?? t.nothing),
      trailing: const Icon(Icons.expand_more),
      onTap: () async {
        final picked = await choose<(String?,)>(
          context,
          title: label,
          choices: [
            if (mayBeEmpty) Choice((null,), t.nothing, on: now == null),
            for (final field in fields)
              Choice((field.key,), field.label, on: field.key == now),
          ],
        );
        if (picked != null) onPicked(picked.$1);
      },
    );

    final form = <Widget>[
      _Line(
        label: t.typeName,
        help: t.typeNameHelp,
        initial: _type.name,
        maxLength: 60,
        autofocus: _isNew,
        onChanged: (text) => _set(_type.copyWith(name: text)),
      ),
      const SizedBox(height: 20),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _Line(
              label: t.wordOne,
              initial: _type.one,
              maxLength: 30,
              onChanged: (text) => _set(_type.copyWith(one: text)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _Line(
              label: t.wordMany,
              initial: _type.many,
              maxLength: 30,
              onChanged: (text) => _set(_type.copyWith(many: text)),
            ),
          ),
        ],
      ),
      Heading(
        t.fieldsOfItem,
        trailing: IconButton(
          tooltip: t.addField,
          icon: const Icon(Icons.add),
          onPressed: () => _editField(null, onCopy: false),
        ),
      ),
      Text(t.fieldsOfItemHelp, style: context.quiet),
      _FieldList(
        fields: _type.thingFields,
        onTap: (field) => _editField(field, onCopy: false),
        onChanged: (list) => _setFields(things: list),
      ),
      Heading(
        t.fieldsOfCopy,
        trailing: IconButton(
          tooltip: t.addField,
          icon: const Icon(Icons.add),
          onPressed: () => _editField(null, onCopy: true),
        ),
      ),
      Text(t.fieldsOfCopyHelp, style: context.quiet),
      _FieldList(
        fields: _type.copyFields,
        onTap: (field) => _editField(field, onCopy: true),
        onChanged: (list) => _setFields(copies: list),
      ),
      Heading(t.conditions),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          _type.conditions.isEmpty ? t.nothing : _type.conditions.join(', '),
        ),
        subtitle: Text(t.conditionsHelp),
        trailing: const Icon(Icons.edit_outlined),
        onTap: () async {
          final text = await askText(
            context,
            title: t.conditions,
            label: t.oneOnEachLine,
            initial: _type.conditions.join('\n'),
            mayBeEmpty: true,
            lines: 8,
          );
          if (text != null) _set(_type.copyWith(conditions: linesOf(text)));
        },
      ),
      Heading(t.card),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final shape in CardShape.values)
            ChoiceChip(
              label: Text(switch (shape) {
                CardShape.card => t.shapeCard,
                CardShape.book => t.shapeBook,
                CardShape.square => t.shapeSquare,
                CardShape.wide => t.shapeWide,
              }),
              selected: _type.shape == shape,
              onSelected: (_) => _set(_type.copyWith(shape: shape)),
            ),
        ],
      ),
      const SizedBox(height: 8),
      cardField(
        t.cardTitle,
        _type.title,
        (key) => _set(_type.copyWith(title: key)),
        mayBeEmpty: false,
      ),
      cardField(
        t.cardSubtitle,
        _type.subtitle,
        (key) => _set(_type.copyWith(subtitle: () => key)),
      ),
      cardField(
        t.cardBadge,
        _type.badge,
        (key) => _set(_type.copyWith(badge: () => key)),
      ),
      Heading(t.icon),
      Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final (i, icon) in typeIcons.indexed)
            IconButton(
              tooltip: t.iconNumber(n: i + 1),
              isSelected: _type.icon == icon,
              style: _type.icon == icon
                  ? IconButton.styleFrom(
                      backgroundColor: context.colors.primary,
                      foregroundColor: context.colors.onPrimary,
                    )
                  : null,
              icon: Icon(typeIcon(icon)),
              onPressed: () => _set(_type.copyWith(icon: icon)),
            ),
        ],
      ),
      Heading(t.speed),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(t.carryOver),
        subtitle: Text('${labels(_type.carryOver)}\n${t.carryOverHelp}'),
        trailing: const Icon(Icons.expand_more),
        onTap: () => _pickMany(
          t.carryOver,
          [
            for (final field in allFields)
              if (!field.isCalculated) field,
          ],
          _type.carryOver,
          (keys) => _set(_type.copyWith(carryOver: keys)),
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(t.identity),
        subtitle: Text('${labels(_type.identity)}\n${t.identityHelp}'),
        trailing: const Icon(Icons.expand_more),
        onTap: () => _pickMany(
          t.identity,
          fields,
          _type.identity,
          (keys) => _set(_type.copyWith(identity: keys)),
        ),
      ),
      if (_type.lookups.isNotEmpty) ...[
        Heading(t.onlineSources),
        Text([for (final lookup in _type.lookups) lookup.source].join(', ')),
        Text(t.onlineSourcesHelp, style: context.quiet),
      ],
      Heading(t.aboutType),
      _Line(
        label: t.about,
        initial: _type.about,
        maxLength: 1000,
        lines: 3,
        onChanged: (text) => _set(_type.copyWith(about: text)),
      ),
      if (!_isNew) ...[
        const SizedBox(height: 12),
        _Line(
          label: t.whatChanged,
          help: t.whatChangedHelp,
          initial: _type.notes,
          maxLength: 2000,
          lines: 2,
          onChanged: (text) => _set(_type.copyWith(notes: text)),
        ),
      ],
    ];
    final preview = _Preview(type: _type, sample: _sample);
    return PopScope(
      canPop: !_changed,
      onPopInvokedWithResult: (popped, _) async {
        if (popped) return;
        final leave = await confirm(
          context,
          title: t.discardTitle,
          yes: t.discard,
          no: t.keepEditing,
        );
        if (!leave || !context.mounted) return;
        setState(() => _changed = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) Navigator.pop(context);
        });
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isNew ? t.makeOwnType : t.editType),
          actions: [
            if (!_isNew)
              IconButton(
                tooltip: t.more,
                icon: const Icon(Icons.more_vert),
                onPressed: _more,
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FilledButton(
                onPressed: _isNew || _changed ? _save : null,
                child: Text(t.save),
              ),
            ),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, box) => box.maxWidth >= 860
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: PageBody(children: form)),
                    VerticalDivider(color: context.cabinet.line, width: 1),
                    Expanded(flex: 2, child: PageBody(children: [preview])),
                  ],
                )
              : PageBody(
                  children: [...form, const SizedBox(height: 24), preview],
                ),
        ),
      ),
    );
  }
}

/// The lines of a text, with no empty line and no line two times.
List<String> linesOf(String text) => {
  for (final line in text.split('\n'))
    if (line.trim().isNotEmpty) line.trim(),
}.toList();

class _Line extends StatefulWidget {
  const _Line({
    required this.label,
    required this.initial,
    required this.onChanged,
    this.help,
    this.maxLength,
    this.lines = 1,
    this.autofocus = false,
  });
  final String label;
  final String initial;
  final ValueChanged<String> onChanged;
  final String? help;
  final int? maxLength;
  final int lines;
  final bool autofocus;

  @override
  State<_Line> createState() => _LineState();
}

class _LineState extends State<_Line> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    autofocus: widget.autofocus,
    maxLength: widget.maxLength,
    minLines: widget.lines,
    maxLines: widget.lines == 1 ? 1 : 12,
    decoration: InputDecoration(
      labelText: widget.label,
      helperText: widget.help,
      helperMaxLines: 3,
      counterText: '',
    ),
    onChanged: widget.onChanged,
  );
}

class _FieldList extends StatelessWidget {
  const _FieldList({
    required this.fields,
    required this.onTap,
    required this.onChanged,
  });
  final List<FieldDef> fields;
  final ValueChanged<FieldDef> onTap;
  final ValueChanged<List<FieldDef>> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: fields.length,
      onReorderItem: (from, to) {
        final list = [...fields];
        list.insert(to, list.removeAt(from));
        onChanged(list);
      },
      itemBuilder: (context, i) {
        final field = fields[i];
        final kind = kindText(t, field.kind);
        return ListTile(
          key: ValueKey(field.key),
          contentPadding: EdgeInsets.zero,
          leading: Icon(_kindIcon(field.kind)),
          title: Text(
            field.required ? '${field.label} *' : field.label,
            style: field.hidden ? context.quiet : null,
          ),
          subtitle: Text(field.hidden ? t.hiddenField(kind: kind) : kind),
          trailing: field.hidden
              ? TextButton(
                  onPressed: () => onChanged([
                    for (final each in fields)
                      each.key == field.key
                          ? each.copyWith(hidden: false)
                          : each,
                  ]),
                  child: Text(t.show),
                )
              : ReorderableDragStartListener(
                  index: i,
                  child: Tooltip(
                    message: t.dragToMove,
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Icon(Icons.drag_handle),
                    ),
                  ),
                ),
          onTap: field.hidden ? null : () => onTap(field),
        );
      },
    );
  }
}

/// The card and the form as the user will see them.
class _Preview extends StatefulWidget {
  const _Preview({required this.type, required this.sample});
  final TypeDef type;
  final Map<String, Object?> sample;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final type = widget.type;
    final sample = widget.sample;
    final values = <String, Object?>{
      for (final field in type.visibleThingFields)
        if (sample[field.key] != null &&
            field.problemWith(sample[field.key]!) == null)
          field.key: sample[field.key],
    };
    Map<String, Object?> full;
    try {
      full = {...values, ...type.calculate(values)};
    } on Exception {
      full = values;
    }
    final title = displayText(full[type.title] ?? '');
    final wide = type.shape == CardShape.wide;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Heading(t.preview),
        Text(t.previewHelp, style: context.quiet),
        const SizedBox(height: 12),
        SizedBox(
          width: wide ? 220 : 150,
          height:
              (wide ? 220 : 150) / type.shape.ratio +
              MediaQuery.textScalerOf(context).scale(56),
          child: ThingTile(
            thing: ThingSummary(
              id: 'preview',
              collectionId: '',
              title: title.isEmpty
                  ? type.thingField(type.title)?.label ?? ''
                  : title,
              values: {
                for (final key in [type.subtitle, type.badge])
                  ?key: full[key] ?? type.thingField(key)?.label ?? '',
                ...full,
              },
              copies: 1,
              wanted: false,
              lent: false,
              cover: null,
            ),
            type: type,
            onTap: () {},
          ),
        ),
        const SizedBox(height: 16),
        for (final field in type.visibleThingFields)
          Padding(
            key: ValueKey('${field.key} ${field.kind}'),
            padding: const EdgeInsets.only(bottom: 12),
            child: FieldEditor(
              field: field,
              value: field.isCalculated ? full[field.key] : sample[field.key],
              onChanged: (value, _) =>
                  setState(() => sample[field.key] = value),
            ),
          ),
      ],
    );
  }
}

sealed class _FieldResult {}

class _Removed extends _FieldResult {}

class _Kept extends _FieldResult {
  _Kept(this.field);
  final FieldDef field;
}

class _FieldEditorDialog extends StatefulWidget {
  const _FieldEditorDialog({
    required this.field,
    required this.type,
    required this.onCopy,
    required this.canRemove,
    required this.isStored,
  });
  final FieldDef? field;
  final TypeDef type;
  final bool onCopy;
  final bool canRemove;
  final bool isStored;

  @override
  State<_FieldEditorDialog> createState() => _FieldEditorDialogState();
}

class _FieldEditorDialogState extends State<_FieldEditorDialog> {
  late final _label = TextEditingController(text: widget.field?.label);
  late final _help = TextEditingController(text: widget.field?.help);
  late final _unit = TextEditingController(text: widget.field?.unit);
  late final _min = TextEditingController(text: _number(widget.field?.min));
  late final _max = TextEditingController(text: _number(widget.field?.max));
  late final _options = TextEditingController(
    text: widget.field?.options.join('\n'),
  );
  late final _formula = TextEditingController(text: widget.field?.formula);
  late FieldKind _kind = widget.field?.kind ?? FieldKind.text;
  late bool _required = widget.field?.required ?? false;
  String? _problem;

  static String _number(num? value) => value == null ? '' : displayText(value);

  @override
  void dispose() {
    for (final each in [
      _label, _help, _unit, _min, _max, _options, _formula, //
    ]) {
      each.dispose();
    }
    super.dispose();
  }

  void _finish() {
    final t = context.t;
    final label = _label.text.trim();
    if (label.isEmpty) return setState(() => _problem = t.fieldNeedsName);
    num? limit(TextEditingController text) =>
        num.tryParse(text.text.trim().replaceFirst(',', '.'));
    final all = [...widget.type.thingFields, ...widget.type.copyFields];
    final isNumber = _kind == FieldKind.number;
    final hasOptions =
        _kind == FieldKind.choice || _kind == FieldKind.multiChoice;
    final field = FieldDef(
      key: widget.field?.key ?? keyFor(label, all.map((each) => each.key)),
      label: label,
      kind: _kind,
      required: _required && _kind != FieldKind.calculated,
      unit: isNumber && _unit.text.trim().isNotEmpty ? _unit.text.trim() : null,
      min: isNumber ? limit(_min) : null,
      max: isNumber ? limit(_max) : null,
      options: hasOptions ? linesOf(_options.text) : const [],
      formula: _kind == FieldKind.calculated ? _formula.text.trim() : null,
      help: _help.text.trim().isEmpty ? null : _help.text.trim(),
    );
    // The reader of type files examines the field in its place.
    List<FieldDef> put(List<FieldDef> list) => widget.field == null
        ? [...list, field]
        : [for (final each in list) each.key == field.key ? field : each];
    try {
      TypeDef.fromJson(
        widget.type
            .copyWith(
              name: 'x',
              one: 'x',
              many: 'x',
              thingFields: widget.onCopy ? null : put(widget.type.thingFields),
              copyFields: widget.onCopy ? put(widget.type.copyFields) : null,
            )
            .toJson(),
      );
    } on InvalidFileException catch (error) {
      return setState(() => _problem = error.message);
    }
    Navigator.pop(context, _Kept(field));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final readable = [
      ...widget.type.visibleThingFields,
      if (widget.onCopy) ...widget.type.visibleCopyFields,
    ].where((field) => field.key != widget.field?.key);
    Widget line(
      TextEditingController text,
      String label, {
      String? help,
      int lines = 1,
      TextInputType? keyboard,
      bool autofocus = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextField(
        controller: text,
        autofocus: autofocus,
        minLines: lines,
        maxLines: lines == 1 ? 1 : 10,
        keyboardType: keyboard,
        decoration: InputDecoration(
          labelText: label,
          helperText: help,
          helperMaxLines: 6,
        ),
      ),
    );
    const number = TextInputType.numberWithOptions(decimal: true, signed: true);
    return AlertDialog(
      scrollable: true,
      title: Text(widget.field == null ? t.addField : t.changeField),
      content: SizedBox(
        width: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line(_label, t.name, autofocus: widget.field == null),
            const SizedBox(height: 12),
            DropdownButtonFormField<FieldKind>(
              initialValue: _kind,
              isExpanded: true,
              decoration: InputDecoration(labelText: t.kindOfField),
              items: [
                for (final kind in FieldKind.values)
                  DropdownMenuItem(value: kind, child: Text(kindText(t, kind))),
              ],
              onChanged: (kind) => setState(() => _kind = kind!),
            ),
            if (_kind == FieldKind.number) ...[
              line(_unit, t.unit, help: t.unitHelp),
              Row(
                children: [
                  Expanded(child: line(_min, t.smallest, keyboard: number)),
                  const SizedBox(width: 12),
                  Expanded(child: line(_max, t.largest, keyboard: number)),
                ],
              ),
            ],
            if (_kind == FieldKind.choice || _kind == FieldKind.multiChoice)
              line(_options, t.options, help: t.oneOnEachLine, lines: 4),
            if (_kind == FieldKind.calculated) ...[
              line(_formula, t.formula, help: t.formulaHelp),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final field in readable)
                    ActionChip(
                      label: Text(field.label),
                      tooltip: field.key,
                      onPressed: () {
                        final at = _formula.selection;
                        final text = _formula.text;
                        final start = at.isValid ? at.start : text.length;
                        final end = at.isValid ? at.end : text.length;
                        _formula.value = TextEditingValue(
                          text: text.replaceRange(start, end, field.key),
                          selection: TextSelection.collapsed(
                            offset: start + field.key.length,
                          ),
                        );
                      },
                    ),
                ],
              ),
            ],
            line(_help, t.fieldHelp),
            if (_kind != FieldKind.calculated)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t.fieldRequired),
                value: _required,
                onChanged: (on) => setState(() => _required = on),
              ),
            if (widget.isStored && _kind != widget.field!.kind)
              Text(t.kindChangeHelp, style: context.quiet),
            if (_problem != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _problem!,
                  style: TextStyle(color: context.colors.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        if (widget.canRemove)
          TextButton(
            onPressed: () => Navigator.pop(context, _Removed()),
            child: Text(t.remove),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
        FilledButton(onPressed: _finish, child: Text(t.ok)),
      ],
    );
  }
}
