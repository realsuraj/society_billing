part of 'ui.dart';

const schemas = <String, List<String>>{
  'Opening Balance- Member': ['Flat', 'Side', 'Amount'],
  'Customers': ['Name', 'Phone?', 'Address?'],
  'Vendors': ['Name', 'Phone?', 'Address?'],
  'Staff Users': ['Name', 'Email?', 'Phone?'],
  'Groups': ['Name', 'Group'],
  'Debit Note': [
    'Bill',
    'Charge account',
    'Amount',
    'Posting date',
    'Narration',
  ],
  'Credit Note': [
    'Bill',
    'Charge account',
    'Amount',
    'Posting date',
    'Narration',
  ],
  'Joined Flat': ['Reference', 'Flat', 'Linked flat', 'Notes?'],
  'Local Users': ['Name', 'Role', 'Email?'],
  'Broadcast Drafts': ['Title', 'Message', 'Audience'],
  'Sale': ['Customer', 'Reference', 'Posting date', 'Rows', 'Narration?'],
  'Customer receipt': [
    'Customer',
    'Reference',
    'Posting date',
    'Account',
    'Amount',
  ],
  'Sales credit': [
    'Customer',
    'Reference',
    'Posting date',
    'Rows',
    'Narration',
  ],
  'Vendor payment': [
    'Vendor',
    'Reference',
    'Posting date',
    'Account',
    'Amount',
  ],
  'Statement import': ['Bank', 'Statement'],
  'Purchase entry': [
    'Vendor',
    'Reference',
    'Posting date',
    'Rows',
    'Narration?',
  ],
  'Add Society': ['Name', 'City', 'Address?', 'Registration?', 'Starting year'],
  'Society Profile': [
    'Name',
    'City',
    'Address?',
    'Registration?',
    'Phone?',
    'Email?',
  ],
  'Buildings': ['Name', 'Code?', 'Notes?'],
  'Wings': ['Code', 'Building', 'Floors?'],
  flat: [
    'Number',
    'Wing',
    'Area',
    'Terrace?',
    'BHK?',
    'Floor?',
    'Usage',
    'Intercom?',
  ],
  owner: [
    'Name',
    'Flat',
    'Start date',
    'Phone?',
    'Email?',
    'Address?',
    'Occupation?',
    'Joined owner 1?',
    'Joined owner 2?',
    'Joined owner 3?',
    'Joined owner 4?',
    'Joined owner 5?',
    'Nominee 1?',
    'Nominee 2?',
    'Nominee 3?',
    'Nominee 4?',
    'Nominee 5?',
  ],
  'Membership Category': ['Name', 'Fee', 'Notes?'],
  'Membership': [
    'Membership number',
    'Member status',
    'Flat',
    'Category',
    'Full name',
    'Join date',
  ],
  'Share Management': [
    'Certificate',
    'Member',
    'Range',
    'Issue date',
    'Denomination?',
  ],
  'Nomination': ['Name', 'Member', 'Relationship', 'Percentage', 'Start date'],
  'Parking': ['Slot', 'Flat', 'Vehicle', 'Class', 'Start date?', 'End date?'],
  'Tenant': ['Name', 'Flat', 'Start date', 'End date', 'Phone?'],
  'Loan & Lien': [
    'Reference',
    'Flat',
    'Lender',
    'Start date',
    'End date?',
    'Notes?',
  ],
  'Caretaker / POA': ['Name', 'Flat', 'Authority', 'Start date', 'End date'],
  'Committee Posts': ['Title'],
  'Managing Committee': ['Name', 'Post', 'Start date', 'End date'],
  'Meetings': ['Title', 'Meeting date', 'Minutes?'],
  'Notices': ['Title', 'Issue date', 'Message'],
  'Complaints': ['Title', 'Flat', 'Status', 'Notes?'],
  charge: ['Name', 'Rate', 'Basis', 'Tier rates?', 'Start date?', 'End date?'],
  allocation: [
    'Charge',
    'Flat',
    'Start date?',
    'End date?',
    'Override rate?',
    'Reason?',
    'Period?',
    'Previous?',
    'Current?',
  ],
  policy: [
    'Bill day',
    'Due after days',
    'Frequency',
    'Timing',
    'Annual interest %?',
    'Grace days?',
    'Message?',
  ],
  'Bank Accounts': ['Name', 'Branch?', 'Notes?'],
  'Ledgers': ['Name', 'Group'],
  'New financial year': ['Starting year'],
  'Receipt': ['Amount', 'Allocation', 'Account', 'Posting date', 'Reference?'],
  'Payment': ['Amount', 'Debit', 'Account', 'Posting date', 'Narration'],
  'Journal': ['Reference', 'Posting date', 'Rows', 'Narration'],
  'Contra': ['Amount', 'Debit', 'Credit', 'Posting date', 'Narration'],
};
const transfers = [
  'Customer receipt',
  'Sales credit',
  'Vendor payment',
  'Statement import',
  'Debit Note',
  'Credit Note',
  'Payment',
  'Journal',
  'Contra',
  'Sale',
  'Purchase entry',
];

