part of 'ui.dart';

class Billing extends StatefulWidget {
  const Billing({super.key});
  @override
  State<Billing> createState() => _BillingState();
}

class _BillingState extends State<Billing> {
  int month = 4;
  final excluded = <String>{};
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final w = model(context);
    final units = w.current.list(flat).map((e) => e.name).toSet();
    final selected = units.difference(excluded);
    List<Voucher> bills = [];
    String? error;
    try {
      bills = w.current.preview(w.year, month, units: selected);
    } on FormatException catch (e) {
      error = e.message;
    } on StateError catch (e) {
      error = e.message;
    }
    final total = bills.fold<int>(0, (a, v) => a + v.amount);
    return frame(
      context,
      'Generate Bills',
      body([
        DropdownButtonFormField<int>(
          initialValue: month,
          decoration: const InputDecoration(labelText: 'Billing month'),
          items: [
            for (int i = 4; i <= 15; i++)
              DropdownMenuItem(
                value: (i - 1) % 12 + 1,
                child: Text(
                  DateFormat('MMMM yyyy').format(DateTime(w.year, i)),
                ),
              ),
          ],
          onChanged: busy ? null : (m) => setState(() => month = m!),
        ),
        gap,
        ExpansionTile(
          title: Text('Flats (${selected.length}/${units.length})'),
          children: [
            for (final unit in units)
              CheckboxListTile(
                title: Text(unit),
                value: selected.contains(unit),
                onChanged: busy
                    ? null
                    : (checked) => setState(() {
                        if (checked == true) {
                          excluded.remove(unit);
                        } else {
                          excluded.add(unit);
                        }
                      }),
              ),
          ],
        ),
        if (error != null) ...[
          TextButton(
            onPressed: () => open(context, 'Home'),
            child: const Text('Review setup'),
          ),
          Text(error),
          gap,
          OutlinedButton(
            onPressed: () => open(context, 'Bill Register'),
            child: const Text('Bill Register'),
          ),
        ] else ...[
          summary('Preview  •  ${bills.length} bills', total),
          for (final b in bills)
            box(
              ExpansionTile(
                title: Text(b.unit, style: bold),
                subtitle: Text(b.memo),
                trailing: Text(money(b.amount), style: bold),
                children: lines(b),
              ),
            ),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    setState(() => busy = true);
                    try {
                      if (await confirm(
                        context,
                        'Post ${bills.length} bills?',
                        '${bills.first.date}   •   ${money(total)}\nPosted bills cannot be edited.',
                      )) {
                        await w.submit(Generate(month, units: selected));
                        if (context.mounted) {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const Report('Bill Register'),
                            ),
                          );
                        }
                      }
                    } catch (e) {
                      if (context.mounted) message(context, e);
                    } finally {
                      if (mounted) setState(() => busy = false);
                    }
                  },
            child: Text('Post bills  •  ${money(total)}'),
          ),
        ],
      ]),
    );
  }
}

Widget summary(String label, int amount) => box(
  Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: muted, fontSize: 13)),
        const SizedBox(height: 4),
        Text(
          money(amount),
          style: const TextStyle(
            fontSize: 26,
            color: navy,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  ),
  color: Colors.white,
);
List<Widget> lines(Voucher v) => [
  for (final e in v.lines.entries)
    ListTile(
      title: Text(e.key),
      trailing: Text('${money(e.value.abs())} ${e.value > 0 ? 'DR' : 'CR'}'),
    ),
];
Widget tile(BuildContext c, Voucher v, {String? asOf}) {
  final s = model(c).current;
  final remaining = s.balance(v, asOf: asOf);
  final status = !v.payable
      ? ''
      : remaining == 0
      ? '  •  Paid'
      : '  •  Due ${money(remaining)}';
  return box(
    ListTile(
      title: Text('${v.unit}  ${v.type} #${v.number}'.trim(), style: bold),
      subtitle: Text(
        '${v.date}$status',
        style: TextStyle(color: remaining == 0 ? green : muted),
      ),
      trailing: Text(money(v.amount), style: bold),
      onTap: () => go(c, Document(v, asOf: asOf)),
    ),
  );
}

class Report extends StatefulWidget {
  final String title;
  final String? unit, initialCutoff;
  const Report(this.title, {super.key, this.unit, this.initialCutoff});
  @override
  State<Report> createState() => _ReportState();
}

