import 'package:flutter/services.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../theme.dart';
import 'ask.dart';
import 'parts.dart';
import 'scope.dart';

/// Tells the form the new value, or why the text is not a value.
typedef FieldChanged = void Function(Object? value, String? problem);

/// The control for one field of a type.
///
/// Give it a new key to show a value that did not come from the user.
class FieldEditor extends StatelessWidget {
  const FieldEditor({
    super.key,
    required this.field,
    required this.value,
    required this.onChanged,
    this.problem,
    this.collectionId,
    this.onCopy = false,
    this.autofocus = false,
    this.isGuess = false,
    this.onSubmitted,
    this.suffix,
  });

  final FieldDef field;
  final Object? value;
  final FieldChanged onChanged;
  final String? problem;

  /// Gives suggestions from the other items of this collection.
  final String? collectionId;
  final bool onCopy;
  final bool autofocus;

  /// The AI gave this value, and the user did not confirm it yet.
  final bool isGuess;
  final VoidCallback? onSubmitted;
  final Widget? suffix;

  String get _label => field.required ? '${field.label} *' : field.label;

  InputDecoration _decoration(BuildContext context, {Widget? suffix}) =>
      InputDecoration(
        labelText: _label,
        helperText: isGuess ? context.t.guess : field.help,
        helperMaxLines: 3,
        errorText: problem,
        errorMaxLines: 3,
        suffixText: field.unit,
        suffixIcon: suffix ?? this.suffix,
      );

  @override
  Widget build(BuildContext context) {
    final options = field.options;
    return switch (field.kind) {
      FieldKind.yesNo => _Group(
        label: _label,
        help: isGuess ? context.t.guess : field.help,
        problem: problem,
        child: Sideways(
          child: SegmentedButton<bool?>(
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: true, label: Text(context.t.yes)),
              ButtonSegment(value: false, label: Text(context.t.no)),
            ],
            selected: {if (value is bool) value as bool},
            onSelectionChanged: (now) => onChanged(now.firstOrNull, null),
          ),
        ),
      ),
      FieldKind.rating => _Group(
        label: _label,
        help: isGuess ? context.t.guess : field.help,
        problem: problem,
        child: RatingStars(
          value: value is int ? value! as int : 0,
          onChanged: (stars) => onChanged(stars == 0 ? null : stars, null),
        ),
      ),
      FieldKind.choice => _Tapped(
        decoration: _decoration(
          context,
          suffix: value == null
              ? const Icon(Icons.arrow_drop_down)
              : IconButton(
                  icon: const Icon(Icons.clear),
                  tooltip: context.t.clear,
                  onPressed: () => onChanged(null, null),
                ),
        ),
        text: displayText(value),
        onTap: () async {
          final picked = await pickOptions(
            context,
            title: field.label,
            options: options,
            selected: {if (value != null) displayText(value)},
          );
          if (picked != null) onChanged(picked.firstOrNull, null);
        },
      ),
      FieldKind.multiChoice => _Tapped(
        decoration: _decoration(
          context,
          suffix: const Icon(Icons.arrow_drop_down),
        ),
        text: displayText(value),
        onTap: () async {
          final picked = await pickOptions(
            context,
            title: field.label,
            options: options,
            many: true,
            selected: {
              if (value case final List<Object?> list) ...list.map(displayText),
            },
          );
          if (picked != null) {
            onChanged(picked.isEmpty ? null : picked.toList(), null);
          }
        },
      ),
      FieldKind.calculated => _Tapped(
        decoration: _decoration(context, suffix: const Icon(Icons.functions)),
        text: displayText(value),
        onTap: null,
      ),
      _ => _TextEditor(this),
    };
  }
}

class _Group extends StatelessWidget {
  const _Group({
    required this.label,
    required this.child,
    this.help,
    this.problem,
  });
  final String label;
  final String? help;
  final String? problem;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Text(label, style: context.quiet)),
        const SizedBox(height: 4),
        child,
        if (problem ?? help case final String text)
          Text(
            text,
            style: context.letters.bodySmall!.copyWith(
              color: problem == null
                  ? context.colors.onSurfaceVariant
                  : context.colors.error,
            ),
          ),
      ],
    ),
  );
}

class _Tapped extends StatefulWidget {
  const _Tapped({
    required this.decoration,
    required this.text,
    required this.onTap,
  });
  final InputDecoration decoration;
  final String text;
  final VoidCallback? onTap;

