import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../platform/secrets.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';

/// The keys that the user has for online sources.
class KeysScreen extends StatefulWidget {
  const KeysScreen({super.key});

  @override
  State<KeysScreen> createState() => _KeysScreenState();
}

class _KeysScreenState extends State<KeysScreen> {
  final _have = <String, bool>{};

  Future<void> _look(Iterable<String> hosts) async {
    final secrets = context.app.secrets;
    for (final host in hosts) {
      if (_have.containsKey(host)) continue;
      _have[host] = false;
      final key = await secrets.read(lookupKeyName(host));
      if (mounted) setState(() => _have[host] = key != null);
    }
  }

  Future<void> _edit(LookupDef source) async {
    final t = context.t;
    final host = source.key!.host;
    final text = await askText(
      context,
      title: t.keyFor(source: source.source),
      label: t.key,
      help: t.keyHelp(host: host),
      secret: true,
      mayBeEmpty: true,
    );
    if (text == null || !mounted) return;
    final ok = await tryTo(
      context,
      () => context.app.secrets.write(
        lookupKeyName(host),
        text.trim().isEmpty ? null : text.trim(),
      ),
    );
    if (ok && mounted) setState(() => _have[host] = text.trim().isNotEmpty);
  }

  /// Opens the page that tells how to get a key. Another person can write the
  /// address, so the user sees it first.
  Future<void> _guide(LookupDef source) async {
    final t = context.t;
    final address = source.key!.guide;
    final isOurs = context.app.builtInTypes.any(
      (type) => type.lookups.any((each) => each.key?.guide == address),
    );
    final yes =
        isOurs ||
        await confirm(
          context,
          title: t.getKey,
          text: t.guideHelp(address: address),
          yes: t.openLink,
        );
    if (yes && mounted) await openLink(context, Uri.parse(address));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(title: Text(t.lookupKeys)),
      body: Live(
        stream: context.library.watchTypes,
        builder: (context, installed) {
          final sources = <String, (LookupDef, Set<String>)>{};
          final builtIn = context.app.builtInTypes;
          // The first type gives the name and the guide for a host, so the
          // types of the app come before the types of other people.
          for (final type in [...builtIn, ...installed]) {
            for (final source in type.lookups) {
              final key = source.key;
              if (key == null) continue;
              sources
                  .putIfAbsent(key.host, () => (source, {}))
                  .$2
                  .add(type.name);
            }
          }
          _look(sources.keys);
          return PageBody(
            children: [
              Text(t.lookupKeysHelp, style: context.quiet),
              const SizedBox(height: 12),
              if (sources.isEmpty) Text(t.noKeysNeeded),
              for (final MapEntry(key: host, value: (source, types))
                  in sources.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    _have[host] ?? false ? Icons.key : Icons.key_off_outlined,
                  ),
                  title: Text(source.source),
                  subtitle: Text(
                    '${types.join(', ')}\n'
                    '${_have[host] ?? false ? t.keySaved : t.keyMissing}',
                  ),
                  isThreeLine: true,
                  trailing: IconButton(
                    tooltip: t.getKey,
                    icon: const Icon(Icons.open_in_new),
                    onPressed: () => _guide(source),
                  ),
                  onTap: () => _edit(source),
                ),
            ],
          );
        },
      ),
    );
  }
}
