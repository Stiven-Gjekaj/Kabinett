import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/services.dart';
import '../l10n/texts.dart';
import 'ask.dart';
import 'parts.dart';

/// Gives the services to each screen.
class Scope extends InheritedWidget {
  const Scope({super.key, required this.services, required super.child});

  final Services services;

  @override
  bool updateShouldNotify(Scope oldWidget) => services != oldWidget.services;
}

extension ScopeParts on BuildContext {
  Services get app => getInheritedWidgetOfExactType<Scope>()!.services;
  Library get library => app.library;
  Texts get t => Texts.of(this);
}

/// Shows data from the database and changes with it.
///
/// [keys] tells when the stream must start again.
class Live<T> extends StatefulWidget {
  const Live({
    super.key,
    required this.stream,
    required this.builder,
    this.keys = const [],
    this.waiting,
  });

  final Stream<T> Function() stream;
  final Widget Function(BuildContext context, T data) builder;
  final List<Object?> keys;
  final Widget? waiting;

  @override
  State<Live<T>> createState() => _LiveState<T>();
}

class _LiveState<T> extends State<Live<T>> {
  late Stream<T> _stream = widget.stream();

  @override
  void didUpdateWidget(Live<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.keys;
    final now = widget.keys;
    if (old.length != now.length ||
        Iterable<int>.generate(now.length).any((i) => old[i] != now[i])) {
      _stream = widget.stream();
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<T>(
    stream: _stream,
    builder: (context, state) {
      if (state.error case final Object error) {
        final problem = Empty(
          icon: Icons.error_outline,
          title: context.t.didNotWork,
          text: problemText(context.t, error),
        );
        // A full page also needs its button Back.
        return widget.waiting is Scaffold
            ? Scaffold(appBar: AppBar(), body: problem)
            : problem;
      }
      final data = state.data;
      // Null can be an answer: the record is gone.
      final answered =
          data != null ||
          state.connectionState == ConnectionState.active ||
          state.connectionState == ConnectionState.done;
      return answered && data is T
          ? widget.builder(context, data)
          : widget.waiting ?? const SizedBox.shrink();
    },
  );
}