  @override
  State<_Tapped> createState() => _TappedState();
}

class _TappedState extends State<_Tapped> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: widget.onTap != null,
    label: widget.decoration.labelText,
    value: widget.text,
    child: InkWell(
      onTap: widget.onTap,
      onFocusChange: (now) => setState(() => _focused = now),
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        isEmpty: widget.text.isEmpty,
        isFocused: _focused,
        decoration: widget.decoration,
        child: widget.text.isEmpty
            ? null
            : ExcludeSemantics(child: Text(widget.text)),
      ),
    ),
  );
}

/// The control for text, numbers, dates, and links.
class _TextEditor extends StatefulWidget {
  const _TextEditor(this.editor);
  final FieldEditor editor;

  @override
  State<_TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<_TextEditor> {
  late final _text = TextEditingController(
    text: displayText(widget.editor.value),
  );
  final _focus = FocusNode();

  FieldEditor get _editor => widget.editor;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed(String typed) {
    final field = _editor.field;
    final text = field.kind == FieldKind.longText ? typed : typed.trim();
    if (text.trim().isEmpty) return _editor.onChanged(null, null);
    final Object raw =
        field.kind == FieldKind.link &&
            !text.contains('://') &&
            text.contains('.')
        ? 'https://$text'
        : text;
    final value = field.convert(raw);
    if (value != null) return _editor.onChanged(value, null);
    final problem = switch (field.kind) {
      FieldKind.number =>
        num.tryParse(text.replaceFirst(',', '.')) == null
            ? field.problemWith(text)
            : field.problemWith(num.parse(text.replaceFirst(',', '.'))),
      _ => field.problemWith(text),
    };
    _editor.onChanged(null, problem ?? context.t.wrongValue);
  }

  @override
  Widget build(BuildContext context) {
    final field = _editor.field;
    final isLong = field.kind == FieldKind.longText;
    final isDate = field.kind == FieldKind.date;
    Widget box(FocusNode focus, VoidCallback? onSubmitted) => TextField(
      controller: _text,
      focusNode: focus,
      autofocus: _editor.autofocus,
      minLines: isLong ? 3 : 1,
      maxLines: isLong ? 12 : 1,
      keyboardType: switch (field.kind) {
        FieldKind.number => const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        FieldKind.link => TextInputType.url,
        FieldKind.longText => TextInputType.multiline,
        _ => TextInputType.text,
      },
      textCapitalization: field.kind == FieldKind.text || isLong
          ? TextCapitalization.sentences
          : TextCapitalization.none,
      textInputAction: isLong ? null : TextInputAction.next,
      onChanged: _changed,
      onSubmitted: isLong || (_editor.onSubmitted == null)
          ? null
          : (_) {
              onSubmitted?.call();
              _editor.onSubmitted!();
            },
      inputFormatters: [
        LengthLimitingTextInputFormatter(isLong ? maxLongText : maxValueText),
      ],
      decoration: _editor
          ._decoration(
            context,
            suffix: isDate
                ? IconButton(
                    icon: const Icon(Icons.calendar_today_outlined),
                    tooltip: context.t.pickDate,
                    onPressed: () async {
                      final date = await askDate(context, initial: _text.text);
                      if (date == null) return;
                      _text.text = date;
                      _changed(date);
                    },
                  )
                : null,
          )
          .copyWith(hintText: isDate ? context.t.dateHint : null),
    );

    final collection = _editor.collectionId;
    if (field.kind != FieldKind.text || collection == null) {
      return box(_focus, null);
    }
    return LayoutBuilder(
      builder: (context, size) => RawAutocomplete<String>(
        textEditingController: _text,
        focusNode: _focus,
        optionsBuilder: (value) async {
          final typed = value.text.trim();
          if (typed.isEmpty || !_focus.hasFocus) return const [];
          final found = await context.library.suggestions(
            collection,
            field.key,
            typed,
            onCopy: _editor.onCopy,
          );
          return found.where((each) => each != typed);
        },
        onSelected: _changed,
        fieldViewBuilder: (context, _, focus, submit) => box(focus, submit),
        optionsViewBuilder: (context, onSelected, options) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 3,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: size.maxWidth,
                maxHeight: 240,
              ),
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (final (i, each) in options.indexed)
                    ListTile(
                      dense: true,
                      title: Text(each),
                      selected: AutocompleteHighlightedOption.of(context) == i,
                      onTap: () => onSelected(each),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.value, this.onChanged});
  final int value;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    if (onChanged == null) {
      return Semantics(
        label: context.t.stars(n: value),
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= maxRating; i++)
              Icon(
                i <= value ? Icons.star : Icons.star_border,
                size: 18,
                color: context.colors.primary,
              ),
          ],
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= maxRating; i++)
          IconButton(
            tooltip: context.t.stars(n: i),
            isSelected: i <= value,
            icon: const Icon(Icons.star_border),
            selectedIcon: Icon(Icons.star, color: context.colors.primary),
            // A second tap on the same star removes the rating.
            onPressed: () => onChanged!(i == value ? 0 : i),
          ),
      ],
    );
  }
}

