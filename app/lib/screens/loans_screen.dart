import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/queries.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';

bool _isLate(LoanRow loan) =>
    loan.dateReturned == null &&
    loan.dateDue != null &&
    loan.dateDue!.compareTo(today()) < 0;

String _dates(BuildContext context, LoanRow loan) {
  final t = context.t;
  return [
    t.lentOn(date: loan.dateOut),
    if (loan.dateReturned != null)
      t.returnedOn(date: loan.dateReturned!)
    else if (loan.dateDue != null)
      _isLate(loan)
          ? t.lateSince(date: loan.dateDue!)
          : t.dueOn(date: loan.dateDue!),
  ].join(' · ');
}

/// Asks who gets a copy, and records the loan.
Future<void> lendCopy(BuildContext context, String copyId) async {
  final t = context.t;
  final library = context.library;
  final names = await library.borrowers();
  if (!context.mounted) return;
  final borrower = await askText(
    context,
    title: t.lend,
    label: t.borrower,
    yes: t.next,
    suggestions: names,
  );
  if (borrower == null || !context.mounted) return;
  final withDate = await choose<bool>(
    context,
    title: t.askDue,
    choices: [
      Choice(true, t.pickDate, icon: Icons.event_outlined),
      Choice(false, t.noDue, icon: Icons.event_busy_outlined),
    ],
  );
  if (withDate == null || !context.mounted) return;
  String? due;
  if (withDate) {
    due = await askDate(context);
    if (due == null || !context.mounted) return;
  }
  await tryTo(
    context,
    () => library.lend(copyId, borrower: borrower, date: today(), due: due),
  );
}

Future<void> _return(BuildContext context, LoanRow loan) async {
  final t = context.t;
  final store = context.app.store;
  final ok = await tryTo(
    context,
    () => store.write([
      Edit(RecordKind.loan, loan.id, {'returned': today()}),
    ]),
  );
  if (!ok || !context.mounted) return;
  tell(
    context,
    t.isBack,
    action: t.undo,
    onAction: () => store.write([
      Edit(RecordKind.loan, loan.id, {'returned': null}),
    ]),
  );
}

/// Says who has a copy.
class LoanNote extends StatelessWidget {
  const LoanNote(this.loan, {super.key});
  final LoanRow loan;

  @override
  Widget build(BuildContext context) {
    final late = _isLate(loan);
    return Row(
      children: [
        Icon(
          late ? Icons.warning_amber_outlined : Icons.handshake_outlined,
          size: 20,
          color: late ? context.colors.error : null,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${context.t.lentTo(name: loan.borrower)}\n${_dates(context, loan)}',
          ),
        ),
        TextButton(
          onPressed: () => _return(context, loan),
          child: Text(context.t.gotBack),
        ),
      ],
    );
  }
}

class LoansScreen extends StatefulWidget {
  const LoansScreen({super.key});

  @override
  State<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends State<LoansScreen> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final settings = context.app.settings;
    return ListWithDetails(
      list: Scaffold(
        appBar: AppBar(title: Text(t.loans)),
        body: PageBody(
          children: [
            Sideways(
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: true, label: Text(t.lentNow)),
                  ButtonSegment(value: false, label: Text(t.returnedLoans)),
                ],
                selected: {_open},
                onSelectionChanged: (now) => setState(() => _open = now.single),
              ),
            ),
            const SizedBox(height: 8),
            ListenableBuilder(
              listenable: settings,
              builder: (context, _) => SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t.remindLoans),
                subtitle: Text(t.remindLoansHelp),
                value: settings.reminders,
                onChanged: (on) async {
                  final app = context.app;
                  if (on && !await app.reminders.askPermission()) {
                    if (context.mounted) tell(context, t.noReminders);
                    return;
                  }
                  settings.reminders = on;
                  if (context.mounted) {
                    await tryTo(context, app.updateReminders);
                  }
                },
              ),
            ),
            const Divider(),
            Live(
              key: ValueKey(_open),
              stream: () => context.library.watchLoans(open: _open),
              builder: (context, loans) => loans.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.only(top: 40),
                      child: Empty(
                        icon: Icons.handshake_outlined,
                        title: _open ? t.noLoans : t.noReturned,
                        text: _open ? t.noLoansHelp : '',
                      ),
                    )
                  : Column(
                      children: [
                        for (final each in loans)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: _isLate(each.loan)
                                ? Icon(
                                    Icons.warning_amber_outlined,
                                    color: context.colors.error,
                                    semanticLabel: t.late,
                                  )
                                : const Icon(Icons.handshake_outlined),
                            title: Text(each.title),
                            subtitle: Text(
                              '${each.loan.borrower}\n'
                              '${_dates(context, each.loan)}',
                            ),
                            isThreeLine: true,
                            trailing: _open
                                ? TextButton(
                                    onPressed: () =>
                                        _return(context, each.loan),
                                    child: Text(t.gotBack),
                                  )
                                : null,
                            onTap: () => openThing(context, each.thingId),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
