import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/texts.dart';
import 'scope.dart';

/// Shows a short message at the bottom.
void tell(
  BuildContext context,
  String text, {
  String? action,
  Future<void> Function()? onAction,
}) {
  final bar = ScaffoldMessenger.maybeOf(context);
  bar
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        action: action == null
            ? null
            : SnackBarAction(
                label: action,
                onPressed: () => unawaited(tryTo(context, onAction!)),
              ),
        persist: false,
        duration: Duration(seconds: action == null ? 4 : 8),
      ),
    );
}

/// Asks a question with yes or no.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  String text = '',
  required String yes,
  String? no,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: text.isEmpty
            ? null
            : ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(child: Text(text)),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(no ?? context.t.cancel),
          ),
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;

/// Asks if the changes that are not saved can go.
Future<bool> confirmDiscard(BuildContext context) => confirm(
  context,
  title: context.t.discardTitle,
  yes: context.t.discard,
  no: context.t.keepEditing,
);

/// Keeps a dialog open after a tap beside it or after Back, until the user says
/// that the text can go. The button "Cancel" closes it at once.
class KeepsText extends StatelessWidget {
  const KeepsText({super.key, required this.changed, required this.child});
  final bool changed;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !changed,
    onPopInvokedWithResult: (popped, _) async {
      if (popped) return;
      final yes = await confirmDiscard(context);
      if (yes && context.mounted) Navigator.pop(context);
    },
    child: child,
  );
}

/// Asks for one line of text. Gives null if the user stops.
Future<String?> askText(
  BuildContext context, {
  required String title,
  String label = '',
  String initial = '',
  String? help,
  String? yes,
  bool secret = false,
  bool mayBeEmpty = false,
  int lines = 1,
  String? Function(String text)? problem,
  Iterable<String> suggestions = const [],
}) => showDialog<String>(
  context: context,
  builder: (context) => _TextDialog(
    title: title,
    label: label,
    initial: initial,
    help: help,
    yes: yes,
    secret: secret,
    mayBeEmpty: mayBeEmpty,
    lines: lines,
    problem: problem,
    suggestions: suggestions.toList(),
  ),
);

class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.help,
    required this.yes,
    required this.secret,
    required this.mayBeEmpty,
    required this.lines,
    required this.problem,
    required this.suggestions,
  });

  final String title;
  final String label;
  final String initial;
  final String? help;
  final String? yes;
  final bool secret;
  final bool mayBeEmpty;
  final int lines;
  final String? Function(String text)? problem;
  final List<String> suggestions;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _text = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );
  String? _problem;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final text = widget.secret ? _text.text : _text.text.trim();
    if (text.isEmpty && !widget.mayBeEmpty) return;
    final problem = widget.problem?.call(text);
    if (problem != null) {
      setState(() => _problem = problem);
    } else {
      Navigator.pop(context, text);
    }
  }

  @override
  Widget build(BuildContext context) => KeepsText(
    changed: _text.text != widget.initial,
    child: AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              TextField(
                controller: _text,
                autofocus: true,
                obscureText: widget.secret,
                autocorrect: !widget.secret,
                enableSuggestions: !widget.secret,
                minLines: widget.lines,
                maxLines: widget.lines == 1 ? 1 : 12,
                inputFormatters: [
                  // An old text can be longer, and an edit must not cut it.
                  LengthLimitingTextInputFormatter(
                    max(maxLongText, widget.initial.length),
                  ),
                ],
                onChanged: (_) => setState(() => _problem = null),
                onSubmitted: widget.lines == 1 ? (_) => _done() : null,
                decoration: InputDecoration(
                  labelText: widget.label.isEmpty ? null : widget.label,
                  helperText: widget.help,
                  helperMaxLines: 6,
                  errorText: _problem,
                  errorMaxLines: 4,
                ),
              ),
              if (widget.suggestions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final each
                        in widget.suggestions
                            .where(
                              (s) =>
                                  foldText(s).contains(foldText(_text.text)) &&
                                  s != _text.text,
                            )
                            .take(8))
                      ActionChip(
                        label: Text(each),
                        onPressed: () => setState(() => _text.text = each),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t.cancel),
        ),
        FilledButton(
          onPressed: _text.text.trim().isEmpty && !widget.mayBeEmpty
              ? null
              : _done,
          child: Text(widget.yes ?? context.t.save),
        ),
      ],
    ),
  );
}

/// One entry of a menu or of a list to choose from.
class Choice<T> {
  const Choice(this.value, this.label, {this.icon, this.detail, this.on});
  final T value;
  final String label;
  final IconData? icon;
  final String? detail;

  /// Shows that this one is selected now.
  final bool? on;
}

/// Lets the user select one entry, in a sheet or in a dialog.
Future<T?> choose<T>(
  BuildContext context, {
  required String title,
  required List<Choice<T>> choices,
  String? text,
}) {
  Widget list(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      if (text != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(text),
        ),
      Flexible(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            for (final each in choices)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                leading: each.icon == null ? null : Icon(each.icon),
                title: Text(each.label),
                subtitle: each.detail == null ? null : Text(each.detail!),
                trailing: each.on ?? false ? const Icon(Icons.check) : null,
                selected: each.on ?? false,
                onTap: () => Navigator.pop(context, each.value),
              ),
          ],
        ),
      ),
    ],
  );
  if (MediaQuery.sizeOf(context).width >= 700) {
    return showDialog<T>(
      context: context,
      builder: (context) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440, maxHeight: 640),
          child: list(context),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    builder: list,
  );
}

