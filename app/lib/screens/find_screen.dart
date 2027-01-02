import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../theme.dart';
import '../widgets/camera.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'add_screen.dart';

bool _isCode(String text) => RegExp(r'^\d{8,14}$').hasMatch(text);

/// Answers "Do I have this?" by text or by scan. It works offline.
class FindScreen extends StatefulWidget {
  const FindScreen({super.key, this.startWithScan = false});
  final bool startWithScan;

  @override
  State<FindScreen> createState() => _FindScreenState();
}

class _FindScreenState extends State<FindScreen> {
  final _text = TextEditingController();
  String? _code;

  @override
  void initState() {
    super.initState();
    if (widget.startWithScan) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scan());
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final code = await scanCode(context, title: context.t.doIHaveThis);
    if (code == null || !mounted) return;
    setState(() {
      _code = code;
      _text.text = code;
    });
  }

  Stream<List<ThingSummary>> _results() {
    final code = _code;
    if (code == null) {
      return context.app.db
          .queryThings(ThingQuery(text: _text.text, limit: 100))
          .watch();
    }
    return context.library.watchBarcode(code);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final asked = _text.text.trim().isNotEmpty;
    return ListWithDetails(
      list: Scaffold(
        appBar: AppBar(title: Text(t.doIHaveThis)),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextField(
                controller: _text,
                autofocus: !widget.startWithScan,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: t.findHint,
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (asked)
                        IconButton(
                          tooltip: t.clear,
                          icon: const Icon(Icons.clear),
                          onPressed: () => setState(() {
                            _text.clear();
                            _code = null;
                          }),
                        ),
                      IconButton(
                        tooltip: t.scan,
                        icon: const Icon(Icons.qr_code_scanner),
                        onPressed: _scan,
                      ),
                    ],
                  ),
                ),
                onChanged: (_) => setState(() => _code = null),
                // A USB scanner types the code and then presses return.
                onSubmitted: (text) {
                  final code = text.trim();
                  if (_isCode(code)) {
                    setState(() => _code = code);
                  }
                },
              ),
            ),
            Expanded(
              child: asked
                  ? Live(
                      stream: _results,
                      keys: [_text.text, _code],
                      builder: (context, things) => Live(
                        stream: context.library.watchCollections,
                        builder: (context, cards) => _answer(things, {
                          for (final card in cards) card.row.id: card,
                        }),
                      ),
                    )
                  : Empty(icon: Icons.storefront_outlined, title: t.findHelp),
            ),
          ],
        ),
      ),
    );
  }

  Widget _answer(List<ThingSummary> all, Map<String, CollectionCard> cards) {
    final t = context.t;
    // The items that the user owns come first.
    final things = [
      ...all.where((thing) => thing.copies > 0),
      ...all.where((thing) => thing.copies == 0),
    ];
    final owned = things.where((thing) => thing.copies > 0).toList();
    final copies = owned.fold(0, (sum, thing) => sum + thing.copies);
    final wanted = things.any((thing) => thing.wanted);
    final text = _text.text.trim();
    final code = _code ?? (_isCode(text) ? text : null);
    final (icon, words) = owned.isNotEmpty
        ? (
            Icons.check_circle,
            owned.length == 1
                ? t.yesOne(n: copies)
                : t.yesMany(n: owned.length),
          )
        : wanted
        ? (Icons.favorite, t.noButWanted)
        : (Icons.cancel_outlined, t.noNotOwned);
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        Semantics(
          liveRegion: true,
          child: ColoredBox(
            color: owned.isNotEmpty
                ? context.colors.primary
                : context.cabinet.slot,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    icon,
                    color: owned.isNotEmpty ? context.colors.onPrimary : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      words,
                      style: context.letters.titleLarge!.copyWith(
                        color: owned.isNotEmpty
                            ? context.colors.onPrimary
                            : context.colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        for (final thing in things)
          ThingRowTile(
            thing: thing,
            type: cards[thing.collectionId]?.type,
            more: cards[thing.collectionId]?.row.name ?? '',
            trailing: Text(
              thing.copies == 0 && thing.wanted
                  ? t.wanted
                  : t.copiesShort(n: thing.copies),
            ),
            onTap: () => openThing(context, thing.id),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: OutlinedButton.icon(
            onPressed: () => goOver<void>(
              context,
              AddScreen(
                code: code,
                // After a Yes, the text is the one of an item that is here.
                title: code == null && owned.isEmpty ? text : '',
                onOpen: (id) => openThing(context, id),
              ),
            ),
            icon: const Icon(Icons.add),
            label: Text(t.addItem),
          ),
        ),
      ],
    );
  }
}
