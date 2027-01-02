import 'dart:convert';

import 'society.dart';
part 'ledger.dart';
part 'billing.dart';
part 'validation.dart';

String iso(DateTime date) => date.toIso8601String().substring(0, 10);
void require(bool ok, String message) {
  if (!ok) throw StateError(message);
}

const flat = 'Flat Details',
    owner = "Owner's Profile",
    charge = 'Charge List',
    allocation = 'Allocate Charges',
    policy = 'Bill Posting';
const references = {
  'Building': 'Buildings',
  'Wing': 'Wings',
  'Flat': flat,
  'Linked flat': flat,
  'Charge': charge,
  'Category': 'Membership Category',
  'Member': 'Membership',
  'Post': 'Committee Posts',
  'Customer': 'Customers',
  'Vendor': 'Vendors',
};

extension Operations on Society {
  bool canReverseType(Voucher v) => [
    'Receipt',
    'Journal',
    'Payment',
    'Contra',
    ...tradeTypes,
  ].contains(v.type);
  Set<String> get banks => {
    'Cash',
    ...list('Bank Accounts').map((e) => e.name),
  };
  Set<String> get accounts => {
    ...banks,
    'Other income',
    'General expense',
    ...list('Ledgers').map((e) => e.name),
    ...list(charge).map((e) => e.name),
  };
  Map<int, int> allocate(
    int year,
    Voucher bill,
    int amount,
    String date,
    bool oldest,
  ) {
    require(amount > 0, 'Enter a positive receipt');
    final candidates =
        books(year, asOf: date)
            .where(
              (v) =>
                  v.payable &&
                  v.unit == bill.unit &&
                  (oldest || v.number == bill.number),
            )
            .toList()
          ..sort(
            (a, b) => a.date == b.date
                ? a.number.compareTo(b.number)
                : a.date.compareTo(b.date),
          );
    final result = <int, int>{};
    for (final v in candidates) {
      final take = amount.clamp(0, balance(v).clamp(0, balance(v, asOf: date)));
      if (take > 0) {
        result[v.number] = take;
        amount -= take;
      }
    }
    require(amount == 0, 'Receipt exceeds available outstanding');
    return result;
  }

  (String, String)? identity(Command command) => switch (command) {
    MemberNote c when c.requestId.isNotEmpty => (
      c.requestId,
      jsonEncode([c.bill, c.delta, c.account, c.date, c.reason]),
    ),
    Transfer c when c.requestId.isNotEmpty => (
      c.requestId,
      jsonEncode([c.type, c.date, c.dr, c.cr, c.amount, c.note]),
    ),
    _ => null,
  };
  bool replay(int year, Command cmd) {
    if (cmd is PostLines) return postedLines(year, cmd);
    final id = identity(cmd);
    if (id != null) {
      final prior = history
          .where((event) => event['request'] == id.$1 && event['year'] == year)
          .firstOrNull;
      if (prior == null) return false;
      require(prior['payload'] == id.$2, 'Posting request already used');
      return true;
    }
    if (cmd is! Receive) return false;
    final prior = books(year)
        .where((v) => v.details['request'] == cmd.key)
        .firstOrNull;
    if (prior == null) return false;
    require(
      prior.details['payload'] == cmd.fingerprint,
      'Request ID already used with different payment details',
    );
    return true;
  }

  void closeBooks(int year) {
    final target = year + 1;
    require(
      years.contains(target) && !closed(target) && books(target).isEmpty,
      'Create an empty next financial year first',
    );
    require(
      !statementRows(year).any((e) => matched(e.id) == null),
      'Unmatched statement entries',
    );
    final balances = trial(year);
    require(
      balances.isNotEmpty && balances.values.fold<int>(0, (n, a) => n + a) == 0,
      'Check trial balance',
    );
    for (final v in books(year)) {
      for (final bank in banks.where(
        (b) => b != 'Cash' && v.lines.containsKey(b),
      )) {
        require(
          isCleared(v, bank),
          'Unreconciled $bank transaction #${v.number}',
        );
      }
    }
    final carry = <Voucher>[];
    void add(String unit, String account, int amount) {
      if (amount == 0) return;
      carry.add(
        Voucher(
          journal.length + carry.length + 1,
          target,
          'Opening',
          iso(DateTime(target, 4)),
          unit,
          'From FY $year',
          {account: amount, 'Opening equity': -amount},
        ),
      );
    }

    var members = 0;
    for (final unit in list(flat)) {
      final n = member(year, unit.name);
      members += n;
      add(unit.name, debt, n);
    }
    require(members == (balances[debt] ?? 0), 'Member control difference');
    var surplus = 0;
    for (final entry in balances.entries) {
      final key = entry.key;
      if (key == debt || key == 'Opening equity') continue;
      if (key == 'Retained surplus' ||
          ['Income', 'Expense'].contains(nature(key))) {
        surplus += entry.value;
      } else {
        add('', key, entry.value);
      }
    }
    add('', 'Retained surplus', surplus);
    journal.addAll(carry);
    entries.add(
      Entry(entries.length + 1, 'Closed year', {
        'Year': '$year',
        'At': DateTime.now().toUtc().toIso8601String(),
      }),
    );
  }

