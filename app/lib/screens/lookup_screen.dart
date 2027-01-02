import 'dart:typed_data';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/services.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/camera.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'keys_screen.dart';

/// What the user took from an online source.
class LookupPick {
  const LookupPick({this.result, this.picture, this.text = '', this.code});
  final LookupResult? result;
  final Uint8List? picture;

  /// The search text. It stays when the source finds nothing.
  final String text;
  final String? code;
}

/// Asks before a type contacts a host for the first time.
Future<bool> permitHosts(
  BuildContext context,
  TypeDef type,
  Set<String> hosts,
) async {
  final settings = context.app.settings;
  final known = settings.hostsOf(type.id);
  final fresh = hosts.difference(known);
  if (fresh.isEmpty) return true;
  final t = context.t;
  final yes = await confirm(
    context,
    title: t.contactTitle,
    text: t.contactHelp(type: type.name, hosts: fresh.join('\n')),
    yes: t.permit,
  );
  if (yes) settings.permitHosts(type.id, {...known, ...fresh});
  return yes;
}

/// Opens the search in the online source of a type.
Future<LookupPick?> searchOnline(
  BuildContext context,
  TypeDef type, {
  String text = '',
  String? code,
}) => goOver<LookupPick>(
  context,
  LookupScreen(type: type, text: text, code: code),
);

class LookupScreen extends StatefulWidget {
  const LookupScreen({
    super.key,
    required this.type,
    this.text = '',
    this.code,
  });
  final TypeDef type;
  final String text;
  final String? code;

  @override
  State<LookupScreen> createState() => _LookupScreenState();
}

class _LookupScreenState extends State<LookupScreen> {
  late final _text = TextEditingController(text: widget.text);
  late LookupDef _source = widget.type.lookups.firstWhere(
    (each) => widget.code == null || each.barcode != null,
    orElse: () => widget.type.lookups.first,
  );
  late String? _code = widget.code;

  /// The results, with the source that gave them.
  (LookupDef, List<LookupResult>)? _found;
  Object? _problem;
  bool _busy = false;
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_code != null || _text.text.trim().isNotEmpty) _search();
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Searches in another source, if the user permits its hosts.
  Future<void> _select(LookupDef source) async {
    if (!await permitHosts(context, widget.type, source.hosts)) return;
    if (!mounted) return;
    setState(() => _source = source);
    await _search();
  }

  Future<void> _search() async {
    final text = _text.text.trim();
    final code = _code;
    final source = _source;
    if (text.isEmpty && code == null) return;
    if (!await permitHosts(context, widget.type, source.hosts)) return;
    if (!mounted) return;
    final turn = ++_turn;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final lookup = context.app.lookup;
    try {
      final found = code != null && source.barcode != null
          ? await lookup.barcode(widget.type, code, from: source)
          : await lookup.search(widget.type, text, from: source);
      if (!mounted || turn != _turn) return;
      setState(() => _found = (source, found));
    } on Object catch (error) {
      if (!mounted || turn != _turn) return;
      setState(() {
        _problem = error;
        _found = null;
      });
    } finally {
      if (mounted && turn == _turn) setState(() => _busy = false);
    }
  }

  void _manual() =>
      Navigator.pop(context, LookupPick(text: _text.text.trim(), code: _code));

  Future<void> _open(LookupDef source, LookupResult result) async {
    final pick = await showDialog<LookupPick>(
      context: context,
      builder: (_) => _ResultDialog(widget.type, source, result),
    );
    if (pick == null || !mounted) return;
    Navigator.pop(
      context,
      LookupPick(
        result: pick.result,
        picture: pick.picture,
        text: _text.text.trim(),
        code: _code,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final found = _found;
    final problem = _problem;
    final needsKey =
        problem is LookupException &&
        (problem.problem == LookupProblem.needsKey ||
            problem.problem == LookupProblem.keyRefused);
    return Scaffold(
      appBar: AppBar(title: Text(t.searchOnline)),
      body: PageBody(
        children: [
          TextField(
            controller: _text,
            autofocus: _code == null && widget.text.isEmpty,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: t.searchSource(source: _source.source),
              suffixIcon: IconButton(
                tooltip: t.search,
                icon: const Icon(Icons.arrow_forward),
                onPressed: () {
                  _code = null;
                  _search();
                },
              ),
            ),
            onSubmitted: (_) {
              _code = null;
              _search();
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              if (widget.type.lookups.length > 1)
                for (final each in widget.type.lookups)
                  ChoiceChip(
                    label: Text(each.source),
                    selected: each == _source,
                    onSelected: (_) => _select(each),
                  ),
              if (_source.barcode != null)
                ActionChip(
                  avatar: const Icon(Icons.qr_code_scanner, size: 18),
                  label: Text(_code ?? t.scan),
                  onPressed: () async {
                    final code = await scanCode(context);
                    if (code == null) return;
                    _code = code;
                    await _search();
                  },
                ),
            ],
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: LinearProgressIndicator(),
            ),
          if (problem != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(problemText(t, problem)),
            ),
          if (needsKey)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => go<void>(context, const KeysScreen()),
                child: Text(t.addKey),
              ),
            ),
          if (found != null && found.$2.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(t.lookupNotFound),
            ),
          for (final result in found?.$2 ?? const <LookupResult>[])
            ListTile(
              title: Text(result.name),
              subtitle: _line(result).isEmpty ? null : Text(_line(result)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(found!.$1, result),
            ),
          const SizedBox(height: 16),
          OutlinedButton(onPressed: _manual, child: Text(t.typeItYourself)),
          const SizedBox(height: 16),
          SourceCredit(found?.$1 ?? _source),
        ],
      ),
    );
  }

  String _line(LookupResult result) => [
    ?result.number,
    ?result.variant,
    for (final key in [widget.type.subtitle, widget.type.badge])
      if (key != null)
        widget.type.thingField(key)?.display(result.values[key]) ?? '',
  ].where((each) => each.isNotEmpty).toSet().join(' · ');
}