/// Asks for a date. It accepts a full date only.
Future<String?> askDate(BuildContext context, {String? initial}) async {
  final now = DateTime.now();
  final picked = await showDatePicker(
    context: context,
    initialDate: DateTime.tryParse(initial ?? '') ?? now,
    firstDate: DateTime(1000),
    lastDate: DateTime(now.year + 50),
  );
  return picked == null ? null : dateText(picked);
}

String dateText(DateTime date) =>
    '${'${date.year}'.padLeft(4, '0')}-${'${date.month}'.padLeft(2, '0')}'
    '-${'${date.day}'.padLeft(2, '0')}';

String today() => dateText(DateTime.now());

/// Runs a long job with its progress and a button that stops it.
///
/// Gives null if the user stopped it, or if it failed. A fault shows in a
/// dialog with its reason.
Future<T?> withProgress<T>(
  BuildContext context,
  String title,
  Future<T> Function(Report report, Cancel cancel) work, {
  bool canStop = true,
}) async {
  final part = ValueNotifier<double?>(null);
  final cancel = Cancel();
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 360,
          child: ValueListenableBuilder(
            valueListenable: part,
            builder: (context, value, _) => LinearProgressIndicator(
              value: value == null || value <= 0 ? null : value.clamp(0, 1),
              semanticsLabel: title,
            ),
          ),
        ),
        actions: [
          if (canStop)
            TextButton(onPressed: cancel.stop, child: Text(context.t.cancel)),
        ],
      ),
    ),
  );
  unawaited(navigator.push(route));
  void close() {
    if (route.isActive) navigator.removeRoute(route);
  }

  try {
    final result = await work((value) => part.value = value, cancel);
    close();
    return result;
  } on CancelledException {
    close();
    return null;
  } on Object catch (error) {
    close();
    if (context.mounted) await showProblem(context, error);
    return null;
  } finally {
    part.dispose();
  }
}

/// Runs a short action, and shows its fault.
Future<bool> tryTo(BuildContext context, Future<void> Function() work) async {
  try {
    await work();
    return true;
  } on Object catch (error) {
    if (context.mounted) await showProblem(context, error);
    return false;
  }
}

Future<void> showProblem(BuildContext context, Object error) =>
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t.didNotWork),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            child: SelectableText(problemText(context.t, error)),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.t.ok),
          ),
        ],
      ),
    );

/// Tells the user what went wrong, in words.
String problemText(Texts t, Object error) =>
    databaseProblem(t, error) ?? _otherProblem(t, error);

/// Gives null if the error is not a known fault of the database. The technical
/// text is under the sentence, for a report.
String? databaseProblem(Texts t, Object error) {
  final text = switch (DatabaseFault.of(error)) {
    DatabaseFault.full => t.diskFull,
    DatabaseFault.noWrite => t.dataNoWrite,
    DatabaseFault.damaged => t.dataDamaged,
    null => null,
  };
  return text == null ? null : '$text\n\n$error';
}

String _otherProblem(Texts t, Object error) => switch (error) {
  LookupException(problem: LookupProblem.offline) => t.lookupOffline,
  LookupException(problem: LookupProblem.notFound) => t.lookupNotFound,
  LookupException(problem: LookupProblem.busy) => t.lookupBusy,
  LookupException(problem: LookupProblem.needsKey) => t.lookupNeedsKey,
  LookupException(problem: LookupProblem.keyRefused) => t.lookupKeyRefused,
  LookupException(problem: LookupProblem.badAnswer) => t.lookupBadAnswer,
  LookupException(problem: LookupProblem.refused) => t.lookupRefused,
  WrongPasswordException() => t.wrongPassword,
  SyncException(:final stop) => syncProblem(t, stop),
  FileSystemException(:final osError?) => t.fileProblem(
    reason: osError.message,
  ),
  FileSystemException(:final message) => t.fileProblem(reason: message),
  InvalidFileException() || BackupPlaceException() => '$error',
  FormatException() => t.badFile,
  _ => t.unknownProblem(reason: '$error'),
};

String syncProblem(Texts t, SyncStop stop) => switch (stop) {
  SyncStop.notLinked => t.syncNotLinked,
  SyncStop.removed => t.syncRemoved,
  SyncStop.removedHere => t.syncRemovedHere,
  SyncStop.updateThis => t.syncUpdateThis,
  SyncStop.updateOther => t.syncUpdateOther,
  SyncStop.clock => t.syncClock,
  SyncStop.linkClosed => t.syncLinkClosed,
  SyncStop.linkWrong => t.syncLinkWrong,
  SyncStop.linkDeclined => t.syncLinkDeclined,
  SyncStop.damaged => t.syncDamaged,
  SyncStop.lost => t.syncLost,
};

/// Opens a page in the browser of the user.
Future<void> openLink(BuildContext context, Uri uri) async {
  if (!uri.isScheme('https') && !uri.isScheme('http')) return;
  final opened = await launchUrl(
    uri,
    mode: LaunchMode.externalApplication,
  ).catchError((_) => false);
  if (!opened && context.mounted) {
    tell(context, context.t.noBrowser(address: '$uri'));
  }
}
