import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../theme.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'gallery_screen.dart';
import 'home_screen.dart';

/// Lets the user select what they collect.
class NewCollectionScreen extends StatefulWidget {
  const NewCollectionScreen({super.key, required this.onMade});
  final ValueChanged<String> onMade;

  @override
  State<NewCollectionScreen> createState() => _NewCollectionScreenState();
}

class _NewCollectionScreenState extends State<NewCollectionScreen> {
  String _search = '';

  Future<void> _use(TypeDef type) async {
    final id = await makeCollection(context, type);
    if (id == null || !mounted) return;
    Navigator.pop(context);
    widget.onMade(id);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.whatCollect)),
      body: Live(
        stream: context.library.watchTypes,
        builder: (context, installed) {
          final known = {for (final type in installed) type.id: type};
          final folded = foldText(_search);
          final types = [
            ...installed,
            for (final type in context.app.builtInTypes)
              if (!known.containsKey(type.id)) type,
          ]..sort((a, b) => foldText(a.name).compareTo(foldText(b.name)));
          final shown = types.where(
            (type) => foldText('${type.name} ${type.about}').contains(folded),
          );
          return PageBody(
            children: [
              TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  labelText: t.searchTypes,
                ),
                onChanged: (text) => setState(() => _search = text),
              ),
              const SizedBox(height: 8),
              for (final type in shown)
                ListTile(
                  leading: Icon(typeIcon(type.icon)),
                  title: Text(type.name),
                  subtitle: type.about.isEmpty ? null : Text(type.about),
                  onTap: () => _use(type),
                ),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(t.noTypeFound),
                ),
              const Divider(height: 32),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(t.makeOwnType),
                subtitle: Text(t.welcomeOwn),
                onTap: () => makeOwnType(
                  context,
                  onMade: (id) {
                    Navigator.pop(context);
                    widget.onMade(id);
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.storefront_outlined),
                title: Text(t.gallery),
                subtitle: Text(t.welcomeGallery),
                onTap: () => go<void>(context, const GalleryScreen()),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Asks for a name and a colour, and makes the collection.
Future<String?> makeCollection(BuildContext context, TypeDef type) async {
  final result = await askCollection(context, name: type.name);
  if (result == null || !context.mounted) return null;
  final installed = await context.library.type(type.id);
  if (!context.mounted) return null;
  return context.library.addCollection(
    installed ?? type,
    result.$1,
    color: result.$2,
  );
}

Future<(String name, int? color)?> askCollection(
  BuildContext context, {
  required String name,
  int? color,
  bool isNew = true,
}) => showDialog<(String, int?)>(
  context: context,
  builder: (_) => _CollectionDialog(name, color, isNew),
);

class _CollectionDialog extends StatefulWidget {
  const _CollectionDialog(this.name, this.color, this.isNew);
  final String name;
  final int? color;
  final bool isNew;

  @override
  State<_CollectionDialog> createState() => _CollectionDialogState();
}

class _CollectionDialogState extends State<_CollectionDialog> {
  late final _name = TextEditingController(text: widget.name);
  late int? _color = widget.color;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _done() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, (name, _color));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return AlertDialog(
      title: Text(widget.isNew ? t.newCollection : t.editCollection),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              TextField(
                controller: _name,
                autofocus: true,
                maxLength: 80,
                decoration: InputDecoration(labelText: t.name, counterText: ''),
                onSubmitted: (_) => _done(),
              ),
              const SizedBox(height: 16),
              Text(t.color, style: context.quiet),
              Wrap(
                children: [
                  for (final (i, each) in [null, ...collectionColors].indexed)
                    IconButton(
                      tooltip: each == null ? t.noColor : t.colorNumber(n: i),
                      isSelected: _color == each,
                      onPressed: () => setState(() => _color = each),
                      icon: Icon(
                        each == null
                            ? Icons.block
                            : _color == each
                            ? Icons.check_circle
                            : Icons.circle,
                        color: each == null
                            ? (_color == null ? context.colors.primary : null)
                            : Color(each),
                      ),
                    ),
                ],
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
          onPressed: _done,
          child: Text(widget.isNew ? t.make : t.save),
        ),
      ],
    );
  }
}