/// Lets the user select from the options of a field, with a search.
Future<Set<String>?> pickOptions(
  BuildContext context, {
  required String title,
  required List<String> options,
  Set<String> selected = const {},
  bool many = false,
}) => showDialog<Set<String>>(
  context: context,
  builder: (context) => _OptionsDialog(
    title: title,
    options: options,
    selected: selected,
    many: many,
  ),
);

class _OptionsDialog extends StatefulWidget {
  const _OptionsDialog({
    required this.title,
    required this.options,
    required this.selected,
    required this.many,
  });
  final String title;
  final List<String> options;
  final Set<String> selected;
  final bool many;

  @override
  State<_OptionsDialog> createState() => _OptionsDialogState();
}

class _OptionsDialogState extends State<_OptionsDialog> {
  late final _selected = {...widget.selected};
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final folded = foldText(_search);
    final shown = [
      for (final each in widget.options)
        if (folded.isEmpty || foldText(each).contains(folded)) each,
    ];
    return AlertDialog(
      title: Text(widget.title),
      contentPadding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
      content: SizedBox(
        width: 400,
        height: widget.options.length > 8 ? 480 : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.options.length > 8)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                child: TextField(
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: context.t.search,
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (text) => setState(() => _search = text),
                  onSubmitted: (_) {
                    if (shown.length == 1 && !widget.many) {
                      Navigator.pop(context, {shown.single});
                    }
                  },
                ),
              ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: shown.length,
                itemBuilder: (context, i) {
                  final each = shown[i];
                  if (widget.many) {
                    return CheckboxListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 24,
                      ),
                      title: Text(each),
                      value: _selected.contains(each),
                      onChanged: (on) => setState(
                        () =>
                            on! ? _selected.add(each) : _selected.remove(each),
                      ),
                    );
                  }
                  final isOn = _selected.contains(each);
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                    title: Text(each),
                    selected: isOn,
                    trailing: isOn ? const Icon(Icons.check) : null,
                    onTap: () => Navigator.pop(context, {each}),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t.cancel),
        ),
        if (widget.many)
          FilledButton(
            onPressed: () => Navigator.pop(context, {
              // The order of the type stays.
              for (final each in widget.options)
                if (_selected.contains(each)) each,
            }),
            child: Text(context.t.done),
          ),
      ],
    );
  }
}

/// An amount with its currency.
class MoneyField extends StatefulWidget {
  const MoneyField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.autofocus = false,
  });

  final String label;
  final Money? value;
  final void Function(Money? money, String? problem) onChanged;
  final bool autofocus;

  @override
  State<MoneyField> createState() => _MoneyFieldState();
}

class _MoneyFieldState extends State<MoneyField> {
  late final _text = TextEditingController(
    text: widget.value == null ? '' : moneyText(widget.value!),
  );
  late String _currency =
      widget.value?.currency ?? context.app.settings.currency;
  String? _problem;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _changed() {
    final typed = _text.text.trim();
    final money = typed.isEmpty ? null : parseMoney(typed, _currency);
    setState(
      () => _problem = typed.isNotEmpty && money == null
          ? context.t.wrongAmount
          : null,
    );
    widget.onChanged(money, _problem);
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    autofocus: widget.autofocus,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    onChanged: (_) => _changed(),
    decoration: InputDecoration(
      labelText: widget.label,
      errorText: _problem,
      suffixIcon: TextButton(
        onPressed: () async {
          final code = await askCurrency(context, _currency);
          if (code == null) return;
          _currency = code;
          _changed();
        },
        child: Text(
          _currency,
          semanticsLabel: context.t.currencyIs(code: _currency),
        ),
      ),
    ),
  );
}