class Records extends StatefulWidget {
  final String kind;
  final Fields filter;
  const Records(this.kind, {this.filter = const {}, super.key});
  @override
  State<Records> createState() => _RecordsState();
}

class _RecordsState extends State<Records> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final s = model(context).current;
    final kind = widget.kind;
    final items = s
        .list(kind)
        .where(
          (e) =>
              widget.filter.entries.every(
                (f) =>
                    e.fields[f.key] == f.value ||
                    f.key == 'Wing' &&
                        s
                            .list('Wings')
                            .any(
                              (wing) =>
                                  wing.link == f.value &&
                                  wing.name == e.fields['Wing'],
                            ),
              ) &&
              e.fields.values
                  .join(' ')
                  .toLowerCase()
                  .contains(query.toLowerCase()),
        )
        .toList();
    return frame(
      context,
      kind,
      body([
        if (widget.filter.isNotEmpty) heading(widget.filter.values.join(' • ')),
        search('Search records', (v) => setState(() => query = v)),
        gap,
        if (items.isEmpty) Text('No matching records in $kind'),
        if (MediaQuery.sizeOf(context).width >= 960 && items.isNotEmpty)
          panel(
            LayoutBuilder(
              builder: (context, space) {
                final keys = schemas[kind]!
                    .take(4)
                    .map((field) => field.replaceAll('?', ''))
                    .toList();
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: space.maxWidth),
                    child: DataTable(
                      headingRowColor: const WidgetStatePropertyAll(
                        tableHeader,
                      ),
                      dividerThickness: 0.7,
                      headingTextStyle: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xff3e564d),
                        fontWeight: FontWeight.w600,
                      ),
                      columns: [
                        for (final key in keys)
                          DataColumn(label: Text(key.toUpperCase())),
                        const DataColumn(label: Text('EDIT')),
                      ],
                      rows: [
                        for (final e in items)
                          DataRow(
                            cells: [
                              for (final key in keys)
                                DataCell(
                                  Text(e.fields[key] ?? ''),
                                  onTap: () => go(context, Detail(e.id)),
                                ),
                              DataCell(
                                IconButton(
                                  tooltip: 'Edit',
                                  onPressed: () => go(
                                    context,
                                    kind == owner
                                        ? OwnerEditor(existing: e)
                                        : Editor(kind, existing: e),
                                  ),
                                  icon: const Icon(Icons.edit, color: green),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          )
        else
          for (final e in items)
            box(
              ListTile(
                title: Text(e.name, style: bold),
                subtitle: Text(
                  e.fields.entries
                      .skip(1)
                      .where((f) => f.value.isNotEmpty)
                      .take(3)
                      .map((f) => '${f.key} ${f.value}')
                      .join('  ·  '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => go(context, Detail(e.id)),
              ),
            ),
      ]),
      action: FloatingActionButton.extended(
        onPressed: () => go(
          context,
          kind == owner
              ? OwnerEditor(preset: widget.filter)
              : Editor(kind, preset: widget.filter),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
    );
  }
}

class Detail extends StatelessWidget {
  final int id;
  const Detail(this.id, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = model(context).current;
    final item = s.entries.firstWhere((e) => e.id == id);
    final links = switch (item.kind) {
      'Buildings' => ['Wings'],
      'Wings' => [flat],
      flat => [owner, 'Membership', 'Parking', 'Tenant', allocation],
      charge => [allocation],
      _ => <String>[],
    };
    final unit = item.fields['Flat'];
    final currentDate = iso(DateTime.now());
    return frame(
      context,
      item.kind,
      body([
        heading(item.name),
        if (item.kind == 'Share Management' &&
            item.fields['Denomination']?.isNotEmpty == true)
          Text('Certificate value ${money(shareValue(item.fields))}'),
        if (unit != null)
          Text('Owner • ${s.ownerAt(unit, currentDate)?.name ?? "Unassigned"}'),
        if (item.fields.containsKey('End date'))
          Text(
            effective(item.fields, currentDate)
                ? 'Active'
                : 'Outside effective dates',
          ),
        for (final event in s.history.where((h) => h['entry'] == id))
          ExpansionTile(
            title: Text('Previous details • ${event['time']}'),
            children: [
              for (final e in Fields.from(event['previous']).entries)
                ListTile(title: Text(e.key), subtitle: Text(e.value)),
            ],
          ),
        box(
          Column(
            children: [
              for (final f in item.fields.entries.where(
                (f) => f.value.isNotEmpty,
              ))
                ListTile(
                  title: Text(f.key),
                  subtitle: Text(f.value, style: bold),
                ),
            ],
          ),
        ),
        for (final kind in links)
          box(
            ListTile(
              title: Text(kind),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => go(
                context,
                Records(
                  kind,
                  filter: {
                    references.entries
                            .firstWhere((r) => r.value == item.kind)
                            .key:
                        item.link,
                  },
                ),
              ),
            ),
          ),
        if (item.kind == flat)
          FilledButton(
            onPressed: () =>
                go(context, Report('Member Ledger', unit: item.name)),
            child: const Text('Bills and receipts'),
          ),
        if (item.kind == owner)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: _whatsappGreen),
            onPressed: () => showOwnerWhatsappDialog(context, s, item),
            icon: const Icon(Icons.share),
            label: const Text('Share on WhatsApp'),
          ),
      ]),
      action: FloatingActionButton.extended(
        onPressed: () => go(
          context,
          item.kind == owner
              ? OwnerEditor(existing: item)
              : Editor(item.kind, existing: item),
        ),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Edit'),
      ),
    );
  }
}

class Editor extends StatefulWidget {
  final String kind;
  final Entry? existing;
  final Voucher? bill;
  final Fields preset;
  const Editor(
    this.kind, {
    this.existing,
    this.bill,
    this.preset = const {},
    super.key,
  });
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final requestId = DateTime.now().microsecondsSinceEpoch.toString();
  final form = GlobalKey<FormState>();
  late final Fields data;
  bool busy = false;
  String get kind => widget.kind;
  @override
  void initState() {
    super.initState();
    final w = context.getInheritedWidgetOfExactType<Scope>()!.notifier!;
    final now = DateTime.now();
    final year = now.year - (now.month < 4 ? 1 : 0);
    final dataDefaults = {
      'Starting year': '${kind == 'Add Society' ? year : w.year + 1}',
      'Due after days': '15',
      'Bill day': '1',
      'Frequency': 'Monthly',
      'Timing': 'Advance',
      'Denomination': '50',
      'Account': 'Cash',
      'Side': 'Debit',
      'Allocation': 'Selected bill',
      'Usage': 'Residential',
      'Basis': 'Fixed',
      'Posting date':
          widget.bill?.date ?? iso(w.year == year ? now : DateTime(w.year, 4)),
      'Amount': widget.bill != null
          ? decimal(w.current.balance(widget.bill!))
          : '',
    };
    data = {
      for (final raw in schemas[kind]!)
        raw.replaceAll('?', ''): dataDefaults[raw] ?? '',
      ...?widget.existing?.fields,
      ...widget.preset,
    };
    if (kind == flat) {
      final wing = w.current
          .list('Wings')
          .where((e) => e.name == data['Wing'])
          .firstOrNull;
      if (wing != null) data['Wing'] = wing.link;
    }
  }

  Widget field(String raw) {
    final key = raw.replaceAll('?', '');
    final w = model(context);
    final s = w.selected;
    final banks = [
      'Cash',
      ...s?.list('Bank Accounts').map((e) => e.name) ?? <String>[],
    ];
    final accounts = {
      ...banks,
      'General expense',
      'Other income',
      ...s?.list('Ledgers').map((e) => e.name) ?? <String>[],
      ...s?.list(charge).map((e) => e.name) ?? <String>[],
    }.toList();
    final options = references.containsKey(key)
        ? s!.list(references[key]!).map((e) => e.link).toSet().toList()
        : switch (key) {
            'Bill' =>
              s!
                  .books(w.year)
                  .where((v) => v.type == 'Bill')
                  .map((v) => '${v.number} • ${v.unit}')
                  .toList(),
            'Charge account' => s!.list(charge).map((e) => e.name).toList(),
            'Side' => ['Debit', 'Credit'],
            'Allocation' => ['Selected bill', 'Oldest first'],
            'Usage' => ['Residential', 'Commercial'],
            'Class' => ['2 wheeler', '3 wheeler', '4 wheeler'],
            'Member status' => ['Active', 'Inactive'],
            'Role' => ['Admin', 'Staff', 'Resident'],
            'Status' => ['Open', 'Resolved'],
            'Basis' => bases,
            'Frequency' => cycles.keys.toList(),
            'Timing' => ['Advance', 'Arrears'],
            'Group' => [...roots, ...?s?.list('Groups').map((e) => e.name)],
            'Bank' => banks.skip(1).toList(),
            'Account' => banks,
            'Debit' || 'Credit' => kind == 'Contra' ? banks : accounts,
            _ => null,
          };
    final date = key.endsWith(' date');
    final label =
        const {
          'Area': 'Area (sq ft)',
          'Rate': 'Monthly rate (₹)',
          'Amount': 'Amount (₹)',
          'Starting year': 'FY starting year (April)',
          'Bill day': 'Bill day (1–31, capped at month end)',
          'Tier rates': 'Vehicle rates, comma separated',
          'Period': 'Meter or additional period (YYYY-MM)',
        }[key] ??
        key;
    final decoration = InputDecoration(
      labelText: '$label${raw.endsWith('?') ? '' : ' *'}',
      helperMaxLines: 4,
      helperText: key == 'Statement'
          ? 'One per line • YYYY-MM-DD,reference,signed rupees'
          : key == 'Rows'
          ? (kind == 'Journal'
                ? 'One ledger,amount per line. Negative for credit.'
                : 'One ledger,positive rupees per line. Use Other income for sales or General expense for purchases.')
          : kind == charge && key == 'Rate' && data['Basis'] == 'Variable'
          ? 'Use 0 to ask for manual entry per flat in Allocate Charges'
          : null,
      suffixIcon: date ? const Icon(Icons.calendar_today_outlined) : null,
    );
    String? validate(String? value) {
      if (value == null || value.trim().isEmpty) {
        return raw.endsWith('?') ? null : 'Required';
      }
      if (['Amount', 'Fee', 'Rate'].contains(key)) {
        try {
          paise(value);
        } catch (_) {
          return 'Enter a valid rupee amount';
        }
      }
      if (key == 'Starting year' &&
          ((int.tryParse(value) ?? 0) < 1900 ||
              (int.tryParse(value) ?? 0) > 2200)) {
        return 'Use 1900–2200';
      }
      return null;
    }

    if (options != null) {
      if (options.isEmpty) {
        return FormField<String>(
          validator: (_) => 'Missing $key',
          builder: (_) => OutlinedButton.icon(
            onPressed: () => open(
              context,
              references[key] ??
                  (key == 'Bank'
                      ? 'Bank Accounts'
                      : key == 'Bill'
                      ? 'Generate Bills'
                      : charge),
            ),
            icon: const Icon(Icons.add),
            label: Text('Set up ${references[key] ?? key} first'),
          ),
        );
      }
      return DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: options.contains(data[key]) ? data[key] : null,
        decoration: decoration,
        validator: validate,
        items: [
          for (final v in options)
            DropdownMenuItem(
              value: v,
              child: Text(v, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) {
          setState(() {
            data[key] = v!;
            if (kind == charge && key == 'Basis' && v == 'Variable') {
              if ((data['Rate'] ?? '').trim().isEmpty) data['Rate'] = '0';
            }
          });
        },
      );
    }
    return TextFormField(
      maxLines: ['Rows', 'Statement'].contains(key) ? 5 : 1,
      key: ValueKey(
        date
            ? data[key].toString() + key
            : (kind == charge && key == 'Rate'
                  ? '$key:${data['Basis']}'
                  : key),
      ),
      initialValue: data[key],
      decoration: decoration,
      validator: validate,
      readOnly:
          date ||
          widget.existing != null &&
              references.containsValue(kind) &&
              key == data.keys.first,
      onChanged: (v) => data[key] = v.trim(),
      keyboardType:
          ['Amount', 'Rate', 'Area', 'Fee', 'Starting year'].contains(key)
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      onTap: !date
          ? null
          : () async {
              final selected = await showDatePicker(
                context: context,
                firstDate: DateTime(1900),
                lastDate: DateTime(2202),
                initialDate: DateTime.tryParse(data[key]!) ?? DateTime.now(),
              );
              if (selected != null) setState(() => data[key] = iso(selected));
            },
    );
  }

  PostLines posting() {
    final result = <String, int>{};
    if (data.containsKey('Account')) {
      result[data['Account']!] =
          paise(data['Amount']!) * (kind == 'Vendor payment' ? -1 : 1);
    } else {
      for (final line in data['Rows']!.split('\n')) {
        final pair = line.split(',');
        require(pair.length == 2, 'Enter ledger,amount on each line');
        final name = pair.first.trim(), value = pair.last.trim();
        final credit =
            kind == 'Sale' || kind == 'Journal' && value.startsWith('-');
        final amount = paise(
          kind == 'Journal' ? value.replaceFirst(RegExp('^-'), '') : value,
        );
        require(amount > 0, 'Each amount must be positive');
        result[name] = (result[name] ?? 0) + (credit ? -amount : amount);
      }
    }
    return PostLines(
      kind,
      data['Posting date']!,
      data['Reference']!,
      result,
      party: data['Customer'] ?? data['Vendor'] ?? '',
      memo: data['Narration'] ?? '',
    );
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    final w = model(context);
    setState(() => busy = true);
    try {
      if (kind == 'Add Society') {
        final profile = Fields.of(data)..remove('Starting year');
        await w.create(profile, int.parse(data['Starting year']!));
      } else {
        final cmd = switch (kind) {
          'Opening Balance- Member' => Opening(
            data['Flat']!,
            paise(data['Amount']!) * (data['Side'] == 'Credit' ? -1 : 1),
          ),
          'Debit Note' || 'Credit Note' => MemberNote(
            int.parse(data['Bill']!.split(' ').first),
            paise(data['Amount']!) * (kind == 'Credit Note' ? -1 : 1),
            data['Charge account']!,
            data['Posting date']!,
            data['Narration']!,
            requestId: requestId,
          ),
          'New financial year' => AddYear(int.parse(data['Starting year']!)),
          'Receipt' => Receive(
            widget.bill!.number,
            paise(data['Amount']!),
            data['Account']!,
            data['Posting date']!,
            oldestFirst: data['Allocation'] == 'Oldest first',
            requestId: requestId,
            reference: data['Reference'] ?? '',
          ),
          'Statement import' => ImportStatement(
            data['Bank']!,
            data['Statement']!,
          ),
          'Journal' ||
          'Sale' ||
          'Purchase entry' ||
          'Sales credit' ||
          'Customer receipt' ||
          'Vendor payment' => posting(),
          'Payment' || 'Contra' => Transfer(
            kind,
            data['Posting date']!,
            data['Debit']!,
            data['Credit'] ?? data['Account']!,
            paise(data['Amount']!),
            data['Narration']!,
            requestId: requestId,
          ),
          _ => Save(kind, data, widget.existing?.id),
        };
        if (cmd is PostLines ||
            cmd is ImportStatement ||
            cmd is MemberNote ||
            cmd is Opening ||
            cmd is Receive ||
            cmd is Transfer) {
          if (!await confirm(
            context,
            'Post $kind?',
            data.entries.map((e) => '${e.key}   ${e.value}').join('\n'),
          )) {
            return;
          }
        }
        await w.submit(cmd);
      }
      if (mounted) {
        message(context, 'Saved');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) message(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => frame(
    context,
    kind,
    Form(
      key: form,
      child: body([
        if (widget.bill != null)
          heading('${widget.bill!.unit}  •  Bill #${widget.bill!.number}'),
        for (final key in schemas[kind]!) ...[field(key), gap],
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(
            kind == 'Receipt' || transfers.contains(kind) ? 'Review' : 'Save',
          ),
        ),
      ]),
    ),
  );
}

Future<bool> confirm(BuildContext c, String title, String text) async =>
    await showDialog<bool>(
      context: c,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(text)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ) ??
    false;
