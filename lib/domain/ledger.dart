part of 'operations.dart';

const roots = {'Assets', 'Liabilities', 'Income', 'Expense'};
const tradeTypes = [
  'Sale',
  'Purchase entry',
  'Customer receipt',
  'Vendor payment',
  'Sales credit',
];

extension LedgerRules on Society {
  List<(Voucher, int, int)> ledgerRows(
    int year,
    String account, {
    String? unit,
    String? asOf,
  }) {
    final rows =
        books(year, asOf: asOf)
            .where(
              (v) =>
                  v.lines.containsKey(account) &&
                  (unit == null || v.unit == unit),
            )
            .toList()
          ..sort(
            (a, b) => a.date == b.date
                ? a.number.compareTo(b.number)
                : a.date.compareTo(b.date),
          );
    var balance = 0;
    return [
      for (final v in rows)
        (v, v.lines[account]!, balance += v.lines[account]!),
    ];
  }

  void checkPartyBalance(
    int year,
    String ledger,
    String date,
    int delta,
    bool vendor,
  ) {
    final sign = vendor ? -1 : 1;
    if (delta * sign >= 0) return;
    // A later invoice must not hide an interim overpayment.
    final changes = <String, int>{date: delta};
    for (final row in books(year)) {
      if (!row.lines.containsKey(ledger)) continue;
      final day = row.date.compareTo(date) < 0 ? date : row.date;
      changes[day] = (changes[day] ?? 0) + row.lines[ledger]!;
    }
    var balance = 0;
    for (final day in changes.keys.toList()..sort()) {
      balance += changes[day]!;
      require(balance * sign >= 0, 'Exceeds open party balance on $day');
    }
  }

  String nature(String key) {
    if (banks.contains(key) || key == debt || key.startsWith('Customer / ')) {
      return 'Assets';
    }
    if (key == 'Other income' || list(charge).any((e) => e.name == key)) {
      return 'Income';
    }
    if (key == 'General expense') return 'Expense';
    var group = list('Ledgers')
        .where((e) => e.name == key)
        .firstOrNull
        ?.fields['Group'];
    final visited = <String>{};
    while (group != null && !roots.contains(group) && visited.add(group)) {
      group = list('Groups')
          .where((e) => e.name == group)
          .firstOrNull
          ?.fields['Group'];
    }
    return group ?? 'Liabilities';
  }

  bool postedLines(int year, PostLines cmd) {
    final type = cmd.type, ref = cmd.reference.trim();
    require(
      ref.isNotEmpty && cmd.lines.isNotEmpty,
      'Enter reference and amounts',
    );
    final previous = books(year)
        .where(
          (v) =>
              v.type == type &&
              v.details['party'] == cmd.party &&
              v.details['ref']?.toLowerCase() == ref.toLowerCase(),
        )
        .firstOrNull;
    final signature = jsonEncode([cmd.date, cmd.memo, cmd.lines]);
    if (previous != null) {
      require(
        previous.details['payload'] == signature,
        'Reference already used',
      );
      return true;
    }
    return false;
  }

  void postLines(int year, PostLines cmd) {
    if (postedLines(year, cmd)) return;
    final type = cmd.type, ref = cmd.reference.trim();
    final signature = jsonEncode([cmd.date, cmd.memo, cmd.lines]);
    final lines = Map.of(cmd.lines);
    require(
      lines.keys.every(accounts.contains) &&
          lines.values.every((n) => n != 0 && n.abs() <= 99999999999),
      'Invalid account or amount',
    );
    if (type != 'Journal') {
      require(tradeTypes.contains(type), 'Unknown trade');
      final vendor = type == 'Purchase entry' || type == 'Vendor payment';
      require(
        list(vendor ? 'Vendors' : 'Customers').any((e) => e.name == cmd.party),
        'Select a valid party',
      );
      final ledger = '${vendor ? 'Vendor' : 'Customer'} / ${cmd.party}';
      final sign = type == 'Sale' || type == 'Vendor payment' ? -1 : 1;
      final settlement = type == 'Customer receipt' || type == 'Vendor payment';
      require(
        lines.entries.every(
          (e) =>
              e.value * sign > 0 &&
              (settlement
                  ? banks.contains(e.key)
                  : nature(e.key) == (vendor ? 'Expense' : 'Income')),
        ),
        'Check invoice or settlement accounts',
      );
      final total = lines.values.fold<int>(0, (a, b) => a + b);
      if (settlement || type == 'Sales credit') {
        checkPartyBalance(year, ledger, cmd.date, -total, vendor);
      }
      lines[ledger] = -total;
    }
    final v = Voucher(
      journal.length + 1,
      year,
      type,
      cmd.date,
      '',
      '${cmd.party} $ref ${cmd.memo}'.trim(),
      lines,
      0,
      {'ref': ref, 'party': cmd.party, 'payload': signature},
    );
    journal.add(v);
  }

  List<Entry> statementRows(int year) =>
      list('Bank row').where((e) => e.fields['FY'] == '$year').toList();
  int? matched(int id) => int.tryParse(
    list('Bank match')
            .where((e) => e.name == '$id')
            .lastOrNull
            ?.fields['Voucher'] ??
        '',
  );
  bool isCleared(Voucher v, String bank) =>
      list('Cleared').any((e) => e.name == '${v.number}:$bank') ||
      statementRows(v.year)
          .any((e) => e.fields['Bank'] == bank && matched(e.id) == v.number);
  void importRows(int year, ImportStatement cmd) {
    require(cmd.bank != 'Cash' && banks.contains(cmd.bank), 'Choose a bank');
    final rows = <Entry>[];
    final refs = statementRows(year)
        .where((e) => e.fields['Bank'] == cmd.bank)
        .map((e) => e.name.toLowerCase())
        .toSet();
    for (final line in const LineSplitter().convert(cmd.csv.trim())) {
      final cells = line.split(',').map((v) => v.trim()).toList();
      require(
        cells.length == 3 && cells[1].isNotEmpty,
        'Use date, reference, signed rupees',
      );
      final date = calendar(cells[0]);
      require(
        date.year - (date.month < 4 ? 1 : 0) == year,
        'Wrong statement year',
      );
      require(refs.add(cells[1].toLowerCase()), 'Duplicate reference');
      final amount =
          paise(cells[2].replaceFirst(RegExp('^-'), '')) *
          (cells[2].startsWith('-') ? -1 : 1);
      require(amount != 0, 'Zero statement amount');
      rows.add(
        Entry(entries.length + rows.length + 1, 'Bank row', {
          'Reference': cells[1],
          'Bank': cmd.bank,
          'FY': '$year',
          'Date': cells[0],
          'Amount': '$amount',
        }),
      );
    }
    require(rows.isNotEmpty, 'Paste statement rows');
    entries.addAll(rows);
  }

  void matchRow(int year, MatchStatement command) {
    final row = statementRows(year).firstWhere((e) => e.id == command.row);
    final bank = row.fields['Bank']!;
    if (command.voucher == null) {
      require(matched(row.id) != null, 'Already unmatched');
    } else {
      final v = books(year).firstWhere((v) => v.number == command.voucher);
      require(
        matched(row.id) == null &&
            !isCleared(v, bank) &&
            v.lines[bank].toString() == row.fields['Amount'],
        'Check statement match',
      );
    }
    entries.add(
      Entry(entries.length + 1, 'Bank match', {
        'Row': '${row.id}',
        'Voucher': command.voucher?.toString() ?? '',
        'Time': DateTime.now().toUtc().toIso8601String(),
      }),
    );
  }
}
