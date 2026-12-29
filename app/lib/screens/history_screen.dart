import 'dart:convert';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../widgets/ask.dart';
import '../widgets/fields.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';

/// The changes of an item, with a button that takes one back.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.thing});
  final ThingDetails thing;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(title: Text(t.history)),
      body: Live(
        stream: () => context.library.watchHistory(thing.row.id),
        builder: (context, all) {
          // The first save of a record is not a change that a user can undo.
          final changes = [
            for (final each in all)
              if (_name(context, each) != null) each,
          ];
          if (changes.isEmpty) {
            return Empty(icon: Icons.history, title: t.noHistory);
          }
          return ListView.builder(
            itemCount: changes.length,
            itemBuilder: (context, i) => _tile(context, changes[i]),
          );
        },
      ),
    );
  }

  Widget _tile(BuildContext context, ChangeRow change) {
    final t = context.t;
    final at = DateTime.fromMillisecondsSinceEpoch(
      int.parse(change.stamp.substring(0, 12), radix: 16),
    );
    final before = _show(context, change, change.oldValue);
    final after = _show(context, change, change.newValue);
    return ListTile(
      title: Text(_name(context, change)!),
      subtitle: Text(
        [
          change.lost ? t.otherDeviceWon(value: after) : '$before → $after',
          '${dateText(at)} ${TimeOfDay.fromDateTime(at).format(context)}',
        ].join('\n'),
      ),
      isThreeLine: true,
      trailing: change.field == '*'
          ? null
          : TextButton(
              onPressed: () async {
                await context.library.undo(change);
                if (context.mounted) tell(context, t.undone);
              },
              child: Text(change.lost ? t.useThis : t.undo),
            ),
    );
  }

  String? _name(BuildContext context, ChangeRow change) {
    final t = context.t;
    final field = change.field;
    if (field.startsWith('v:')) {
      final key = field.substring(2);
      return (thing.type.thingField(key) ?? thing.type.copyField(key))?.label ??
          key;
    }
    if (field.startsWith('tag:')) return t.tag;
    return switch (field) {
      deletedField => switch (change.kind) {
        'copy' => t.copyInTrash,
        'photo' => t.photoInTrash,
        'loan' || 'value' => null,
        _ => t.itemInTrash,
      },
      'condition' => t.condition,
      'paid' => t.pricePaid,
      'acquired' => t.acquired,
      'location' => t.location,
      'notes' => t.notes,
      'wanted' => t.wanted,
      'money' => t.value,
      'borrower' => t.borrower,
      'due' => t.due,
      'returned' => t.returned,
      _ => null,
    };
  }

  String _show(BuildContext context, ChangeRow change, String? text) {
    final value = text == null ? null : jsonDecode(text);
    final out = switch (value) {
      {'minor': final int minor, 'currency': final String unit} => money(
        Money(minor, unit),
      ),
      final String id when change.field == 'location' => Library.pathOf(
        id,
        thing.locations,
      ).join(' / '),
      final bool on => on ? context.t.yes : context.t.no,
      _ => displayText(value),
    };
    return out.isEmpty ? context.t.nothing : out;
  }
}
