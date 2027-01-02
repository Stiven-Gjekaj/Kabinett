import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'scope.dart';

/// The width from which the app uses the layout for a computer.
const wideWidth = 900.0;

/// Shows a photo from the photo folder.
///
/// A list uses the small picture and never the full photo.
class PhotoView extends StatefulWidget {
  const PhotoView(
    this.hash, {
    super.key,
    this.full = false,
    this.fit = BoxFit.cover,
    this.label,
  });

  final String hash;
  final bool full;
  final BoxFit fit;
  final String? label;

  @override
  State<PhotoView> createState() => _PhotoViewState();
}

class _PhotoViewState extends State<PhotoView> {
  File? _file;
  String? _hash;
  bool _looked = false;
  late final _arrived = context.app.photoArrived;

  @override
  void initState() {
    super.initState();
    _find();
    _arrived.addListener(_onArrived);
  }

  void _onArrived() {
    if (_file == null || widget.full) _find();
  }

  @override
  void didUpdateWidget(PhotoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hash != widget.hash || oldWidget.full != widget.full) _find();
  }

  @override
  void dispose() {
    _arrived.removeListener(_onArrived);
    super.dispose();
  }

  void _find() {
    final photos = context.app.photos;
    final hash = _hash = widget.hash;
    final small = photos.thumbnail(hash);
    final full = photos.file(hash);
    final ready = widget.full && full.existsSync()
        ? full
        : small.existsSync()
        ? small
        : null;
    if (ready != null) {
      _file = ready;
      _looked = true;
      if (mounted) setState(() {});
      return;
    }
    _file = null;
    unawaited(
      photos.makeThumbnail(hash).then((made) {
        if (!mounted || _hash != hash) return;
        setState(() {
          _file = made;
          _looked = true;
        });
      }, onError: (_) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final file = _file;
    if (file == null) {
      return ColoredBox(
        color: context.cabinet.slot,
        child: _looked
            ? Center(
                child: Tooltip(
                  message: context.t.photoOnOtherDevice,
                  child: Icon(
                    Icons.cloud_sync_outlined,
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              )
            : null,
      );
    }
    return Image.file(
      file,
      fit: widget.fit,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: true,
      semanticLabel: widget.label,
      excludeFromSemantics: widget.label == null,
      errorBuilder: (context, _, _) => ColoredBox(color: context.cabinet.slot),
    );
  }
}

/// Draws the dashed outline of a slot that is empty.
class _Dashes extends CustomPainter {
  _Dashes(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.6),
          const Radius.circular(4),
        ),
      );
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 9) {
        canvas.drawPath(
          metric.extractPath(at, min(at + 5, metric.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}

/// The place of an item: a photo, a filled slot, or a dashed outline.
class Slot extends StatelessWidget {
  const Slot({
    super.key,
    required this.owned,
    this.photo,
    this.text,
    this.icon,
    this.label,
  });

  final bool owned;
  final String? photo;
  final String? text;
  final IconData? icon;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final photo = this.photo;
    final words = text;
    final inside = photo != null && owned
        ? PhotoView(photo, label: label)
        : ColoredBox(
            color: owned ? context.cabinet.slot : Colors.transparent,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: words != null && words.isNotEmpty
                    ? Text(
                        words,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: context.quiet.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      )
                    : Icon(
                        icon ?? Icons.photo_outlined,
                        color: context.colors.onSurfaceVariant,
                      ),
              ),
            ),
          );
    final clipped = ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: inside,
    );
    if (owned) return clipped;
    return CustomPaint(
      foregroundPainter: _Dashes(context.cabinet.slotOutline),
      child: clipped,
    );
  }
}

/// The card of an item in a grid.
class ThingTile extends StatelessWidget {
  const ThingTile({
    super.key,
    required this.thing,
    required this.type,
    required this.onTap,
    this.onLongPress,
    this.selected = false,
    this.choosing = false,
  });

