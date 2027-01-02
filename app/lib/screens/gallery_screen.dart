import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/gallery_client.dart';
import '../platform/files.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'import_screen.dart';

/// The public types and checklists.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key, this.kind = GalleryKind.type, this.typeId});
  final GalleryKind kind;
  final String? typeId;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  late GalleryKind _kind = widget.kind;
  GalleryIndex? _index;
  Object? _problem;
  bool _busy = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final gallery = context.app.gallery;
    _index ??= await gallery.saved();
    if (!mounted) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final index = await gallery.load();
      if (mounted) setState(() => _index = index);
    } on Object catch (error) {
      if (mounted) setState(() => _problem = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _link() async {
    final t = context.t;
    final gallery = context.app.gallery;
    final text = await askText(
      context,
      title: t.fromLink,
      label: t.link,
      help: t.fromLinkHelp,
      yes: t.next,
      problem: (text) {
        final uri = Uri.tryParse(text.trim());
        return uri != null && uri.isScheme('https') && uri.host.isNotEmpty
            ? null
            : t.wrongLink;
      },
    );
    if (text == null || !mounted) return;
    final file = await withProgress(
      context,
      t.loading,
      (_, _) => gallery.fromLink(Uri.parse(text.trim())),
      canStop: false,
    );
    if (file != null && mounted) await openShared(context, file);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final index = _index;
    final problem = _problem;
    final folded = foldText(_search);
    final shown = [
      for (final entry in index?.entries ?? const <GalleryEntry>[])
        if (entry.kind == _kind &&
            (widget.typeId == null ||
                _kind == GalleryKind.type ||
                entry.typeId == widget.typeId) &&
            foldText('${entry.name} ${entry.author} ${entry.about}')
                .contains(folded))
          entry,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(t.gallery),
        actions: [
          IconButton(
            tooltip: t.fromLink,
            icon: const Icon(Icons.add_link),
            onPressed: _link,
          ),
          IconButton(
            tooltip: t.refresh,
            icon: const Icon(Icons.refresh),
            onPressed: _busy ? null : _load,
          ),
        ],
      ),
      body: PageBody(
        children: [
          Sideways(
            child: SegmentedButton<GalleryKind>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: GalleryKind.type, label: Text(t.types)),
                ButtonSegment(
                  value: GalleryKind.checklist,
                  label: Text(t.checklists),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: (now) => setState(() => _kind = now.single),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: t.search,
            ),
            onChanged: (text) => setState(() => _search = text),
          ),
          const SizedBox(height: 8),
          if (_busy) const LinearProgressIndicator(),
          if (problem != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: NoteCard(
                icon: Icons.cloud_off_outlined,
                text: index == null ? t.galleryOffline : t.galleryOldCopy,
                action: t.tryAgain,
                onAction: _load,
              ),
            ),
          if (!_busy && index != null && shown.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Empty(
                icon: Icons.storefront_outlined,
                title: _search.isEmpty ? t.galleryEmpty : t.nothingFound,
                text: _search.isEmpty ? t.galleryEmptyHelp : '',
              ),
            ),
          for (final entry in shown)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                entry.kind == GalleryKind.type
                    ? typeIcon(entry.icon)
                    : Icons.checklist,
              ),
              title: Text(entry.name),
              subtitle: Text(
                [
                  if (entry.author.isNotEmpty) t.byAuthor(name: entry.author),
                  entry.kind == GalleryKind.type
                      ? t.fieldsCount(n: entry.count)
                      : t.entriesCount(n: entry.count),
                  if (entry.about.isNotEmpty) entry.about,
                ].join(' · '),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => go<void>(context, _EntryScreen(entry)),
            ),
          const SizedBox(height: 24),
          Text(t.galleryPrivacy, style: context.quiet),
        ],
      ),
    );
  }
}

class _EntryScreen extends StatelessWidget {
  const _EntryScreen(this.entry);
  final GalleryEntry entry;

  Future<void> _install(BuildContext context) async {
    final gallery = context.app.gallery;
    final text = await withProgress(
      context,
      context.t.loading,
      (_, _) => gallery.file(entry),
      canStop: false,
    );
    if (text != null && context.mounted) await openShared(context, text);
  }

  /// The set of this device that makes the checklist [id].
  static Future<Checklist?> _checklist(Library library, String id) async {
    for (final set in await library.db.select(library.db.sets).get()) {
      if (!set.alive || Library.checklistIdOf(set.id) != id) continue;
      return library.checklistOf(set.id);
    }
    return null;
  }

