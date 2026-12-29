import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/camera.dart';
import '../widgets/scope.dart';
import 'add_screen.dart';
import 'lookup_screen.dart';

/// One code in the queue of a batch scan.
class _Scan {
  _Scan(this.code);
  final String code;
  bool busy = true;
  List<LookupResult> results = const [];
  Object? problem;
  Map<String, Object?>? values;
  ThingSummary? have;
  int copies = 1;
}

/// Scans many codes and keeps the results in a queue for a review.
class BatchScreen extends StatefulWidget {
  const BatchScreen({
    super.key,
    required this.collectionId,
    required this.type,
  });
  final String collectionId;
  final TypeDef type;

  @override
  State<BatchScreen> createState() => _BatchScreenState();
}

class _BatchScreenState extends State<BatchScreen> {
  final _queue = <_Scan>[];
  bool _online = false;
  bool _saving = false;

  LookupDef? get _source =>
      widget.type.lookups.where((each) => each.barcode != null).firstOrNull;

  @override
  void initState() {
    super.initState();
    final source = _source;
    if (source == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final yes = await permitHosts(context, widget.type, source.hosts);
      if (mounted) setState(() => _online = yes);
    });
  }

  Future<void> _add(String code) async {
    final before = _queue.where((each) => each.code == code).firstOrNull;
    if (before != null) {
      setState(() => before.copies++);
      return;
    }
    final scan = _Scan(code);
    setState(() => _queue.insert(0, scan));
    final app = context.app;
    final here = await app.library.withBarcode(code);
    scan.have = here
        .where((thing) => thing.collectionId == widget.collectionId)
        .firstOrNull;
    final source = _source;
    if (scan.have == null && source != null && _online) {
      try {
        scan.results = await app.lookup.barcode(
          widget.type,
          code,
          from: source,
        );
        scan.values = scan.results.firstOrNull?.values;
      } on Exception catch (error) {
        scan.problem = error;
      }
    }
    scan.busy = false;
    if (mounted) setState(() {});
  }

  Future<void> _edit(_Scan scan) async {
    final t = context.t;
    final picked = await choose<Object>(
      context,
      title: scan.code,
      choices: [
        for (final result in scan.results)
          Choice(
            result,
            result.name,
            detail: [?result.number, ?result.variant].join(' · '),
          ),
        Choice('name', t.typeTitle, icon: Icons.edit_outlined),
        Choice('remove', t.remove, icon: Icons.delete_outline),
      ],
    );
    if (picked == null || !mounted) return;
    if (picked is LookupResult) {
      setState(() => scan.values = picked.values);
    } else if (picked == 'remove') {
      setState(() => _queue.remove(scan));
    } else {
      final name = await askText(
        context,
        title: t.typeTitle,
        label: t.title,
        initial: _title(scan),
      );
      final field = widget.type.thingField(widget.type.title)!;
      final value = name == null ? null : field.convert(name);
      if (value != null && mounted) {
        setState(
          () => scan.values = {...?scan.values, widget.type.title: value},
        );
      }
    }
  }

  String _title(_Scan scan) =>
      scan.values == null ? '' : widget.type.titleOf(scan.values!);

  bool _ready(_Scan scan) => scan.have != null || _title(scan).isNotEmpty;

  Future<void> _save() async {
    final t = context.t;
    final library = context.library;
    final key = codeFieldOf(widget.type);
    final ready = _queue.where(_ready).toList();
    setState(() => _saving = true);
    final ok = await tryTo(context, () async {
      final fresh = <_Scan>[];
      for (final scan in ready) {
        // A thing that the user already has gets more copies.
        final id =
            scan.have?.id ??
            (await library.duplicatesOf(
              widget.collectionId,
              scan.values!,
            )).firstOrNull?.id;
        if (id == null) {
          fresh.add(scan);
        } else {
          for (var i = 0; i < scan.copies; i++) {
            await library.addCopy(id);
          }
        }
      }
      await library.addThings(widget.collectionId, [
        for (final scan in fresh)
          (
            values: {
              for (final MapEntry(:key, :value) in scan.values!.entries)
                key: ?value,
              if (key != null &&
                  widget.type.thingField(key)?.convert(scan.code) != null)
                key: widget.type.thingField(key)!.convert(scan.code),
            },
            copies: scan.copies,
            wanted: false,
            copyFields: const {},
          ),
      ]);
    });
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) _queue.removeWhere(ready.contains);
    });
    if (!ok) return;
    tell(context, t.changedMany(n: ready.length));
    if (_queue.isEmpty) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final ready = _queue.where(_ready).length;
    final wide = MediaQuery.sizeOf(context).width > 760;
    final list = _queue.isEmpty
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(t.scanManyHelp, textAlign: TextAlign.center),
            ),
          )
        : ListView(children: [for (final scan in _queue) _row(scan)]);
    final scanner = CodeScanner(onCode: _add, keepsOpen: true);
    return PopScope(
      canPop: _queue.isEmpty,
      onPopInvokedWithResult: (popped, _) async {
        if (popped) return;
        final navigator = Navigator.of(context);
        if (await confirm(
          context,
          title: t.discardTitle,
          yes: t.discard,
          no: t.keepEditing,
        )) {
          setState(_queue.clear);
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(t.scanMany),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                onPressed: ready == 0 || _saving ? null : _save,
                child: Text(t.saveCount(n: ready)),
              ),
            ),
          ],
        ),
        body: Flex(
          direction: wide ? Axis.horizontal : Axis.vertical,
          children: [
            Expanded(child: scanner),
            Expanded(child: list),
          ],
        ),
      ),
    );
  }

  Widget _row(_Scan scan) {
    final t = context.t;
    final have = scan.have;
    final title = have?.title ?? _title(scan);
    return ListTile(
      leading: scan.busy
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              _ready(scan) ? Icons.check : Icons.help_outline,
              color: _ready(scan) ? context.colors.primary : null,
            ),
      title: Text(title.isEmpty ? scan.code : title),
      subtitle: Text(
        have != null
            ? t.youHave(n: have.copies)
            : scan.busy
            ? scan.code
            : title.isEmpty
            ? (scan.problem == null
                  ? t.tapToName
                  : problemText(t, scan.problem!))
            : factsOfResult(scan),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('× ${scan.copies}'),
          if (scan.copies > 1)
            IconButton(
              tooltip: t.fewer,
              icon: const Icon(Icons.remove),
              onPressed: () => setState(() => scan.copies--),
            ),
        ],
      ),
      onTap: scan.busy ? null : () => _edit(scan),
    );
  }

  String factsOfResult(_Scan scan) => [
    for (final key in [widget.type.subtitle, widget.type.badge])
      if (key != null)
        widget.type.thingField(key)?.display(scan.values![key]) ?? '',
    scan.code,
  ].where((each) => each.isNotEmpty).join(' · ');
}
