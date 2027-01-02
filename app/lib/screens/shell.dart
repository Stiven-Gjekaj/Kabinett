import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../theme.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'add_screen.dart';
import 'collection_screen.dart';
import 'find_screen.dart';
import 'gallery_screen.dart';
import 'home_screen.dart';
import 'loans_screen.dart';
import 'locations_screen.dart';
import 'new_collection_screen.dart';
import 'settings_screen.dart';
import 'statistics_screen.dart';

/// The frame of the app: a bottom bar on a phone, a sidebar on a computer.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _pages = GlobalKey<NavigatorState>();
  final _body = GlobalKey();
  late final _places = PlaceObserver(_moved);

  String get _place => _places.place;

  /// The navigator can move during a build, so the marks change after it.
  void _moved() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) setState(() {});
      })
      ..ensureVisualUpdate();
  }

  void _show(String place, Widget screen) {
    unawaited(
      _pages.currentState!.pushAndRemoveUntil<void>(
        PageRouteBuilder(
          settings: RouteSettings(name: place),
          pageBuilder: (_, _, _) => screen,
          transitionDuration: Duration.zero,
        ),
        (_) => false,
      ),
    );
  }

  void _home() => _show('home', const HomeScreen());
  void _find() => _show('find', const FindScreen());
  void _add() =>
      goOver<void>(context, AddScreen(collectionId: _places.collection));

  Map<ShortcutActivator, VoidCallback> get _shortcuts {
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    SingleActivator key(LogicalKeyboardKey key) =>
        SingleActivator(key, meta: mac, control: !mac);
    return {
      key(LogicalKeyboardKey.keyN): _add,
      key(LogicalKeyboardKey.keyK): _find,
      key(LogicalKeyboardKey.digit1): _home,
      key(LogicalKeyboardKey.comma): () =>
          _show('settings', const SettingsScreen()),
      const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): () =>
          _pages.currentState!.maybePop(),
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          _pages.currentState!.maybePop(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final wide = MediaQuery.sizeOf(context).width >= wideWidth;
    final pages = NavigatorPopHandler(
      key: _body,
      onPopWithResult: (_) => _pages.currentState!.maybePop(),
      child: Navigator(
        key: _pages,
        observers: [_places],
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => const HomeScreen(),
          settings: const RouteSettings(name: 'home'),
        ),
      ),
    );
    return CallbackShortcuts(
      bindings: _shortcuts,
      child: FocusScope(
        autofocus: true,
        child: wide
            ? Material(
                color: context.colors.surface,
                child: SafeArea(
                  bottom: false,
                  child: Row(
                    children: [
                      SizedBox(width: 248, child: _sidebar()),
                      const VerticalDivider(width: 1),
                      Expanded(child: pages),
                    ],
                  ),
                ),
              )
            : Scaffold(
                body: pages,
                bottomNavigationBar: NavigationBar(
                  selectedIndex: switch (_place) {
                    'home' => 0,
                    'find' => 1,
                    _ when _places.collection != null => 0,
                    _ => 3,
                  },
                  onDestinationSelected: (i) => switch (i) {
                    0 => _home(),
                    1 => _find(),
                    2 => _add(),
                    _ => _show('more', const MoreScreen()),
                  },
                  destinations: [
                    NavigationDestination(
                      icon: const Icon(Icons.home_outlined),
                      selectedIcon: const Icon(Icons.home),
                      label: t.home,
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.search),
                      label: t.search,
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.add_box_outlined),
                      label: t.add,
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.menu),
                      label: t.more,
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _sidebar() {
    final t = context.t;
    Widget entry(String place, IconData icon, String label, Widget screen) =>
        _SideEntry(
          icon: icon,
          label: label,
          selected: _place == place,
          onTap: () => _show(place, screen),
        );
    return FocusTraversalGroup(
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            child: Text(t.appName, style: context.letters.headlineSmall),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: FilledButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: Text(t.addItem),
            ),
          ),
          entry('home', Icons.home_outlined, t.home, const HomeScreen()),
          entry('find', Icons.search, t.doIHaveThis, const FindScreen()),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 0, 4),
            child: Row(
              children: [
                Expanded(child: Text(t.collections, style: context.quiet)),
                IconButton(
                  tooltip: t.newCollection,
                  icon: const Icon(Icons.add, size: 20),
                  onPressed: () => goOver<void>(
                    context,
                    NewCollectionScreen(onMade: _openCollection),
                  ),
                ),
              ],
            ),
          ),
          Live(
            stream: context.library.watchCollections,
            builder: (context, cards) => Column(
              children: [
                for (final card in cards)
                  _SideEntry(
                    icon: typeIcon(card.type.icon),
                    label: card.row.name,
                    trailing: '${card.things}',
                    selected: _places.collection == card.row.id,
                    onTap: () => _openCollection(card.row.id),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          entry(
            'loans',
            Icons.handshake_outlined,
            t.loans,
            const LoansScreen(),
          ),
          entry(
            'locations',
            Icons.shelves,
            t.locations,
            const LocationsScreen(),
          ),
          entry(
            'statistics',
            Icons.bar_chart,
            t.statistics,
            const StatisticsScreen(),
          ),
          entry(
            'gallery',
            Icons.storefront_outlined,
            t.gallery,
            const GalleryScreen(),
          ),
          entry(
            'settings',
            Icons.settings_outlined,
            t.settings,
            const SettingsScreen(),
          ),
        ],
      ),
    );
  }

  void _openCollection(String id) =>
      _show(placeOf(id), CollectionScreen(key: ValueKey(id), id: id));
}

class _SideEntry extends StatelessWidget {
  const _SideEntry({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.trailing,
  });
  final IconData icon;
  final String label;
  final String? trailing;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? context.cabinet.slot : Colors.transparent,
    borderRadius: BorderRadius.circular(8),
    child: InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Semantics(
        selected: selected,
        button: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              Icon(icon, size: 20, color: context.colors.onSurfaceVariant),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w500 : null,
                  ),
                ),
              ),
              if (trailing != null)
                Text(
                  trailing!,
                  style: context.quiet.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The other parts of the app, on a phone.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    Widget entry(IconData icon, String label, Widget screen) => ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => go<void>(context, screen),
    );
    return Scaffold(
      appBar: AppBar(title: Text(t.more)),
      body: ListView(
        children: [
          entry(Icons.handshake_outlined, t.loans, const LoansScreen()),
          entry(Icons.shelves, t.locations, const LocationsScreen()),
          entry(Icons.bar_chart, t.statistics, const StatisticsScreen()),
          entry(Icons.storefront_outlined, t.gallery, const GalleryScreen()),
          entry(Icons.settings_outlined, t.settings, const SettingsScreen()),
        ],
      ),
    );
  }
}
