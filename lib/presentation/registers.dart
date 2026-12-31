part of 'ui.dart';

const managementReports = {
  'Nomination Register': 'Nomination',
  'Bank Lien': 'Loan & Lien',
  'Tenant Listing': 'Tenant',
  'Parking Allotment': 'Parking',
  'Share Register': 'Share Management',
  'Member List': 'Membership',
  'Intercom': 'Intercom',
};

class ManagementRegister extends StatefulWidget {
  final String kind, date;
  const ManagementRegister(this.kind, this.date, {super.key});
  @override
  State<ManagementRegister> createState() => _ManagementRegisterState();
}

class _ManagementRegisterState extends State<ManagementRegister> {
  String query = '', status = 'All';
  @override
  Widget build(BuildContext context) {
    final s = model(context).current;
    final kind = widget.kind;
    final rows = <Widget>[];
    for (final item in s.list(kind == 'Intercom' ? flat : kind)) {
      final f = item.fields;
      final member = s
          .list('Membership')
          .where((m) => m.name == f['Member'])
          .firstOrNull;
      final unit = kind == 'Intercom'
          ? item.name
          : f['Flat'] ?? member?.fields['Flat'];
      final home = s.list(flat).where((e) => e.name == unit).firstOrNull;
      final wing = home?.fields['Wing'] ?? '';
      final from = f['Start date'] ?? f['Issue date'] ?? f['Join date'] ?? '';
      final until = f['End date'] ?? '';
      final phase = from.compareTo(widget.date) > 0
          ? 'Upcoming'
          : until.isNotEmpty && until.compareTo(widget.date) < 0
          ? 'Expired'
          : 'Active';
      if (status != 'All' && phase != status) continue;
      final person =
          s.ownerAt(unit ?? '', widget.date)?.name ?? 'Owner unavailable';
      final label = switch (kind) {
        'Nomination' => "${item.name} • ${f['Percentage']}%",
        'Share Management' =>
          "${item.name} • ${f['Range']} • ${(f['Denomination'] ?? '').isEmpty ? 'Missing denomination' : money(shareValue(f))}",
        'Membership' =>
          "${f['Full name']} • ${item.name} • ${f['Member status']}",
        'Parking' => "${item.name} • ${f['Vehicle']}",
        'Loan & Lien' => "${item.name} • ${f['Lender']}",
        'Intercom' =>
          "$person • ${(f['Intercom'] ?? '').isEmpty ? 'No intercom' : f['Intercom']}",
        _ => '${item.name} • Owner $person',
      };
      final location = '${unit ?? "Unlinked"} • $wing';
      if (!'$label $location'.toLowerCase().contains(query.toLowerCase())) {
        continue;
      }
      rows.add(
        box(
          ListTile(
            title: Text(label),
            subtitle: Text('$location\n$phase  $from  $until'),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        search(
          'Search flat, building, wing or name',
          (value) => setState(() => query = value.trim()),
        ),
        gap,
        DropdownButtonFormField<String>(
          decoration: const InputDecoration(labelText: 'Effective period'),
          initialValue: status,
          items: [
            for (final v in ['All', 'Active', 'Expired', 'Upcoming'])
              DropdownMenuItem(value: v, child: Text(v)),
          ],
          onChanged: (v) => setState(() => status = v!),
        ),
        gap,
        Text('${rows.length} records', style: bold),
        ...rows,
      ],
    );
  }
}

class ReminderPreview extends StatefulWidget {
  final String date;
  const ReminderPreview(this.date, {super.key});
  @override
  State<ReminderPreview> createState() => _ReminderPreviewState();
}

class _ReminderPreviewState extends State<ReminderPreview> {
  final selected = <String>{};
  String query = '';
  @override
  void didUpdateWidget(ReminderPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date != widget.date) selected.clear();
  }

  @override
  Widget build(BuildContext context) {
    final w = model(context), s = w.current;
    final rows = <Widget>[];
    final drafts = <String>[];
    for (final home in s.list(flat)) {
      final unit = home.name;
      final due = s.member(w.year, unit, asOf: widget.date);
      if (due <= 0) continue;
      final person = s.ownerAt(unit, widget.date);
      final missing = [
        'Email',
        'Phone',
      ].every((key) => (person?.fields[key] ?? '').trim().isEmpty);
      final name = person?.name ?? 'Owner unavailable';
      if (!'$unit $name'.toLowerCase().contains(query.toLowerCase())) continue;
      rows.add(
        CheckboxListTile(
          title: Text('$unit • ${money(due)}'),
          subtitle: Text(missing ? '$name • Missing contact' : name),
          value: selected.contains(unit),
          onChanged: (value) => setState(() {
            if (value == true) {
              selected.add(unit);
            } else {
              selected.remove(unit);
            }
          }),
        ),
      );
      if (selected.contains(unit)) {
        drafts.add(
          'Dear $name, the outstanding balance for $unit at ${s.name} is ${money(due)} as of ${widget.date}.',
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Local preview only. No messages will be sent.'),
        gap,
        search(
          'Search flat or owner',
          (text) => setState(() {
            query = text.trim();
            selected.clear();
          }),
        ),
        if (rows.isEmpty) const Text('No outstanding balances'),
        ...rows,
        FilledButton(
          onPressed: drafts.isEmpty
              ? null
              : () => showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Reminder drafts'),
                    content: SingleChildScrollView(
                      child: Text(drafts.join('\n\n')),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
          child: Text('Preview selected (${drafts.length})'),
        ),
      ],
    );
  }
}

class LedgerView extends StatefulWidget {
  final bool member;
  final String? unit, asOf;
  const LedgerView({super.key, required this.member, this.unit, this.asOf});
  @override
  State<LedgerView> createState() => _LedgerViewState();
}

class _LedgerViewState extends State<LedgerView> {
  late String? selected = widget.unit;
  String query = '';
  String signed(int amount) => amount == 0
      ? money(0)
      : "${money(amount.abs())} ${amount > 0 ? 'DR' : 'CR'}";
  @override
  Widget build(BuildContext context) {
    final w = model(context), s = w.current;
    final options = widget.member
        ? s.list(flat).map((e) => e.name).toList()
        : s.trial(w.year).keys.toList();
    options.sort();
    if (options.isEmpty) return const Text('No ledger records');
    final current = options.contains(selected) ? selected! : options.first;
    final rows = s.ledgerRows(
      w.year,
      widget.member ? debt : current,
      unit: widget.member ? current : null,
      asOf: widget.asOf,
    );
    final filtered = rows.where((row) {
      final v = row.$1;
      return '${v.unit} ${v.type} #${v.number} ${v.date} ${v.memo} ${v.lines.keys.join(' ')}'
          .toLowerCase()
          .contains(query);
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: current,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: widget.member ? 'Flat' : 'Ledger',
          ),
          items: [
            for (final value in options)
              DropdownMenuItem(value: value, child: Text(value)),
          ],
          onChanged: (value) => setState(() => selected = value),
        ),
        gap,
        if (rows.isEmpty)
          const Text('No matching transactions')
        else
          heading('Closing balance   ${signed(rows.last.$3)}'),
        search(
          'Find a voucher',
          (value) => setState(() => query = value.trim().toLowerCase()),
        ),
        if (rows.isNotEmpty && filtered.isEmpty)
          const Text('No matching transactions'),
        for (final (v, change, balance) in filtered)
          box(
            ListTile(
              title: Text(
                '${v.unit}  ${v.type} #${v.number}'.trim(),
                style: bold,
              ),
              subtitle: Text(
                '${v.date}   •   ${signed(change)}\nBalance   ${signed(balance)}',
              ),
              onTap: () => go(context, Document(v, asOf: widget.asOf)),
            ),
          ),
      ],
    );
  }
}