/// The credit that a source needs next to its data.
class SourceCredit extends StatelessWidget {
  const SourceCredit(this.source, {super.key});
  final LookupDef source;

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(source.credit, style: context.quiet),
      TextButton(
        onPressed: () => openLink(context, Uri.parse(source.site)),
        child: Text(source.source),
      ),
    ],
  );
}

class _ResultDialog extends StatefulWidget {
  const _ResultDialog(this.type, this.source, this.result);
  final TypeDef type;
  final LookupDef source;
  final LookupResult result;

  @override
  State<_ResultDialog> createState() => _ResultDialogState();
}

class _ResultDialogState extends State<_ResultDialog> {
  late LookupResult _result = widget.result;
  Uint8List? _picture;
  bool _keepPicture = false;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final Services app = context.app;
    try {
      if (widget.source.detail != null) {
        final full = await app.lookup.detail(
          widget.type,
          widget.result,
          from: widget.source,
        );
        if (!mounted) return;
        setState(() => _result = full);
      }
    } on Exception {
      // The short result is still good.
    }
    if (mounted) setState(() => _busy = false);
    final image = _result.image;
    if (image == null) return;
    try {
      final bytes = await app.lookup.picture(widget.source, image);
      if (mounted) setState(() => _picture = bytes);
    } on Exception {
      // A result without its picture is still good.
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final values = widget.type.calculate(_result.values);
    return AlertDialog(
      title: Text(_result.name),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_picture != null) ...[
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: Image.memory(
                      _picture!,
                      cacheHeight: 660,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(t.keepPicture),
                  subtitle: Text(t.keepPictureHelp),
                  value: _keepPicture,
                  onChanged: (on) => setState(() => _keepPicture = on!),
                ),
              ],
              if (_busy) const LinearProgressIndicator(),
              for (final field in widget.type.visibleThingFields)
                if (field.display(values[field.key]).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(field.label, style: context.quiet),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(field.display(values[field.key])),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: 8),
              Text(widget.source.credit, style: context.quiet),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.back),
        ),
        FilledButton(
          onPressed: _busy
              ? null
              : () => Navigator.pop(
                  context,
                  LookupPick(
                    result: _result,
                    picture: _keepPicture ? _picture : null,
                  ),
                ),
          child: Text(t.useThis),
        ),
      ],
    );
  }
}