  void apply(int year, Command cmd) {
    if (replay(year, cmd)) return;
    require(years.contains(year), 'Unknown year');
    require(!closed(year), 'Financial year is closed');

    void checkDate(String value) {
      final d = DateTime.tryParse(value);
      require(
        d != null &&
            iso(d) == value &&
            !d.isBefore(DateTime(year, 4)) &&
            d.isBefore(DateTime(year + 1, 4)),
        'Choose a date in this financial year',
      );
    }

    final next = journal.length + 1;
    switch (cmd) {
      case AddYear(:final year):
        require(
          year >= 1900 && year <= 2200 && !years.contains(year),
          'Choose a different year',
        );
        years.add(year);
      case Save(:final kind, :final fields, :final id):
        require(fields.isNotEmpty, 'Enter required details');
        final clean = fields.map((k, v) => MapEntry(k, v.trim()));
        if (kind == flat && clean.containsKey('Wing')) {
          final wings = list('Wings')
              .where((e) => e.name == clean['Wing'] || e.link == clean['Wing'])
              .toList();
          require(wings.length == 1, 'Choose a wing and building');
          clean['Wing'] = wings.single.link;
        }
        final item = Entry(id ?? entries.length + 1, kind, clean);
        require(item.name.trim().isNotEmpty, 'Name required');
        final old = entries
            .where((e) => e.id == id && e.kind == kind)
            .firstOrNull;
        require(id == null || old != null, 'Record missing');
        if (old != null && references.containsValue(kind)) {
          require(old.name == item.name, 'Linked identifiers cannot change');
        }
        for (final key in fields.keys.where(references.containsKey)) {
          require(
            list(references[key]!).any((e) => e.link == clean[key]),
            'Select a valid $key',
          );
        }
        validateEntry(item, old);
        if ([charge, 'Ledgers', 'Bank Accounts'].contains(kind)) {
          require(
            old == null || old.name == item.name,
            'Account names are permanent',
          );
          final reserved = {
            debt,
            'Opening equity',
            'Retained surplus',
            'Other income',
            'General expense',
            'Cash',
            for (final e in entries)
              if ([charge, 'Ledgers', 'Bank Accounts'].contains(e.kind) &&
                  e.id != id)
                e.name,
          };
          require(
            !RegExp(
                  r'^(vendor|customer) / ',
                  caseSensitive: false,
                ).hasMatch(item.name) &&
                !reserved.any(
                  (n) =>
                      n.trim().toLowerCase() == item.name.trim().toLowerCase(),
                ),
            'Account name in use',
          );
        }
        if (kind == 'Wings' && old != null) {
          require(
            old.fields['Building'] == clean['Building'],
            'Create a different wing in the new building',
          );
        }
        if (kind == 'Wings' && old == null) {
          for (final wing in list('Wings').where((e) => e.name == item.name)) {
            for (final unit in list(
              flat,
            ).where((e) => e.fields['Wing'] == wing.name)) {
              entries[entries.indexOf(unit)] = Entry(unit.id, flat, {
                ...unit.fields,
                'Wing': wing.link,
              });
            }
          }
        }
        if (old == null) {
          entries.add(item);
        } else {
          history.add({
            'entry': old.id,
            'previous': old.fields,
            'time': DateTime.now().toUtc().toIso8601String(),
          });
          entries[entries.indexOf(old)] = item;
        }
      case Opening(:final unit, :final amount):
        require(
          list(flat).any((e) => e.name == unit) && amount != 0,
          'Select a flat and enter a non-zero opening amount',
        );
        require(
          !books(year).any((v) => v.unit == unit),
          'Opening must precede all member transactions',
        );
        journal.add(
          Voucher(
            next,
            year,
            'Opening',
            iso(DateTime(year, 4)),
            unit,
            'Opening balance',
            {debt: amount, 'Opening equity': -amount},
          ),
        );
      case SetOpeningAccounts(:final items, :final allowAfterTransactions):
        require(items.isNotEmpty, 'Enter at least one opening account');
        final seenUnits = <String>{};
        final staged = <Voucher>[];
        var seq = next;
        for (final item in items) {
          require(
            seenUnits.add(item.unit),
            'Duplicate opening entry for ${item.unit}',
          );
          require(
            list(flat).any((e) => e.name == item.unit),
            'Unknown flat ${item.unit}',
          );
          require(
            item.principal >= 0 && item.interest >= 0 && item.advance >= 0,
            'Amounts cannot be negative for ${item.unit}',
          );
          require(
            item.principal + item.interest + item.advance > 0,
            'Enter at least one non-zero amount for ${item.unit}',
          );
          final unitRows = books(year).where((v) => v.unit == item.unit);
          require(
            allowAfterTransactions
                ? !unitRows.any((v) => v.type == 'Opening')
                : unitRows.isEmpty,
            allowAfterTransactions
                ? 'Opening balance already posted for ${item.unit}'
                : 'Opening must precede all member transactions for ${item.unit}',
          );
          final debit = item.principal + item.interest;
          if (debit > 0) {
            final parts = <String>[
              if (item.principal > 0)
                'Principal INR ${decimal(item.principal)}',
              if (item.interest > 0) 'Interest INR ${decimal(item.interest)}',
            ];
            staged.add(
              Voucher(
                seq++,
                year,
                'Opening',
                iso(DateTime(year, 4)),
                item.unit,
                'Opening balance • ${parts.join(', ')}',
                {debt: debit, 'Opening equity': -debit},
                0,
                {
                  'principal': '${item.principal}',
                  'interest': '${item.interest}',
                },
              ),
            );
          }
          if (item.advance > 0) {
            staged.add(
              Voucher(
                seq++,
                year,
                'Opening',
                iso(DateTime(year, 4)),
                item.unit,
                'Opening advance • INR ${decimal(item.advance)}',
                {debt: -item.advance, 'Opening equity': item.advance},
                0,
                {'advance': '${item.advance}'},
              ),
            );
          }
        }
        journal.addAll(staged);
      case ImportOwners(:final rows, :final updateExisting):
        require(rows.isNotEmpty, 'No owner rows to import');
        final draft = Society.read(jsonDecode(jsonEncode(this)));
        for (var i = 0; i < rows.length; i++) {
          final row = rows[i];
          final existing = updateExisting
              ? draft
                    .list(owner)
                    .where(
                      (e) =>
                          e.fields['Flat'] == (row['Flat'] ?? '').trim() &&
                          e.fields['Start date'] ==
                              (row['Start date'] ?? '').trim(),
                    )
                    .firstOrNull
              : null;
          try {
            draft.apply(year, Save(owner, row, existing?.id));
          } on Object catch (e) {
            final detail = e is StateError
                ? e.message
                : e is FormatException
                ? e.message
                : e.toString();
            throw StateError('Row ${i + 1}: $detail');
          }
        }
        entries
          ..clear()
          ..addAll(draft.entries);
        history
          ..clear()
          ..addAll(draft.history);
      case SaveAllocations(:final items):
        require(items.isNotEmpty, 'No allocations to save');
        final draft = Society.read(jsonDecode(jsonEncode(this)));
        for (var i = 0; i < items.length; i++) {
          final item = items[i];
          try {
            draft.apply(year, Save(allocation, item.fields, item.id));
          } on Object catch (e) {
            final detail = e is StateError
                ? e.message
                : e is FormatException
                ? e.message
                : e.toString();
            throw StateError(
              '${item.fields['Flat'] ?? 'Row ${i + 1}'} / ${item.fields['Charge'] ?? ''}: $detail',
            );
          }
        }
        entries
          ..clear()
          ..addAll(draft.entries);
        history
          ..clear()
          ..addAll(draft.history);
      case Reconcile(:final number, :final bank):
        require(
          list('Bank Accounts').any((e) => e.name == bank) &&
              books(year)
                  .any((v) => v.number == number && v.lines.containsKey(bank)),
          'Invalid bank entry',
        );
        require(
          !list('Cleared').any((e) => e.name == '$number:$bank'),
          'Already cleared',
        );
        entries.add(
          Entry(entries.length + 1, 'Cleared', {
            'Reference': '$number:$bank',
            'Date': iso(DateTime.now()),
          }),
        );
      case Generate(:final month):
        journal.addAll(preview(year, month, units: cmd.units));
      case Receive(:final bill, :final amount, :final account, :final date):
        checkDate(date);
        if (account != 'Cash') {
          require(cmd.reference.trim().isNotEmpty, 'Bank reference required');
          require(
            !journal.any(
              (v) =>
                  v.type == 'Receipt' &&
                  v.lines.containsKey(account) &&
                  v.details['reference']?.toLowerCase() ==
                      cmd.reference.trim().toLowerCase(),
            ),
            'Bank reference already recorded',
          );
        }
        final b = books(year).firstWhere((v) => v.payable && v.number == bill);
        require(date.compareTo(b.date) >= 0, 'Receipt predates bill');
        final splits = allocate(year, b, amount, date, cmd.oldestFirst);
        require(
          account == 'Cash' ||
              list('Bank Accounts').any((e) => e.name == account),
          'Invalid account',
        );
        journal.add(
          Voucher(
            next,
            year,
            'Receipt',
            date,
            b.unit,
            splits.entries
                .map((e) => 'Bill #${e.key} INR ${decimal(e.value)}')
                .join(', '),
            {account: amount, debt: -amount},
            bill,
            {
              for (final e in splits.entries) 'apply:${e.key}': '${-e.value}',
              'request': cmd.key,
              'payload': cmd.fingerprint,
              'reference': cmd.reference.trim(),
            },
          ),
        );
      case Reverse(:final number):
        final r = books(year).firstWhere((v) => v.number == number);
        require(canReverseType(r), 'This voucher requires an adjustment note');
        require(!journal.any((v) => v.reverses(r)), 'Already reversed');
        final date = cmd.date ?? r.date;
        checkDate(date);
        require(
          date.compareTo(r.date) >= 0 && cmd.reason.trim().isNotEmpty,
          'Choose a valid reversal date and reason',
        );
        if (tradeTypes.contains(r.type)) {
          final vendor = ['Purchase entry', 'Vendor payment'].contains(r.type);
          final key =
              "${vendor ? 'Vendor' : 'Customer'} / ${r.details['party']}";
          checkPartyBalance(year, key, date, -r.lines[key]!, vendor);
        }
        journal.add(
          Voucher(
            next,
            year,
            'Reversal',
            date,
            r.unit,
            '${r.type} #$number',
            r.lines.map((k, n) => MapEntry(k, -n)),
            r.invoice,
            {
              'reason': cmd.reason,
              'original': '$number',
              'originalType': r.type,
              if (r.details.containsKey('party')) 'party': r.details['party']!,
              for (final e in r.details.entries)
                if (e.key.startsWith('apply:')) e.key: '${-int.parse(e.value)}',
            },
          ),
        );
      case MemberNote(
        :final bill,
        :final delta,
        :final account,
        :final date,
        :final reason,
      ):
        checkDate(date);
        final b = books(
          year,
          asOf: date,
        ).firstWhere((v) => v.number == bill && v.type == 'Bill');
        require(
          b.lines.containsKey(account) &&
              account != debt &&
              reason.trim().isNotEmpty &&
              delta != 0 &&
              balance(b) + delta >= 0 &&
              balance(b, asOf: date) + delta >= 0,
          'Check note, bill, charge and reason',
        );
        journal.add(
          Voucher(
            next,
            year,
            delta > 0 ? 'Debit Note' : 'Credit Note',
            date,
            b.unit,
            'Bill #$bill • $reason',
            {debt: delta, account: -delta},
            bill,
          ),
        );
      case PostLines():
        checkDate(cmd.date);
        postLines(year, cmd);
      case ImportStatement():
        importRows(year, cmd);
      case MatchStatement():
        matchRow(year, cmd);
      case CloseYear():
        closeBooks(year);
      case Transfer(
        :final type,
        :final date,
        :final dr,
        :final cr,
        :final amount,
        :final note,
      ):
        checkDate(date);
        require(
          amount > 0 &&
              dr != cr &&
              accounts.contains(dr) &&
              accounts.contains(cr) &&
              note.trim().isNotEmpty &&
              switch (type) {
                'Contra' => banks.contains(dr) && banks.contains(cr),
                'Payment' => banks.contains(cr) && !banks.contains(dr),
                'Journal' => true,
                _ => false,
              },
          'Choose different accounts and a positive amount',
        );
        journal.add(
          Voucher(next, year, type, date, '', note, {dr: amount, cr: -amount}),
        );
    }
    final id = identity(cmd);
    if (journal.length >= next) {
      history.add({
        'year': year,
        'first': next,
        'last': journal.length,
        'time': DateTime.now().toUtc().toIso8601String(),
        'actor': 'Local admin',
        'society': name,
        if (id != null) ...{'request': id.$1, 'payload': id.$2},
      });
    }
    revision++;
  }
}
