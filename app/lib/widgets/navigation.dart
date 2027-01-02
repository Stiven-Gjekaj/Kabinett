import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../screens/collection_screen.dart';
import '../screens/home_screen.dart';
import '../screens/thing_screen.dart';
import 'ask.dart';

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

/// Opens a page. [place] is the entry of the navigation that it belongs to.
Future<T?> go<T>(BuildContext context, Widget screen, {String? place}) =>
    Navigator.of(context).push<T>(
      MaterialPageRoute(
        builder: (_) => screen,
        settings: RouteSettings(name: place),
      ),
    );

/// Opens a collection, and the navigation marks it.
Future<void> goToCollection(BuildContext context, String id) =>
    go<void>(context, CollectionScreen(id: id), place: placeOf(id));

String placeOf(String collection) => '$_collection$collection';

const _collection = 'collection:';

/// Knows which part of the app is on the screen, also after Back.
class PlaceObserver extends NavigatorObserver {
  PlaceObserver(this.onChange);
  final VoidCallback onChange;
  final _routes = <Route<dynamic>>[];

  /// The place of the top page, or of the page below it that has one.
  String get place =>
      _routes.reversed
          .map((route) => route.settings.name)
          .nonNulls
          .firstOrNull ??
      'home';

  String? get collection => place.startsWith(_collection)
      ? place.substring(_collection.length)
      : null;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.add(route);
    onChange();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      didRemove(route, previousRoute);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    onChange();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final at = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (at >= 0 && newRoute != null) _routes[at] = newRoute;
    onChange();
  }
}

/// Closes the page of a record and then runs [work], which deletes it.
///
/// The page must go first. If not, it tells the user for a moment that the
/// record is gone. Home comes if no page is below this one.
Future<void> leaveAnd(
  BuildContext context,
  Future<void> Function(BuildContext context) work,
) async {
  final navigator = Navigator.of(context);
  final route = ModalRoute.of(context);
  if (navigator.canPop()) {
    navigator.pop();
    await route?.completed;
  } else {
    unawaited(
      navigator.pushReplacement<void, void>(
        PageRouteBuilder(
          settings: const RouteSettings(name: 'home'),
          pageBuilder: (_, _, _) => const HomeScreen(),
          transitionDuration: Duration.zero,
        ),
      ),
    );
    await WidgetsBinding.instance.endOfFrame;
  }
  final below = navigator.context;
  if (!below.mounted) return;
  await tryTo(below, () => work(below));
}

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
