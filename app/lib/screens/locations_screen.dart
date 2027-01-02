import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'bulk_edit.dart';

/// The places of the user as a tree, for example Room, Shelf, Binder.
class LocationsScreen extends StatelessWidget {
  const LocationsScreen({super.key});

  Future<void> _add(BuildContext context, {String? parent}) async {
    final t = context.t;
    final name = await askText(
      context,
      title: t.newLocation,
      label: t.name,
      help: t.locationExample,
    );
    if (name == null || !context.mounted) return;
    await tryTo(
      context,
      () => context.library.addLocation(name, parent: parent),
    );
  }

  Future<void> _menu(BuildContext context, LocationRow row, int copies) async {
    final t = context.t;
    final library = context.library;
    final action = await choose<Future<void> Function()>(
      context,
      title: row.name,
      choices: [
        Choice(
          () => _add(context, parent: row.id),
          t.addInside,
          icon: Icons.add,
        ),
        Choice(
          () async {
            final name = await askText(
              context,
              title: t.rename,
              label: t.name,
              initial: row.name,
            );
            if (name == null) return;
            await library.store.write([
              Edit(RecordKind.location, row.id, {'name': name}),
            ]);
          },
          t.rename,
          icon: Icons.edit_outlined,
        ),
        Choice(
          () async {
            final to = await askLocation(context, now: row.parentId);
            if (to == null || !context.mounted) return;
            if (!await library.moveLocation(row.id, to.$1) && context.mounted) {
              tell(context, t.cannotMove);
            }
          },
          t.move,
          icon: Icons.drive_file_move_outlined,
        ),
        Choice(
          () async {
            if (copies > 0 &&
                !await confirm(
                  context,
                  title: t.deleteTitle(name: row.name),
                  text: t.deleteLocationHelp(n: copies),
                  yes: t.delete,
                )) {
              return;
            }
            await library.store.write([
              Edit.delete(RecordKind.location, row.id),
            ]);
          },
          t.delete,
          icon: Icons.delete_outline,
        ),
      ],
    );
    if (action != null && context.mounted) await tryTo(context, action);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(title: Text(t.locations)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        icon: const Icon(Icons.add),
        label: Text(t.newLocation),
      ),
      body: Live(
        stream: context.library.watchLocations,
        builder: (context, data) {
          final (all, counts) = data;
          if (all.isEmpty) {
            return Empty(
              icon: Icons.shelves,
              title: t.noLocations,
              text: t.noLocationsHelp,
            );
          }
          final inside = <String?, List<LocationRow>>{};
          for (final row in all.values) {
            final parent = all.containsKey(row.parentId) ? row.parentId : null;
            inside.putIfAbsent(parent, () => []).add(row);
          }
          for (final rows in inside.values) {
            rows.sort((a, b) => foldText(a.name).compareTo(foldText(b.name)));
          }
          final shown = <(LocationRow, int)>[];
          final seen = <String>{};
          void walk(String? parent, int depth) {
            for (final row in inside[parent] ?? const <LocationRow>[]) {
              if (!seen.add(row.id)) continue;
              shown.add((row, depth));
              walk(row.id, depth + 1);
            }
          }

          walk(null, 0);
          return PageBody(
            children: [
              for (final (row, depth) in shown)
                ListTile(
                  contentPadding: EdgeInsets.only(
                    left: 24.0 * depth.clamp(0, 8),
                  ),
                  leading: Icon(
                    inside.containsKey(row.id)
                        ? Icons.shelves
                        : Icons.inventory_2_outlined,
                  ),
                  title: Text(row.name),
                  subtitle: Text(t.copiesCount(n: counts[row.id] ?? 0)),
                  trailing: IconButton(
                    tooltip: t.optionsOf(name: row.name),
                    icon: const Icon(Icons.more_vert),
                    onPressed: () => _menu(context, row, counts[row.id] ?? 0),
                  ),
                  onTap: () => go<void>(context, _InLocation(row)),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _InLocation extends StatelessWidget {
  const _InLocation(this.row);
  final LocationRow row;

  @override
  Widget build(BuildContext context) => ListWithDetails(
    list: Scaffold(
      appBar: AppBar(title: BarTitle(row.name)),
      body: Live(
        stream: () => context.app.db
            .queryThings(ThingQuery(locationId: row.id, limit: 2000))
            .watch(),
        builder: (context, things) => things.isEmpty
            ? Empty(icon: Icons.shelves, title: context.t.locationEmpty)
            : Live(
                stream: context.library.watchCollections,
                builder: (context, cards) {
                  final types = {
                    for (final card in cards) card.row.id: card.type,
                  };
                  return ListView.builder(
                    itemCount: things.length + 1,
                    itemBuilder: (context, i) => i == 0
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                            child: Text(
                              context.t.locationAll,
                              style: context.quiet,
                            ),
                          )
                        : ThingRowTile(
                            thing: things[i - 1],
                            type: types[things[i - 1].collectionId],
                            onTap: () => openThing(context, things[i - 1].id),
                          ),
                  );
                },
              ),
      ),
    ),
  );
}