  final ThingSummary thing;
  final TypeDef type;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool choosing;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final facts = factsOf(type, thing.values);
    final badge = badgeOf(type, thing.values);
    final marks = [
      if (thing.copies > 1) t.copiesShort(n: thing.copies),
      if (thing.lent) t.lent,
      if (thing.wanted && thing.copies == 0) t.wanted,
    ];
    return Semantics(
      button: true,
      selected: selected,
      label: [
        thing.title,
        facts,
        badge,
        ...marks,
      ].where((each) => each.isNotEmpty).join(', '),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        onSecondaryTap: onLongPress,
        borderRadius: BorderRadius.circular(4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: type.shape.ratio,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Slot(
                    owned: thing.copies > 0 || thing.cover != null,
                    photo: thing.cover,
                    text: thing.cover == null ? thing.title : null,
                  ),
                  if (marks.isNotEmpty)
                    Positioned(
                      left: 4,
                      bottom: 4,
                      right: 4,
                      child: Wrap(
                        spacing: 4,
                        children: [for (final mark in marks) Mark(mark)],
                      ),
                    ),
                  if (choosing || selected)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.colors.surface,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          selected
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: selected
                              ? context.colors.primary
                              : context.colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (selected)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: context.colors.primary,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              thing.title.isEmpty ? t.noTitle : thing.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.letters.titleMedium!.copyWith(fontSize: 15),
            ),
            Text(
              [facts, badge].where((each) => each.isNotEmpty).join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.quiet.copyWith(fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

String factsOf(TypeDef type, Map<String, Object?> values) =>
    type.thingField(type.subtitle)?.display(values[type.subtitle]) ?? '';

String badgeOf(TypeDef type, Map<String, Object?> values) =>
    type.thingField(type.badge)?.display(values[type.badge]) ?? '';

/// A short word on a photo.
class Mark extends StatelessWidget {
  const Mark(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: context.cabinet.line),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Text(text, style: context.letters.labelMedium),
    ),
  );
}

/// An item in a list, with its small photo.
class ThingRowTile extends StatelessWidget {
  const ThingRowTile({
    super.key,
    required this.thing,
    required this.type,
    required this.onTap,
    this.trailing,
    this.more = '',
  });

  final ThingSummary thing;
  final TypeDef? type;
  final VoidCallback onTap;
  final Widget? trailing;
  final String more;

  @override
  Widget build(BuildContext context) {
    final type = this.type;
    final facts = [
      if (type != null) factsOf(type, thing.values),
      if (type != null) badgeOf(type, thing.values),
      more,
    ].where((each) => each.isNotEmpty).join(' · ');
    return ListTile(
      onTap: onTap,
      leading: SizedBox(
        width: 44,
        height: 56,
        child: Slot(
          owned: thing.copies > 0,
          photo: thing.cover,
          icon: type == null ? null : typeIcon(type.icon),
        ),
      ),
      title: Text(
        thing.title.isEmpty ? context.t.noTitle : thing.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: context.letters.titleMedium,
      ),
      subtitle: facts.isEmpty ? null : Text(facts),
      trailing: trailing ?? Text(context.t.copiesShort(n: thing.copies)),
    );
  }
}

/// The part of a set that the user owns.
class ProgressLine extends StatelessWidget {
  const ProgressLine(this.owned, this.total, {super.key});
  final int owned;
  final int total;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.t.ownedOf(owned: owned, total: total),
    excludeSemantics: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        LinearProgressIndicator(
          value: total == 0 ? 0 : owned / total,
          minHeight: 3,
          color: context.colors.primary,
          backgroundColor: context.cabinet.slot,
        ),
        const SizedBox(height: 4),
        Text(
          context.t.ownedOf(owned: owned, total: total),
          style: context.quiet.copyWith(
            fontSize: 12.5,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

/// What a screen shows when it has nothing to show.
class Empty extends StatelessWidget {
  const Empty({
    super.key,
    required this.icon,
    required this.title,
    this.text = '',
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      // The round button must not cover the last words.
      padding: EdgeInsets.fromLTRB(24, 24, 24, context.hasLargeText ? 96 : 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: context.colors.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.letters.titleLarge,
            ),
            if (text.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(text, textAlign: TextAlign.center, style: context.quiet),
            ],
            if (actions.isNotEmpty) const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: actions,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Lets a row of buttons move to the side when the text is large.
class Sideways extends StatelessWidget {
  const Sideways({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => context.hasLargeText
      ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: child)
      : child;
}

/// The title of a page. If a large text does not fit, it gets two lines.
class BarTitle extends StatelessWidget {
  const BarTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // The bar does not scale its title by more than a third.
      final scaler = MediaQuery.textScalerOf(context);
      if (scaler.scale(10) < 13) return Text(text);
      final painter = TextPainter(
        text: TextSpan(text: text, style: DefaultTextStyle.of(context).style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      final fits = painter.width <= box.maxWidth;
      painter.dispose();
      return fits
          ? Text(text)
          : Text(
              text,
              maxLines: 2,
              softWrap: true,
              overflow: TextOverflow.ellipsis,
              textScaler: TextScaler.noScaling,
            );
    },
  );
}

/// The title of a part of a page.
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: context.letters.titleLarge),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// A page with one column that does not become too wide.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.width = 720});
  final List<Widget> children;
  final double width;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = max(16.0, (box.maxWidth - width) / 2);
      return ListView(
        padding: EdgeInsets.fromLTRB(side, 8, side, 96),
        children: children,
      );
    },
  );
}

/// A bar with a message and one action.
class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.icon,
    required this.text,
    this.action,
    this.onAction,
    this.onClose,
    this.isWarning = false,
  });

  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final VoidCallback? onClose;
  final bool isWarning;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              icon,
              size: 20,
              color: isWarning ? context.colors.error : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text),
                if (action != null)
                  TextButton(
                    onPressed: onAction,
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    child: Text(action!),
                  ),
              ],
            ),
          ),
          if (onClose != null)
            IconButton(
              onPressed: onClose,
              tooltip: context.t.close,
              icon: const Icon(Icons.close),
            ),
        ],
      ),
    ),
  );
}
