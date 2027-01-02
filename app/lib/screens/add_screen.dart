import 'package:flutter/services.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/ai.dart';
import '../data/queries.dart';
import '../platform/files.dart';
import '../platform/text_reader.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/camera.dart';
import '../widgets/fields.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'bulk_edit.dart';
import 'lookup_screen.dart';
import 'new_collection_screen.dart';
import 'scan_screen.dart';
import 'thing_screen.dart';

/// The key of the field that holds a scanned code.
String? codeFieldOf(TypeDef type) => const [
  'barcode',
  'isbn',
].where((key) => type.thingField(key) != null).firstOrNull;

/// The form for a new item, or for all fields of one item.
class AddScreen extends StatefulWidget {
  const AddScreen({
    super.key,
    this.collectionId,
    this.edit,
    this.like = const {},
    this.code,
    this.title = '',
    this.onOpen,
  });

  final String? collectionId;
  final ThingDetails? edit;

  /// The values that the form starts with.
  final Map<String, Object?> like;
  final String? code;

  /// The title that the form starts with.
  final String title;
  final ValueChanged<String>? onOpen;

  @override
  State<AddScreen> createState() => _AddScreenState();
}

class _AddScreenState extends State<AddScreen> {
  String? _collection;

  @override
  void initState() {
    super.initState();
    _collection = widget.collectionId ?? context.app.settings.lastCollection;
  }

  @override
  Widget build(BuildContext context) => Live(
    stream: context.library.watchCollections,
    waiting: const Scaffold(),
    builder: (context, cards) {
      final t = context.t;
      if (cards.isEmpty) {
        return Scaffold(
          appBar: AppBar(title: Text(t.addItem)),
          body: Empty(
            icon: Icons.category_outlined,
            title: t.noCollections,
            text: t.noCollectionsHelp,
            actions: [
              FilledButton(
                onPressed: () => goOver<void>(
                  context,
                  NewCollectionScreen(
                    onMade: (id) => setState(() => _collection = id),
                  ),
                ),
                child: Text(t.startCollection),
              ),
            ],
          ),
        );
      }
      final card = cards.firstWhere(
        (each) => each.row.id == _collection,
        orElse: () => cards.first,
      );
      return _Form(
        card: card,
        cards: cards,
        edit: widget.edit,
        like: widget.like,
        code: widget.code,
        title: widget.title,
        onOpen: widget.onOpen,
        onCollection: (id) => setState(() => _collection = id),
      );
    },
  );
}

class _Form extends StatefulWidget {
  const _Form({
    required this.card,
    required this.cards,
    required this.edit,
    required this.like,
    required this.code,
    required this.title,
    required this.onOpen,
    required this.onCollection,
  });
  final CollectionCard card;
  final List<CollectionCard> cards;
  final ThingDetails? edit;
  final Map<String, Object?> like;
  final String? code;
  final String title;
  final ValueChanged<String>? onOpen;
  final ValueChanged<String> onCollection;

  @override
  State<_Form> createState() => _FormState();
}

typedef _Fit = ({
  Map<String, Object?> values,
  Map<String, Object?> copyValues,
  String? condition,
  Map<String, String> problems,
  List<String> lost,
});

class _FormState extends State<_Form> {
  late Map<String, Object?> _values;
  final _problems = <String, String>{};
  final _guesses = <String>{};

  /// A field gets a new number when its value did not come from the keyboard.
  final _versions = <String, int>{};
  final _photos = <Uint8List>[];
  bool _wanted = false;
  int _copies = 1;
  String? _condition;
  Money? _paid;
  String? _paidProblem;
  String? _acquired;
  String? _location;
  String _locationName = '';
  Map<String, Object?> _copyValues = {};
  String _notes = '';
  int _round = 0;
  bool _changed = false;
  bool _saving = false;
  final _scroll = ScrollController();

  TypeDef get _type => widget.card.type;
  String get _collection => widget.card.row.id;
  bool get _isNew => widget.edit == null;