class _ReportState extends State<Report> {
  String query = '';
  String? from;
  String status = 'All';
  late String? asOf = widget.initialCutoff;
  @override
  Widget build(BuildContext context) {
    final w = model(context);
    final s = w.current;
    final title = widget.title;
    final books = s.books(w.year, asOf: asOf);
    final items = [
      if (title == 'Charge Item Register')
        for (final bill in books.where((v) => v.type == 'Bill'))
          for (final line in bill.lines.entries)
            if (line.key != debt &&
                '${bill.unit} ${bill.date} ${line.key}'.toLowerCase().contains(
                  query.toLowerCase(),
                ))
              (bill, line.key, -line.value),
    ];
    final trial = s.trial(w.year, asOf: asOf);
    final outstanding = trial[debt] ?? 0;
    final banks = ['Cash', ...s.list('Bank Accounts').map((e) => e.name)];
    final register =
        title.endsWith('Register') && title != 'Charge Item Register';
    final reversed = {
      for (final v in books.where((v) => v.type == 'Reversal')) v.memo,
    };
    String stateOf(Voucher v) => v.type == 'Reversal'
        ? 'Offset'
        : reversed.contains('${v.type} #${v.number}')
        ? 'Reversed'
        : 'Posted';
    final matches = books.reversed
        .where(
          (v) =>
              (widget.unit == null || v.unit == widget.unit) &&
              (from == null || v.date.compareTo(from!) >= 0) &&
              (status == 'All' || stateOf(v) == status) &&
              '${v.unit} ${v.type} ${v.date} ${v.memo} ${v.lines.keys.join(' ')}'
                  .toLowerCase()
                  .contains(query.toLowerCase()) &&
              switch (title) {
                'Receipt Register' => v.registerType == 'Receipt',
                'Opening balances' => v.type == 'Opening',
                'Notes Register' => v.type.endsWith('Note'),
                'Receipts & Payments' => v.lines.keys.any(banks.contains),
                'Sales Register' => [
                  'Sale',
                  'Customer receipt',
                  'Sales credit',
                ].contains(v.registerType),
                'Purchase Register' => [
                  'Purchase entry',
                  'Vendor payment',
                ].contains(v.registerType),
                'Payment Register' => [
                  'Payment',
                  'Vendor payment',
                ].contains(v.registerType),
                'Record Receipt' || 'Member Outstanding' =>
                  v.payable && s.balance(v, asOf: asOf) > 0,
                'Bill Register' => v.type == 'Bill',
                'Member Ledger' => v.unit.isNotEmpty,
                _ => true,
              },
        )
        .toList();
    final total = trial.values.where((n) => n > 0).fold(0, (a, b) => a + b);
    final home = title == 'Home';
    return frame(
      context,
      title,
      body([
        if (!home &&
            ![
              'Bank Reco',
              'Year End Closing',
              'Financial Years',
              'Record Receipt',
            ].contains(title))
          ListTile(
            title: Text('As of ${asOf ?? "year end"}'),
            leading: const Icon(Icons.calendar_today),
            trailing: IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () => setState(() => asOf = null),
            ),
            onTap: () async {
              final date = await showDatePicker(
                context: context,
                firstDate: DateTime(w.year, 4),
                lastDate: DateTime(w.year + 1, 3, 31),
                initialDate:
                    DateTime.tryParse(asOf ?? '') ??
                    DateTime(w.year + 1, 3, 31),
              );
              if (date != null && mounted) {
                setState(() {
                  asOf = iso(date);
                  if (from != null && from!.compareTo(asOf!) > 0) from = null;
                });
              }
            },
          ),
        if (title == 'General Ledger' || title == 'Member Ledger')
          LedgerView(
            member: title == 'Member Ledger',
            unit: widget.unit,
            asOf: asOf,
          )
        else if (title == 'Bill Reminder')
          ReminderPreview(asOf ?? iso(DateTime(w.year + 1, 3, 31)))
        else if (managementReports.containsKey(title))
          ManagementRegister(
            managementReports[title]!,
            asOf ?? iso(DateTime(w.year + 1, 3, 31)),
          )
        else if (title == 'Charge Item Register') ...[
          search(
            'Search charge, flat or date',
            (value) => setState(() => query = value.trim()),
          ),
          summary(
            '${items.length} posted items',
            items.fold<int>(0, (n, item) => n + item.$3),
          ),
          if (items.isEmpty) const Text('No matching posted charges'),
          for (final (bill, head, amount) in items)
            ListTile(
              title: Text(head),
              subtitle: Text(
                '${bill.unit} • ${bill.date} • Bill #${bill.number}',
              ),
              trailing: Text(money(amount)),
              onTap: () => go(context, Document(bill, asOf: asOf)),
            ),
        ] else if (title == 'Bank Reco') ...[
          if (banks.length > 1)
            FilledButton(
              onPressed: () => open(context, 'Statement import'),
              child: const Text('Import statement'),
            ),
          if (banks.length == 1)
            FilledButton(
              onPressed: () => open(context, 'Bank Accounts'),
              child: const Text('Set up bank accounts'),
            ),
          for (final bank in banks.skip(1)) ...[
            heading(bank),
            if (s
                .statementRows(w.year)
                .any((e) => e.fields['Bank'] == bank)) ...[
              Text(
                'Movement difference  ${money(s.statementRows(w.year).where((e) => e.fields['Bank'] == bank).fold<int>(0, (n, e) => n + int.parse(e.fields['Amount']!)) - (trial[bank] ?? 0))}',
              ),
              for (final row
                  in s
                      .statementRows(w.year)
                      .where((e) => e.fields['Bank'] == bank))
                ListTile(
                  title: Text(
                    '${row.name}  ${money(int.parse(row.fields['Amount']!))}',
                  ),
                  subtitle: Text(row.fields['Date']!),
                  trailing: PopupMenuButton<int>(
                    onSelected: (number) async {
                      try {
                        await w.submit(
                          MatchStatement(row.id, number == 0 ? null : number),
                        );
                      } catch (e) {
                        if (context.mounted) message(context, e);
                      }
                    },
                    itemBuilder: (_) => [
                      if (s.matched(row.id) != null)
                        const PopupMenuItem(value: 0, child: Text('Unmatch'))
                      else
                        for (final v in books.where(
                          (v) =>
                              v.lines[bank]?.toString() ==
                                  row.fields['Amount'] &&
                              !s.isCleared(v, bank),
                        ))
                          PopupMenuItem(
                            value: v.number,
                            child: Text('${v.type} #${v.number}'),
                          ),
                    ],
                    child: Text(
                      s.matched(row.id) == null
                          ? 'Unmatched ▾'
                          : 'Matched #${s.matched(row.id)} ▾',
                    ),
                  ),
                ),
            ],
            if (!books.any((v) => v.lines.containsKey(bank)))
              const Text('No bank entries this year'),
            for (final v in books.where((v) => v.lines.containsKey(bank)))
              box(
                ListTile(
                  title: Text(
                    '${v.type} #${v.number}    ${money(v.lines[bank]!)}',
                  ),
                  subtitle: Text(v.date),
                  trailing: s.isCleared(v, bank)
                      ? const Text('Cleared')
                      : TextButton(
                          onPressed: () async {
                            try {
                              if (await confirm(
                                context,
                                'Mark as cleared?',
                                '$bank  •  ${money(v.lines[bank]!)}',
                              )) {
                                await w.submit(Reconcile(v.number, bank));
                              }
                            } catch (e) {
                              if (context.mounted) message(context, e);
                            }
                          },
                          child: const Text('Mark cleared'),
                        ),
                ),
              ),
          ],
        ] else if (title == 'Year End Closing') ...[
          heading('Year-end review  •  ${fy(w.year)}'),
          summary('Outstanding to review', outstanding),
          ListTile(
            title: const Text('Trial balance difference'),
            trailing: Text(money(trial.values.fold(0, (a, b) => a + b))),
            onTap: () => open(context, 'Trial Balance'),
          ),
          ListTile(
            title: const Text('Review bank reconciliation'),
            onTap: () => open(context, 'Bank Reco'),
          ),
          if (s.closed(w.year))
            heading('Closed')
          else
            FilledButton(
              onPressed: () async {
                try {
                  if (await confirm(
                    context,
                    'Close ${fy(w.year)}?',
                    'Local demo only. Lock this year and carry assets, liabilities and member balances into the empty next year. Income less expenses goes to retained surplus.',
                  )) {
                    await w.submit(const CloseYear());
                  }
                } catch (e) {
                  if (context.mounted) message(context, e);
                }
              },
              child: const Text('Close demo year'),
            ),
        ] else if (home) ...[
          summary('Member outstanding', outstanding),
          heading('Society setup'),
          for (final kind in [
            'Buildings',
            'Wings',
            flat,
            owner,
            charge,
            allocation,
            policy,
          ])
            box(
              ListTile(
                leading: Icon(
                  s.list(kind).isEmpty
                      ? Icons.add_circle_outline
                      : Icons.check_circle,
                  color: s.list(kind).isEmpty ? blue : green,
                ),
                title: Text(kind),
                trailing: Text('${s.list(kind).length}'),
                onTap: () => open(context, kind),
              ),
            ),
          FilledButton(
            onPressed: () => open(context, 'Generate Bills'),
            child: const Text('Generate Bills'),
          ),
          gap,
          OutlinedButton(
            onPressed: () => open(context, 'Record Receipt'),
            child: const Text('Record Receipt'),
          ),
        ] else if (title == 'Financial Years') ...[
          for (final year in s.years)
            box(
              ListTile(
                title: Text(fy(year)),
                trailing: year == w.year
                    ? const Icon(Icons.check, color: green)
                    : null,
                onTap: () => w.select(s, year),
              ),
            ),
          FilledButton(
            onPressed: () => go(context, const Editor('New financial year')),
            child: const Text('Add financial year'),
          ),
        ] else if (title == 'Income & Expenditure' ||
            title == 'Balance Sheet') ...[
          summary(
            'Net surplus',
            -trial.entries
                .where((e) => ['Income', 'Expense'].contains(s.nature(e.key)))
                .fold<int>(0, (a, e) => a + e.value),
          ),
          for (final group
              in title == 'Balance Sheet'
                  ? ['Assets', 'Liabilities']
                  : ['Income', 'Expense']) ...[
            heading(group),
            for (final e in trial.entries.where(
              (e) => s.nature(e.key) == group,
            ))
              ListTile(
                title: Text(e.key),
                trailing: Text(
                  '${money(e.value.abs())} ${e.value < 0 ? "CR" : "DR"}',
                ),
              ),
          ],
        ] else if (title == 'Trial Balance' || title == 'Bank & Cash') ...[
          if (title == 'Trial Balance')
            summary('Total debit  =  Total credit', total),
          for (final key in title == 'Bank & Cash' ? banks : trial.keys)
            box(
              ExpansionTile(
                title: Text(key),
                subtitle: Text(
                  '${money((trial[key] ?? 0).abs())} ${(trial[key] ?? 0) < 0 ? 'CR' : 'DR'}',
                  style: bold,
                ),
                children: [
                  for (final v in books.where((v) => v.lines.containsKey(key)))
                    tile(context, v, asOf: asOf),
                ],
              ),
            ),
        ] else ...[
          if (title == 'Member Outstanding')
            summary('Total outstanding', outstanding),
          if (title == 'Download Center')
            heading('Select a voucher to print or save as PDF'),
          if (title == 'Record Receipt') heading('Select an unpaid bill'),
          if (register) ...[
            ListTile(
              title: Text('From ${from ?? "year start"}'),
              leading: const Icon(Icons.date_range),
              trailing: IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () => setState(() => from = null),
              ),
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  firstDate: DateTime(w.year, 4),
                  lastDate:
                      DateTime.tryParse(asOf ?? '') ??
                      DateTime(w.year + 1, 3, 31),
                  initialDate:
                      DateTime.tryParse(from ?? '') ?? DateTime(w.year, 4),
                );
                if (mounted && date != null) setState(() => from = iso(date));
              },
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final value in ['All', 'Posted', 'Reversed', 'Offset'])
                  ChoiceChip(
                    label: Text(value),
                    selected: status == value,
                    onSelected: (_) => setState(() => status = value),
                  ),
              ],
            ),
            gap,
          ],
          search(
            'Search flat, account or date',
            (value) => setState(() => query = value),
          ),
          gap,
          if (matches.isNotEmpty) ...[
            Text('${matches.length} records', style: bold),
            if (title == 'Bill Register')
              heading(
                'Billed ${money(matches.fold<int>(0, (a, b) => a + b.amount))}',
              ),
            if (title == 'Receipt Register') ...[
              Text(
                'Gross receipts ${money(matches.where((v) => v.type == "Receipt").fold<int>(0, (n, v) => n + v.amount))}',
              ),
              heading(
                'Net receipts ${money(matches.fold<int>(0, (n, v) => n - (v.lines[debt] ?? 0)))}',
              ),
            ],
            if (title == 'Download Center' || title == 'Bill Register')
              OutlinedButton.icon(
                icon: const Icon(Icons.print),
                label: const Text('Print filtered register'),
                onPressed: () async {
                  try {
                    final pdf = registerPdf(s, w.year, title, matches, asOf);
                    await Printing.layoutPdf(
                      name: 'Register-${w.year}.pdf',
                      onLayout: (_) => pdf.save(),
                    );
                  } catch (e) {
                    if (context.mounted) {
                      message(context, 'Unable to print register');
                    }
                  }
                },
              ),
            if (title == 'Member Outstanding')
              for (final unit in matches.map((v) => v.unit).toSet())
                ListTile(
                  title: Text(unit),
                  subtitle: Text(
                    s.ownerAt(unit, asOf ?? iso(DateTime.now()))?.name ??
                        'No owner',
                  ),
                  trailing: Text(money(s.member(w.year, unit, asOf: asOf))),
                  onTap: () => go(
                    context,
                    Report('Member Ledger', unit: unit, initialCutoff: asOf),
                  ),
                ),
          ],
          if (matches.isEmpty) const Text('No matching transactions'),
          for (final v in matches) ...[
            if (register && stateOf(v) != 'Posted')
              Text('${stateOf(v)} • #${v.number}'),
            tile(context, v, asOf: asOf),
          ],
        ],
      ]),
    );
  }
}

