import 'package:material_ui/material_ui.dart';

import '../screens/thing_screen.dart';

/// A list that shows the details of an item next to it.
class DetailHost extends InheritedWidget {
  const DetailHost({
    super.key,
    required this.selected,
    required this.open,
    required super.child,
  });

  final String? selected;
  final ValueChanged<String?> open;

  static DetailHost? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DetailHost>();

  @override
  bool updateShouldNotify(DetailHost old) => selected != old.selected;
}

/// Opens an item next to the list, or on its own page.
void openThing(BuildContext context, String id) {
  final host = context.getInheritedWidgetOfExactType<DetailHost>();
  if (host != null) {
    host.open(id);
  } else {
    go(context, ThingScreen(id: id));
  }
}

Future<T?> go<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));

/// Opens a task that covers the full window, for example a form.
Future<T?> goOver<T>(BuildContext context, Widget screen) => Navigator.of(
  context,
  rootNavigator: true,
).push<T>(MaterialPageRoute(builder: (_) => screen, fullscreenDialog: true));

/// Puts a list and the details of the selected item side by side.
class ListWithDetails extends StatefulWidget {
  const ListWithDetails({super.key, required this.list});
  final Widget list;

  @override
  State<ListWithDetails> createState() => _ListWithDetailsState();
}

class _ListWithDetailsState extends State<ListWithDetails> {
  String? _selected;
  final _listKey = GlobalKey();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final list = KeyedSubtree(key: _listKey, child: widget.list);
      if (size.maxWidth < 760) return list;
      final selected = _selected;
      return Row(
        children: [
          Expanded(
            child: DetailHost(
              selected: selected,
              open: (id) => setState(() => _selected = id),
              child: list,
            ),
          ),
          if (selected != null) ...[
            const VerticalDivider(width: 1),
            SizedBox(
              width: (size.maxWidth * 0.42).clamp(340, 560),
              child: ThingScreen(
                key: ValueKey(selected),
                id: selected,
                onClose: () => setState(() => _selected = null),
              ),
            ),
          ],
        ],
      );
    },
  );
}