const _currencies = [
  'EUR', 'USD', 'GBP', 'JPY', 'CHF', 'CAD', 'AUD', 'NZD', 'SEK', 'NOK', //
  'DKK', 'PLN', 'CZK', 'HUF', 'RON', 'BGN', 'ALL', 'RSD', 'MKD', 'BAM',
  'TRY', 'UAH', 'ISK', 'BRL', 'MXN', 'ARS', 'CLP', 'COP', 'PEN', 'INR',
  'CNY', 'HKD', 'TWD', 'KRW', 'SGD', 'MYR', 'THB', 'IDR', 'PHP', 'VND',
  'AED', 'SAR', 'ILS', 'EGP', 'ZAR', 'NGN', 'KES',
];

Future<String?> askCurrency(BuildContext context, String now) async {
  const other = '...';
  final picked = await pickOptions(
    context,
    title: context.t.currency,
    options: [
      now,
      for (final each in _currencies)
        if (each != now) each,
      other,
    ],
    selected: {now},
  );
  if (picked == null || picked.isEmpty) return null;
  if (picked.first != other) return picked.first;
  if (!context.mounted) return null;
  final typed = await askText(
    context,
    title: context.t.currency,
    help: context.t.currencyHelp,
    problem: (text) =>
        RegExp(r'^[A-Za-z]{3}$').hasMatch(text) ? null : context.t.currencyHelp,
  );
  return typed?.toUpperCase();
}

/// Writes an amount with its currency.
String money(Money money) => '${moneyText(money)} ${money.currency}';

/// Asks for the value of one field. A record with null means an empty field.
///
/// Without [mayBeEmpty] the user can save only a value.
Future<(Object?,)?> askField(
  BuildContext context,
  FieldDef field, {
  Object? value,
  String? collectionId,
  bool onCopy = false,
  bool mayBeEmpty = true,
}) => showDialog<(Object?,)>(
  context: context,
  builder: (_) => _FieldDialog(field, value, collectionId, onCopy, mayBeEmpty),
);

class _FieldDialog extends StatefulWidget {
  const _FieldDialog(
    this.field,
    this.value,
    this.collectionId,
    this.onCopy,
    this.mayBeEmpty,
  );
  final FieldDef field;
  final Object? value;
  final String? collectionId;
  final bool onCopy;
  final bool mayBeEmpty;

  @override
  State<_FieldDialog> createState() => _FieldDialogState();
}

class _FieldDialogState extends State<_FieldDialog> {
  late Object? _value = widget.value;
  String? _problem;

  bool get _canSave =>
      _problem == null &&
      (widget.mayBeEmpty || displayText(_value).trim().isNotEmpty);

  void _save() {
    if (_canSave) Navigator.pop(context, (_value,));
  }

  @override
  Widget build(BuildContext context) => KeepsText(
    changed:
        _problem != null || displayText(_value) != displayText(widget.value),
    child: AlertDialog(
      title: Text(widget.field.label),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 8),
          child: FieldEditor(
            field: widget.field,
            value: _value,
            problem: _problem,
            autofocus: true,
            collectionId: widget.collectionId,
            onCopy: widget.onCopy,
            onSubmitted: _save,
            onChanged: (value, problem) => setState(() {
              _value = value;
              _problem = problem;
            }),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t.cancel),
        ),
        FilledButton(
          onPressed: _canSave ? _save : null,
          child: Text(context.t.save),
        ),
      ],
    ),
  );
}

/// Asks for an amount. A record with null means no amount.
Future<(Money?,)?> askMoney(
  BuildContext context, {
  required String title,
  Money? value,
}) => showDialog<(Money?,)>(
  context: context,
  builder: (_) => _MoneyDialog(title, value),
);

class _MoneyDialog extends StatefulWidget {
  const _MoneyDialog(this.title, this.value);
  final String title;
  final Money? value;

  @override
  State<_MoneyDialog> createState() => _MoneyDialogState();
}

class _MoneyDialogState extends State<_MoneyDialog> {
  late Money? _money = widget.value;
  String? _problem;

  @override
  Widget build(BuildContext context) => KeepsText(
    changed: _problem != null || _money != widget.value,
    child: AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 360,
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: MoneyField(
            label: context.t.amount,
            value: widget.value,
            autofocus: true,
            onChanged: (money, problem) => setState(() {
              _money = money;
              _problem = problem;
            }),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t.cancel),
        ),
        FilledButton(
          onPressed: _problem != null
              ? null
              : () => Navigator.pop(context, (_money,)),
          child: Text(context.t.save),
        ),
      ],
    ),
  );
}