  @override
  void initState() {
    super.initState();
    _values = {...?widget.edit?.values, ...widget.like};
    if (widget.title.isNotEmpty) {
      _values[_type.title] ??= _type
          .thingField(_type.title)
          ?.convert(widget.title);
    }
    final code = widget.code;
    if (code != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _useCode(code));
    }
  }

  @override
  void didUpdateWidget(_Form oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.card;
    if (!_isNew || before.row.id == widget.card.row.id) return;
    if (before.type.id != _type.id) _moveTo(before.type, _type);
  }

  Future<void> _selectCollection() async {
    final t = context.t;
    final id = await choose<String>(
      context,
      title: t.collections,
      choices: [
        for (final each in widget.cards)
          Choice(
            each.row.id,
            each.row.name,
            icon: typeIcon(each.type.icon),
            on: each.row.id == _collection,
          ),
      ],
    );
    if (id == null || id == _collection || !mounted) return;
    final next = widget.cards.firstWhere((each) => each.row.id == id);
    final isOtherType = next.type.id != _type.id;
    if (isOtherType) {
      final lost = _fit(_type, next.type).lost;
      if (lost.isNotEmpty) {
        final yes = await confirm(
          context,
          title: t.changeCollectionTitle(name: next.row.name),
          text: t.changeCollectionHelp(lost: lost.join('\n')),
          yes: t.changeCollection,
        );
        if (!yes || !mounted) return;
      }
    }
    widget.onCollection(id);
    await WidgetsBinding.instance.endOfFrame;
    // The sources of the new type can know the code.
    final code = widget.code;
    if (mounted &&
        isOtherType &&
        code != null &&
        _values[_type.title] == null) {
      await _useCode(code);
    }
  }

  /// The values that [next] has a place for, and the ones that it has not.
  _Fit _fit(TypeDef before, TypeDef next) {
    final required = context.t.required;
    final values = <String, Object?>{};
    final copyValues = <String, Object?>{};
    final problems = <String, String>{};
    final lost = <String>[];
    final hasTitle = displayText(_values[before.title]).isNotEmpty;
    final code = codeFieldOf(before);

    bool isOpen(FieldDef? field) =>
        field != null && !field.hidden && !field.isCalculated;
    // The form does not show a hidden value, so the user cannot miss it.
    void lose(FieldDef? field, Object value) {
      if (isOpen(field)) lost.add('${field!.label}: ${field.display(value)}');
    }

    for (final MapEntry(:key, :value) in _values.entries) {
      if (value == null) continue;
      final isTitle = key == before.title;
      final target = isTitle
          ? next.title
          : key == code && next.thingField(key) == null
          ? codeFieldOf(next)
          : key;
      final field = next.thingField(target);
      final fits = isTitle
          ? field?.convert(value)
          : target == next.title && hasTitle
          ? null
          : field?.problemWith(value) == null
          ? value
          : null;
      if (isOpen(field) && fits != null) {
        values[target!] = fits;
      } else {
        lose(before.thingField(key), value);
      }
    }
    for (final MapEntry(:key, :value) in _copyValues.entries) {
      if (value == null) continue;
      final field = next.copyField(key);
      if (isOpen(field) && field!.problemWith(value) == null) {
        copyValues[key] = value;
      } else {
        lose(before.copyField(key), value);
      }
    }
    final condition = _condition;
    final keepsCondition =
        condition == null ||
        next.conditions.isEmpty ||
        next.conditions.contains(condition);
    if (!keepsCondition) lost.add('${context.t.condition}: $condition');
    // A text that is not a value is still a text of the user.
    for (final MapEntry(:key, :value) in _problems.entries) {
      final was = before.thingField(key) ?? before.copyField(key);
      if (value == required) continue;
      final now = before.thingField(key) == null
          ? next.copyField(key)
          : next.thingField(key);
      if (was == null || isOpen(now) && now!.kind == was.kind) {
        problems[key] = value;
      } else {
        lost.add(was.label);
      }
    }
    return (
      values: values,
      copyValues: copyValues,
      condition: keepsCondition ? condition : null,
      problems: problems,
      lost: lost,
    );
  }

  void _moveTo(TypeDef before, TypeDef next) {
    final fit = _fit(before, next);
    for (final (old, now) in [
      (_values, fit.values),
      (_copyValues, fit.copyValues),
    ]) {
      for (final key in {...old.keys, ...now.keys, ..._problems.keys}) {
        if (fit.problems.containsKey(key) ||
            old[key] == now[key] && old[key] != null) {
          continue;
        }
        _versions[key] = (_versions[key] ?? 0) + 1;
      }
    }
    _values = fit.values;
    _copyValues = fit.copyValues;
    _condition = fit.condition;
    _problems
      ..clear()
      ..addAll(fit.problems);
    if (_guesses.contains(before.title)) _guesses.add(next.title);
    _guesses.removeWhere((key) => !_values.containsKey(key));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Changes the form. Back asks first after this.
  void _edit(VoidCallback change) => setState(() {
    _changed = true;
    change();
  });

  void _put(String key, Object? value, {bool guess = false}) {
    _values[key] = value;
    _problems.remove(key);
    _versions[key] = (_versions[key] ?? 0) + 1;
    guess ? _guesses.add(key) : _guesses.remove(key);
    _changed = true;
  }

  /// Fills the form. It asks before it replaces a value of the user.
  Future<void> _fill(Map<String, Object?> found, {bool guess = false}) async {
    final t = context.t;
    final conflicts = [
      for (final MapEntry(:key, :value) in found.entries)
        if (_type.thingField(key) case final FieldDef field
            when _values[key] != null &&
                displayText(_values[key]) != displayText(value))
          field,
    ];
    var replace = false;
    if (conflicts.isNotEmpty) {
      replace = await confirm(
        context,
        title: t.replaceTitle,
        text: [
          for (final field in conflicts)
            '${field.label}: ${field.display(_values[field.key])} → '
                '${field.display(found[field.key])}',
        ].join('\n'),
        yes: t.replace,
        no: t.keepMine,
      );
      if (!mounted) return;
    }
    setState(() {
      for (final MapEntry(:key, :value) in found.entries) {
        final field = _type.thingField(key);
        if (field == null || field.isCalculated || value == null) continue;
        if (_values[key] == null || replace) _put(key, value, guess: guess);
      }
    });
  }

  Future<void> _useCode(String code) async {
    final key = codeFieldOf(_type);
    if (key != null) {
      await _fill({key: code});
      if (!mounted) return;
    }
    if (_type.lookups.any((each) => each.barcode != null)) {
      await _online(code: code);
    } else if (key == null) {
      tell(context, context.t.scannedNoField(code: code));
    }
  }

  Future<void> _online({String? text, String? code}) async {
    final pick = await searchOnline(
      context,
      _type,
      text: text ?? displayText(_values[_type.title]),
      code: code,
    );
    if (pick == null || !mounted) return;
    final result = pick.result;
    if (result == null) {
      if (_values[_type.title] == null && pick.text.isNotEmpty) {
        await _fill({_type.title: pick.text});
      }
      return;
    }
    final picture = pick.picture;
    if (picture != null) _edit(() => _photos.add(picture));
    await _fill(result.values);
  }

  Future<void> _addPhotos() async {
    final photos = await askPhotos(context);
    if (photos.isEmpty || !mounted) return;
    _edit(() => _photos.addAll(photos));
  }

  /// Reads the text of a photo on this device and searches with it.
  Future<void> _readPhoto() async {
    final t = context.t;
    if (_photos.isEmpty) await _addPhotos();
    if (_photos.isEmpty || !mounted) return;
    final lines = await withProgress(
      context,
      t.readingPhoto,
      (_, _) => TextReader.read(_photos.last),
      canStop: false,
    );
    if (lines == null || !mounted) return;
    if (lines.isEmpty) return tell(context, t.noTextInPhoto);
    final text = await showDialog<String>(
      context: context,
      builder: (_) => _LinesDialog(lines),
    );
    if (text == null || text.isEmpty || !mounted) return;
    if (_type.lookups.isEmpty) {
      await _fill({_type.title: text});
    } else {
      await _online(text: text);
    }
  }

  Future<void> _askAi() async {
    final t = context.t;
    final app = context.app;
    if (_photos.isEmpty) await _addPhotos();
    if (_photos.isEmpty || !mounted) return;
    final yes = await confirm(
      context,
      title: t.aiTitle,
      text: t.aiSends(place: AiClient.placeOf(app.settings)),
      yes: t.send,
    );
    if (!yes || !mounted) return;
    final found = await withProgress(
      context,
      t.aiAsks,
      (_, _) => AiClient(app.settings, app.secrets).fill(_type, _photos.last),
      canStop: false,
    );
    if (found == null || !mounted) return;
    if (found.isEmpty) return tell(context, t.aiNothing);
    await _fill(found, guess: true);
  }

  /// A wanted item has no copy, so a wrong text in the facts of the copy goes
  /// away with the fields.
  void _forgetCopyProblems() {
    _paidProblem = null;
    _problems.remove('*acquired');
    for (final field in _type.copyFields) {
      _problems.remove(field.key);
    }
  }

  Future<bool> _check() async {
    final t = context.t;
    final problems = <String, String>{
      for (final field in [
        ..._type.visibleThingFields,
        if (_isNew && !_wanted) ..._type.visibleCopyFields,
      ])
        if (field.required &&
            !field.isCalculated &&
            (_values[field.key] ?? _copyValues[field.key]) == null)
          field.key: t.required,
    };
    if (_type.titleOf(_values).isEmpty) {
      problems.putIfAbsent(_type.title, () => t.required);
    }
    if (problems.isNotEmpty || _problems.isNotEmpty || _paidProblem != null) {
      setState(
        () => problems.forEach((k, v) => _problems.putIfAbsent(k, () => v)),
      );
      tell(context, t.checkFields);
      return false;
    }
    return true;
  }

  Map<String, Object?> get _copyFields => {
    'condition': ?_condition,
    'paid': ?_paid?.toJson(),
    'acquired': ?_acquired,
    'location': ?_location,
    if (_notes.isNotEmpty) 'notes': _notes,
    for (final MapEntry(:key, :value) in _copyValues.entries) 'v:$key': ?value,
  };

  Future<void> _save({bool another = false}) async {
    if (_saving || !await _check() || !mounted) return;
    final t = context.t;
    final app = context.app;
    final library = app.library;
    final edit = widget.edit;
    setState(() => _saving = true);
    try {
      String id;
      if (edit != null) {
        id = edit.row.id;
        await library.editThing(id, {
          for (final MapEntry(:key, :value) in _values.entries)
            if (displayText(value) != displayText(edit.values[key])) key: value,
        });
      } else {
        final same = await library.duplicatesOf(_collection, _values);
        if (!mounted) return;
        final answer = same.isEmpty ? _Same.addNew : await _askSame(same.first);
        if (answer == null || !mounted) return;
        if (answer == _Same.addCopy) {
          id = same.first.id;
          for (var i = 0; i < _copies; i++) {
            await library.addCopy(id, fields: _copyFields);
          }
        } else {
          id = await library.addThing(
            _collection,
            {for (final MapEntry(:key, :value) in _values.entries) key: ?value},
            copies: _wanted ? 0 : _copies,
            wanted: _wanted,
            copyFields: _copyFields,
          );
        }
        app.settings.lastCollection = _collection;
        if (!mounted) return;
        await savePhotos(context, id, RecordKind.thing, _photos);
      }
      if (!mounted) return;
      if (another) {
        tell(context, t.savedOne(title: _type.titleOf(_values)));
        _next();
        return;
      }
      _changed = false;
      Navigator.pop(context);
      widget.onOpen?.call(id);
    } on Object catch (error) {
      if (mounted) await showProblem(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Starts the next item, and keeps the fields that the type names.
  void _next() {
    final keep = _type.carryOver.toSet();
    setState(() {
      _values = carriedValues(_type, _values);
      _copyValues = {
        for (final key in keep)
          if (_copyValues[key] != null) key: _copyValues[key],
      };
      _problems.clear();
      _guesses.clear();
      _photos.clear();
      _copies = 1;
      _notes = '';
      _paid = null;
      _paidProblem = null;
      _round++;
      _changed = false;
    });
    _scroll.jumpTo(0);
  }

  Future<_Same?> _askSame(ThingRow same) async {
    final t = context.t;
    final copies = (await context.library.copiesOf(same.id)).length;
    if (!mounted) return null;
    return choose<_Same>(
      context,
      title: t.sameTitle,
      text: t.sameHelp(title: same.title, n: copies),
      choices: [
        if (!_wanted)
          Choice(_Same.addCopy, t.sameCopy, icon: Icons.filter_none),
        Choice(_Same.addNew, t.sameNew, icon: Icons.add),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final mac = context.theme.platform == TargetPlatform.macOS;
    final shown = _type.calculate(_values);
    return PopScope(
      canPop: !_changed,
      onPopInvokedWithResult: (popped, _) async {
        if (popped) return;
        final navigator = Navigator.of(context);
        if (await confirm(
          context,
          title: t.discardTitle,
          yes: t.discard,
          no: t.keepEditing,
        )) {
          _changed = false;
          navigator.pop();
        }
      },
      child: CallbackShortcuts(
        bindings: {
          SingleActivator(LogicalKeyboardKey.keyS, meta: mac, control: !mac):
              _save,
          SingleActivator(
            LogicalKeyboardKey.enter,
            meta: mac,
            control: !mac,
          ): () =>
              _save(another: _isNew),
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(_isNew ? t.addItem : t.editAll),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(t.save),
                ),
              ),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, box) {
              final side = ((box.maxWidth - 640) / 2).clamp(16.0, 10000.0);
              return SingleChildScrollView(
                controller: _scroll,
                padding: EdgeInsets.fromLTRB(side, 8, side, 96),
                child: FocusTraversalGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_isNew) ..._start(),
                      for (final field in _type.visibleThingFields)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: FieldEditor(
                            key: ValueKey((
                              field.key,
                              _versions[field.key] ?? 0,
                              _round,
                            )),
                            field: field,
                            value: shown[field.key],
                            problem: _problems[field.key],
                            isGuess: _guesses.contains(field.key),
                            collectionId: _collection,
                            onSubmitted: () =>
                                FocusScope.of(context).nextFocus(),
                            onChanged: (value, problem) => _edit(() {
                              _values[field.key] = value;
                              _guesses.remove(field.key);
                              problem == null
                                  ? _problems.remove(field.key)
                                  : _problems[field.key] = problem;
                            }),
                          ),
                        ),
                      if (_isNew) ..._copyPart(),
                      if (_isNew) ...[
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton(
                              onPressed: _saving ? null : _save,
                              child: Text(t.save),
                            ),
                            OutlinedButton(
                              onPressed: _saving
                                  ? null
                                  : () => _save(another: true),
                              child: Text(t.saveAnother),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _start() {
    final t = context.t;
    final aiOn = context.app.settings.aiProvider != 'off';
    return [
      if (widget.cards.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ActionChip(
            avatar: Icon(typeIcon(_type.icon), size: 18),
            label: Text(widget.card.row.name),
            onPressed: _selectCollection,
          ),
        ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (_type.lookups.isNotEmpty)
            OutlinedButton.icon(
              onPressed: _online,
              icon: const Icon(Icons.travel_explore),
              label: Text(t.searchOnline),
            ),
          OutlinedButton.icon(
            onPressed: () async {
              final code = await scanCode(context);
              if (code != null && mounted) await _useCode(code);
            },
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(t.scan),
          ),
          OutlinedButton.icon(
            onPressed: () => goOver<void>(
              context,
              BatchScreen(collectionId: _collection, type: _type),
            ),
            icon: const Icon(Icons.burst_mode_outlined),
            label: Text(t.scanMany),
          ),
          OutlinedButton.icon(
            onPressed: _readPhoto,
            icon: const Icon(Icons.document_scanner_outlined),
            label: Text(t.readPhoto),
          ),
          if (aiOn)
            OutlinedButton.icon(
              onPressed: _askAi,
              icon: const Icon(Icons.auto_awesome_outlined),
              label: Text(t.askAi),
            ),
        ],
      ),
      const SizedBox(height: 16),
      SizedBox(
        height: 96,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final (i, photo) in _photos.indexed)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Image.memory(
                        photo,
                        height: 96,
                        cacheHeight: 288,
                        semanticLabel: t.photoOf(
                          n: i + 1,
                          total: _photos.length,
                        ),
                        errorBuilder: (_, _, _) => const SizedBox(
                          width: 72,
                          height: 96,
                          child: Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: IconButton(
                        tooltip: t.remove,
                        style: IconButton.styleFrom(
                          backgroundColor: context.colors.surface,
                        ),
                        iconSize: 16,
                        icon: const Icon(Icons.close),
                        onPressed: () => _edit(() => _photos.removeAt(i)),
                      ),
                    ),
                  ],
                ),
              ),
            Semantics(
              button: true,
              label: t.addPhoto,
              excludeSemantics: true,
              child: InkWell(
                onTap: _addPhotos,
                child: const SizedBox(
                  width: 72,
                  child: Slot(owned: false, icon: Icons.add_a_photo_outlined),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
    ];
  }

  List<Widget> _copyPart() {
    final t = context.t;
    Widget gap(Widget child) =>
        Padding(padding: const EdgeInsets.only(bottom: 16), child: child);
    return [
      Heading(t.yourCopy),
      gap(
        Sideways(
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, label: Text(t.iOwnIt)),
              ButtonSegment(value: true, label: Text(t.iWantIt)),
            ],
            selected: {_wanted},
            onSelectionChanged: (now) => _edit(() {
              _wanted = now.single;
              if (_wanted) _forgetCopyProblems();
            }),
          ),
        ),
      ),
      if (!_wanted) ...[
        gap(
          Row(
            children: [
              Expanded(child: Text(t.copies)),
              IconButton(
                tooltip: t.fewer,
                icon: const Icon(Icons.remove),
                onPressed: _copies > 1 ? () => _edit(() => _copies--) : null,
              ),
              Text('$_copies', style: context.letters.titleMedium),
              IconButton(
                tooltip: t.oneMore,
                icon: const Icon(Icons.add),
                onPressed: _copies < 99 ? () => _edit(() => _copies++) : null,
              ),
            ],
          ),
        ),
        FactRow(
          label: t.condition,
          text: _condition ?? t.notSet,
          onTap: () async {
            final picked = await askCondition(context, _type, _condition);
            if (picked != null) _edit(() => _condition = picked.$1);
          },
        ),
        FactRow(
          label: t.location,
          text: _location == null ? t.notSet : _locationName,
          onTap: () async {
            final library = context.library;
            final picked = await askLocation(context, now: _location);
            if (picked == null) return;
            final path = Library.pathOf(picked.$1, await library.locations());
            _edit(() {
              _location = picked.$1;
              _locationName = path.join(' / ');
            });
          },
        ),
        const SizedBox(height: 8),
        gap(
          MoneyField(
            key: ValueKey(('paid', _round)),
            label: t.pricePaid,
            value: _paid,
            onChanged: (money, problem) => _edit(() {
              _paid = money;
              _paidProblem = problem;
            }),
          ),
        ),
        gap(
          FieldEditor(
            key: ValueKey(('acquired', _round)),
            field: FieldDef(
              key: 'acquired',
              label: t.acquired,
              kind: FieldKind.date,
            ),
            value: _acquired,
            problem: _problems['*acquired'],
            onChanged: (value, problem) => _edit(() {
              _acquired = value as String?;
              problem == null
                  ? _problems.remove('*acquired')
                  : _problems['*acquired'] = problem;
            }),
          ),
        ),
        for (final field in _type.visibleCopyFields)
          if (!field.isCalculated)
            gap(
              FieldEditor(
                key: ValueKey((
                  'copy',
                  field.key,
                  _versions[field.key] ?? 0,
                  _round,
                )),
                field: field,
                value: _copyValues[field.key],
                problem: _problems[field.key],
                collectionId: _collection,
                onCopy: true,
                onChanged: (value, problem) => _edit(() {
                  _copyValues[field.key] = value;
                  problem == null
                      ? _problems.remove(field.key)
                      : _problems[field.key] = problem;
                }),
              ),
            ),
        gap(
          TextFormField(
            key: ValueKey(('notes', _round)),
            initialValue: _notes,
            minLines: 2,
            maxLines: 8,
            maxLength: maxLongText,
            decoration: InputDecoration(labelText: t.notes, counterText: ''),
            onChanged: (text) => _edit(() => _notes = text.trim()),
          ),
        ),
      ],
      if (!isPhone)
        Text(
          t.formKeys(
            key: context.theme.platform == TargetPlatform.macOS ? '⌘' : 'Ctrl',
          ),
          style: context.quiet,
        ),
    ];
  }
}

enum _Same { addCopy, addNew }

/// The lines that the app read in a photo. A tap adds a line to the search.
class _LinesDialog extends StatefulWidget {
  const _LinesDialog(this.lines);
  final List<String> lines;

  @override
  State<_LinesDialog> createState() => _LinesDialogState();
}

class _LinesDialogState extends State<_LinesDialog> {
  final _picked = <int>[0];

  String get _text => _picked.map((i) => widget.lines[i]).join(' ');

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return AlertDialog(
      title: Text(t.textInPhoto),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.textInPhotoHelp, style: context.quiet),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (i, line) in widget.lines.take(40).indexed)
                    FilterChip(
                      label: Text(line),
                      selected: _picked.contains(i),
                      onSelected: (on) => setState(
                        () => on ? _picked.add(i) : _picked.remove(i),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(_text, style: context.letters.titleMedium),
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
          onPressed: _picked.isEmpty
              ? null
              : () => Navigator.pop(context, _text),
          child: Text(t.useThis),
        ),
      ],
    );
  }
}