pw.Document registerPdf(
  Society s,
  int year,
  String title,
  List<Voucher> rows,
  String? asOf,
) {
  final scope = s.books(year, asOf: asOf).toSet();
  require(
    rows.isNotEmpty && rows.every(scope.contains),
    'Invalid register scope',
  );
  final pdf = pw.Document();
  if (rows.every((v) => v.type == 'Bill')) {
    for (final v in rows) {
      pdf.addPage(buildBillPdfPage(s, v, asOf: asOf));
    }
    return pdf;
  }
  pdf.addPage(
    pw.MultiPage(
      build: (_) => [
        pw.Header(text: _pdfSafe(s.name)),
        pw.Text(
          _pdfSafe('$title   FY $year   ${asOf ?? ""}   ${rows.length} records'),
        ),
        for (final v in rows) ...[
          pw.Divider(),
          pw.Text(
            _pdfSafe(
              '${v.type} #${v.number}    ${v.unit}    ${v.date}    INR ${decimal(v.amount)}',
            ),
          ),
          pw.Text(_pdfSafe(v.memo)),
          if (v.payable)
            pw.Text('Due INR ${decimal(s.balance(v, asOf: asOf))}'),
        ],
      ],
    ),
  );
  return pdf;
}

class Document extends StatelessWidget {
  final Voucher v;
  final String? asOf;
  const Document(this.v, {this.asOf, super.key});
  @override
  Widget build(BuildContext context) {
    final w = model(context);
    final s = w.current;
    final rows = s.books(v.year, asOf: asOf);
    final audit = s.history
        .where(
          (e) =>
              e['first'] != null &&
              e['first'] <= v.number &&
              e['last'] >= v.number,
        )
        .firstOrNull;
    final reversed = rows.any((entry) => entry.reverses(v));
    final title = '${v.type} #${v.number}';
    return frame(
      context,
      title,
      Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
        if (v.type == 'Bill') ...[
          panel(
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  Text(
                    'Outstanding   ${money(s.balance(v, asOf: asOf))}',
                    style: bold.copyWith(fontSize: 15),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (asOf == null && !s.closed(w.year) && s.balance(v) > 0)
                        FilledButton(
                          onPressed: () =>
                              go(context, Editor('Receipt', bill: v)),
                          child: const Text('Record Receipt'),
                        ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: const Text('Print / Save PDF'),
                        onPressed: () async {
                          try {
                            final pdf = pw.Document();
                            pdf.addPage(buildBillPdfPage(s, v, asOf: asOf));
                            await Printing.layoutPdf(
                              name: '${v.type}-${v.number}.pdf',
                              onLayout: (_) => pdf.save(),
                            );
                          } catch (e) {
                            if (context.mounted) {
                              message(context, 'Unable to print PDF');
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          gap,
          MaintenanceBillPreview(s, v, asOf: asOf),
          gap,
          if (audit != null) Text('${audit['actor']} • ${audit['time']}'),
          if (asOf != null) Text('As of $asOf'),
          box(
            ExpansionTile(
              title: const Text('Journal entries'),
              initiallyExpanded: true,
              children: lines(v),
            ),
          ),
          for (final r in rows.where((r) => r.appliedTo(v.number) != 0))
            tile(context, r, asOf: asOf),
        ] else ...[
          summary('${v.unit}   •   ${v.date}', v.amount),
          heading(v.memo),
          if (audit != null) Text('${audit['actor']} • ${audit['time']}'),
          if (asOf != null) Text('As of $asOf'),
          if (v.details.containsKey('reason')) Text(v.details['reason']!),
          box(Column(children: lines(v))),
          if (v.payable) ...[
            heading('Outstanding   ${money(s.balance(v, asOf: asOf))}'),
            if (asOf == null && !s.closed(w.year) && s.balance(v) > 0)
              FilledButton(
                onPressed: () => go(context, Editor('Receipt', bill: v)),
                child: const Text('Record Receipt'),
              ),
            gap,
            for (final r in rows.where((r) => r.appliedTo(v.number) != 0))
              tile(context, r, asOf: asOf),
          ],
        ],
        if (s.canReverseType(v) && asOf == null && !s.closed(w.year))
          if (reversed)
            heading('Reversed')
          else
            OutlinedButton(
              onPressed: () async {
                try {
                  final date = await showDatePicker(
                    context: context,
                    firstDate: DateTime.parse(v.date),
                    lastDate: DateTime(w.year + 1, 3, 31),
                    initialDate: DateTime.parse(v.date),
                  );
                  if (date == null || !context.mounted) return;
                  String reason = '';
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(
                        'Reverse ${money(v.amount)} on ${iso(date)}?',
                      ),
                      content: TextField(
                        decoration: const InputDecoration(labelText: 'Reason'),
                        onChanged: (value) => reason = value,
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Confirm'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await w.submit(
                      Reverse(v.number, date: iso(date), reason: reason),
                    );
                  }
                } catch (e) {
                  if (context.mounted) message(context, e);
                }
              },
              child: Text('Reverse ${v.type.toLowerCase()}'),
            ),
        if (v.type != 'Bill') ...[
          gap,
          OutlinedButton.icon(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Print / Save PDF'),
            onPressed: () async {
              try {
                final pdf = pw.Document();
                pdf.addPage(
                  pw.MultiPage(
                    build: (_) => [
                      pw.Header(
                        text: _pdfSafe(
                          v.details['society'] ?? audit?['society'] ?? s.name,
                        ),
                      ),
                      pw.Text(_pdfSafe('$title    ${v.date}   ${v.unit}')),
                      pw.SizedBox(height: 16),
                      pw.Text(_pdfSafe(v.memo)),
                      if (v.payable)
                        pw.Text(
                          'Outstanding INR ${decimal(s.balance(v, asOf: asOf))}  ${asOf ?? ""}',
                        ),
                      if (v.details.containsKey('reason'))
                        pw.Text(_pdfSafe(v.details['reason']!)),
                      pw.Divider(),
                      for (final e in v.lines.entries)
                        pw.Text(
                          _pdfSafe(
                            '${e.key}    INR ${decimal(e.value.abs())}  ${e.value > 0 ? 'DR' : 'CR'}',
                          ),
                        ),
                      pw.Divider(),
                      pw.Text('Total INR ${decimal(v.amount)}'),
                      if (reversed) pw.Text('REVERSED'),
                    ],
                  ),
                );
                await Printing.layoutPdf(
                  name: '${v.type}-${v.number}.pdf',
                  onLayout: (_) => pdf.save(),
                );
              } catch (e) {
                if (context.mounted) message(context, 'Unable to print PDF');
              }
            },
          ),
        ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