  /// Leads to the new version of this file, if this device has it.
  Future<void> _update(BuildContext context) async {
    final library = context.library;
    if (entry.kind == GalleryKind.type) {
      final type = await library.type(entry.id);
      if (!context.mounted) return;
      if (type != null) return publishType(context, type);
    } else {
      final list = await _checklist(library, entry.id);
      if (!context.mounted) return;
      if (list != null) return publishChecklist(context, list);
    }
    final yes = await confirm(
      context,
      title: context.t.updateMine,
      text: context.t.updateNotHere,
      yes: context.t.openGitHub,
    );
    if (yes && context.mounted) {
      await openLink(context, GalleryClient.links.update(entry.path));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    Widget part(String title, String text) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Heading(title), Text(text)],
    );
    return Scaffold(
      appBar: AppBar(title: Text(entry.name)),
      body: PageBody(
        children: [
          Text(
            [
              if (entry.author.isNotEmpty) t.byAuthor(name: entry.author),
              t.publishedBy(name: entry.owner),
              t.versionIs(n: entry.version),
            ].join(' · '),
            style: context.quiet,
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: () => _install(context),
              child: Text(t.previewInstall),
            ),
          ),
          if (entry.about.isNotEmpty) part(t.about, entry.about),
          if (entry.notes.isNotEmpty) part(t.whatChanged, entry.notes),
          if (entry.kind == GalleryKind.type)
            part(
              t.contacts,
              entry.hosts.isEmpty ? t.contactsNothing : entry.hosts.join('\n'),
            ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: () =>
                    openLink(context, GalleryClient.links.report(entry)),
                icon: const Icon(Icons.flag_outlined),
                label: Text(t.report),
              ),
              TextButton.icon(
                onPressed: () => tryTo(context, () => _update(context)),
                icon: const Icon(Icons.edit_outlined),
                label: Text(t.updateMine),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> publishType(BuildContext context, TypeDef type) => goOver<void>(
  context,
  _PublishScreen(
    kind: GalleryKind.type,
    id: type.id,
    name: type.name,
    notes: type.notes,
    make: (author, notes, after) => type
        .copyWith(
          author: author,
          notes: notes,
          version: max(type.version, after + 1),
        )
        .toFileText(),
  ),
);

Future<void> publishChecklist(BuildContext context, Checklist list) =>
    goOver<void>(
      context,
      _PublishScreen(
        kind: GalleryKind.checklist,
        id: list.id,
        name: list.name,
        notes: list.notes,
        make: (author, notes, after) => Checklist(
          id: list.id,
          version: max(list.version, after + 1),
          name: list.name,
          author: author,
          notes: notes,
          typeId: list.typeId,
          source: list.source,
          entries: list.entries,
        ).toFileText(),
      ),
    );

/// Shows what becomes public, and helps the author to send it.
class _PublishScreen extends StatefulWidget {
  const _PublishScreen({
    required this.kind,
    required this.id,
    required this.name,
    required this.notes,
    required this.make,
  });
  final GalleryKind kind;
  final String id;
  final String name;
  final String notes;

  /// Makes the text of the file. Its version is more than `after`.
  final String Function(String author, String notes, int after) make;

  @override
  State<_PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends State<_PublishScreen> {
  late final _author = TextEditingController(
    text: context.app.settings.authorName ?? '',
  );

  final _notes = TextEditingController();

  /// The file that is in the gallery now, as far as this device knows.
  GalleryEntry? _before;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _find();
  }

  Future<void> _find() async {
    final index = await context.app.gallery.saved();
    if (!mounted) return;
    setState(() {
      _before = index?.entries
          .where((each) => each.kind == widget.kind && each.id == widget.id)
          .firstOrNull;
      _ready = true;
    });
  }

  @override
  void dispose() {
    _author.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// A new version must tell what it changes.
  bool get _canSend =>
      _ready && (_before == null || _notes.text.trim().isNotEmpty);

  String get _text => widget.make(
    _author.text.trim(),
    _before == null ? widget.notes : _notes.text.trim(),
    _before?.version ?? 0,
  );
  String get _path =>
      _before?.path ??
      GalleryLinks.pathFor(widget.kind, widget.name, id: widget.id);

  Future<void> _send() async {
    final t = context.t;
    final text = _text;
    context.app.settings.authorName = _author.text.trim();
    final page = _before == null
        ? GalleryClient.links.submit(_path, text)
        : (uri: GalleryClient.links.update(_path), fits: false);
    if (!page.fits) {
      // The address of the page cannot hold a long file or a new version.
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      final go = await confirm(
        context,
        title: t.copiedTitle,
        text: _before == null ? t.copiedHelp : t.copiedUpdateHelp,
        yes: t.openGitHub,
      );
      if (!go || !mounted) return;
    }
    await openLink(context, page.uri);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final text = _text;
    final lines = const LineSplitter().convert(text);
    Widget step(int n, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Text('$n', style: context.letters.titleMedium),
          ),
          Expanded(child: Text(text)),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(t.publishName(name: widget.name))),
      body: PageBody(
        children: [
          Text(t.publishHelp),
          const SizedBox(height: 16),
          TextField(
            controller: _author,
            maxLength: 60,
            decoration: InputDecoration(
              labelText: t.authorName,
              helperText: t.authorNameHelp,
              helperMaxLines: 3,
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (_before != null) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _notes,
              maxLength: 2000,
              maxLines: null,
              decoration: InputDecoration(
                labelText: t.whatChanged,
                helperText: t.newVersionHelp(n: _before!.version),
                helperMaxLines: 3,
                counterText: '',
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
          Heading(t.howToSend),
          step(1, t.sendStep1),
          step(2, t.sendStep2),
          step(3, t.sendStep3),
          step(4, t.sendStep4),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: _canSend ? _send : null,
                child: Text(t.openGitHub),
              ),
              OutlinedButton(
                onPressed: !_canSend
                    ? null
                    : () => tryTo(
                        context,
                        () => handOverText(
                          text,
                          name: _path.split('/').last,
                          work: context.app.work,
                        ),
                      ),
                child: Text(t.saveFile),
              ),
            ],
          ),
          Heading(t.becomesPublic),
          Text(_path, style: context.quiet),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SelectableText(
                [
                  ...lines.take(400),
                  if (lines.length > 400) t.moreLines(n: lines.length - 400),
                ].join('\n'),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
