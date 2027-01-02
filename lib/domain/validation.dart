part of 'operations.dart';

int shareValue(Fields f) {
  final range = f['Range']!.split('-');
  return (int.parse(range.last.trim()) - int.parse(range.first.trim()) + 1) *
      paise(f['Denomination']!);
}

extension MasterRules on Society {
  void validateEntry(Entry item, Entry? old) {
    final k = item.kind, f = item.fields;
    final others = list(k).where((e) => e.id != item.id);
    String value(String key) => f[key]?.trim() ?? '';
    void needed(List<String> keys) {
      for (final key in keys) {
        require(value(key).isNotEmpty, '$key required');
      }
    }

    require(
      !['Cleared', 'Closed year', 'Bank row', 'Bank match'].contains(k),
      'Protected record',
    );
    for (final key in f.keys.where(
      (key) => key.endsWith(' date') && value(key).isNotEmpty,
    )) {
      calendar(value(key));
    }
    if (value('End date').isNotEmpty) {
      require(
        value('End date').compareTo(value('Start date')) >= 0,
        'End precedes start',
      );
    }
    bool overlap(Entry e) =>
        (value('End date').isEmpty ||
            value('End date').compareTo(e.fields['Start date'] ?? '') >= 0) &&
        ((e.fields['End date'] ?? '').isEmpty ||
            e.fields['End date']!.compareTo(value('Start date')) >= 0);
    bool same(Entry e) =>
        e.name.trim().toLowerCase() == item.name.trim().toLowerCase();
    bool sameUnit(Entry e) => e.fields['Flat'] == f['Flat'];
    if (![
      owner,
      'Parking',
      'Tenant',
      'Nomination',
      'Managing Committee',
    ].contains(k)) {
      require(
        !others.any(
          (e) =>
              k == policy ||
              same(e) &&
                  (k != allocation ||
                      (sameUnit(e) &&
                          (e.fields['Period'] ?? '') == value('Period'))) &&
                  (k != 'Wings' || e.fields['Building'] == f['Building']),
        ),
        'Duplicate $k',
      );
    }
    switch (k) {
      case 'Groups':
      case 'Ledgers':
        needed(['Group']);
        require(
          !roots.contains(item.name) &&
              !item.name.startsWith('Vendor / ') &&
              !item.name.startsWith('Customer / '),
          'Reserved account name',
        );
        require(
          old == null ||
              old.name == item.name && old.fields['Group'] == f['Group'],
          'Account identity and group are permanent',
        );
        require(
          roots.contains(value('Group')) ||
              list('Groups').any((e) => e.name == value('Group')),
          'Unknown parent',
        );
      case 'Society Profile':
        needed(['Name', 'City']);
      case 'Wings':
        needed(['Building', 'Code']);
      case flat:
        needed(['Number', 'Wing', 'Area']);
        require(paise(value('Area')) > 0, 'Area must be positive');
        if (value('Terrace').isNotEmpty) paise(value('Terrace'));
      case owner:
        needed(['Flat', 'Name', 'Start date']);
        for (final (prefix, label) in [
          ('Joined owner ', 'joined owners'),
          ('Nominee ', 'nominees'),
        ]) {
          for (final key in f.keys.where((k) => k.startsWith(prefix))) {
            final index = int.tryParse(key.substring(prefix.length)) ?? 0;
            require(
              index >= 1 && index <= 5,
              'Maximum 5 $label allowed',
            );
          }
        }
        if (value('Phone').isNotEmpty) {
          final digits = value('Phone').replaceAll(RegExp(r'\D'), '');
          require(
            RegExp(r'^[0-9+\-\s()]+$').hasMatch(value('Phone')) &&
                digits.length >= 7 &&
                digits.length <= 15,
            'Enter a valid phone number',
          );
        }
        if (value('Email').isNotEmpty) {
          require(
            RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value('Email')),
            'Enter a valid email address',
          );
        }
        require(
          !others.any(
            (e) => sameUnit(e) && e.fields['Start date'] == f['Start date'],
          ),
          'Owner already effective on this date',
        );
        if (old != null) {
          require(
            sameUnit(old) && old.fields['Start date'] == f['Start date'],
            'Create a new owner for transfers',
          );
        }
      case 'Joined Flat':
        needed(['Flat', 'Linked flat']);
        require(f['Flat'] != f['Linked flat'], 'Choose distinct flats');
      case charge:
        needed(['Rate', 'Basis']);
        require(
          old == null ||
              old.fields['Basis'] == f['Basis'] ||
              !list(allocation).any((row) => row.fields['Charge'] == item.name),
          'Create a new charge to change an allocated calculation basis',
        );
        require(
          bases.contains(f['Basis']) &&
              (f['Basis'] == 'Variable'
                  ? paise(value('Rate')) >= 0
                  : paise(value('Rate')) > 0),
          'Choose a valid basis and ${f['Basis'] == 'Variable' ? 'non-negative' : 'positive'} rate',
        );
        if (f['Basis'] == 'Progressive') {
          needed(['Tier rates']);
          for (final rate in value('Tier rates').split(',')) {
            require(paise(rate.trim()) > 0, 'Invalid tier');
          }
        }
      case allocation:
        needed(['Charge', 'Flat']);
        final method = list(charge)
            .firstWhere((e) => e.name == f['Charge'])
            .fields['Basis'];
        if (['Meter', 'Additional'].contains(method)) {
          require(
            RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(value('Period')),
            'Period must be YYYY-MM',
          );
        } else {
          require(
            value('Period').isEmpty,
            'Use start and end dates for recurring charges',
          );
        }
        if (method == 'Meter') {
          final last = int.tryParse(value('Previous')) ?? -1;
          final current = int.tryParse(value('Current')) ?? -1;
          require(
            last >= 0 && current >= last,
            'Enter valid increasing readings',
          );
        }
        if (value('Override rate').isNotEmpty) {
          needed(['Reason']);
          require(paise(value('Override rate')) > 0, 'Invalid override');
        }
      case policy:
        final day = int.tryParse(value('Bill day')) ?? 0;
        final days = int.tryParse(value('Due after days')) ?? -1;
        require(
          day >= 1 && day <= 31 && days >= 0 && days <= 365,
          'Enter day 1–31 and due days 0–365',
        );
        require(
          cycles.containsKey(f['Frequency'] ?? 'Monthly') &&
              ['Advance', 'Arrears'].contains(f['Timing'] ?? 'Advance'),
          'Invalid cycle',
        );
        if (value('Annual interest %').isNotEmpty) {
          require(
            paise(value('Annual interest %')) <= 10000,
            'Invalid interest rate',
          );
        }
        if (value('Grace days').isNotEmpty) {
          require(
            (int.tryParse(value('Grace days')) ?? -1)
                    .clamp(0, 3650)
                    .toString() ==
                value('Grace days'),
            'Invalid grace period',
          );
        }
      case 'Parking':
        needed(['Slot', 'Flat', 'Vehicle', 'Class']);
        String plate(String s) =>
            s.replaceAll(RegExp('[^a-zA-Z0-9]'), '').toUpperCase();
        require(
          plate(value('Vehicle')).isNotEmpty &&
              !others.any(
                (e) =>
                    overlap(e) &&
                    (same(e) ||
                        plate(e.fields['Vehicle'] ?? '') ==
                            plate(value('Vehicle'))),
              ),
          'Vehicle or slot already allocated',
        );
      case 'Tenant':
        needed(['Flat', 'Start date', 'End date']);
        require(
          !others.any((e) => sameUnit(e) && overlap(e)),
          'Overlapping tenancy',
        );
      case 'Membership Category':
        paise(value('Fee'));
      case 'Membership':
        needed([
          'Membership number',
          'Flat',
          'Category',
          'Full name',
          'Join date',
        ]);
      case 'Nomination':
        needed(['Member', 'Percentage', 'Start date']);
        final n = paise(value('Percentage'));
        final total = others
            .where((e) => e.fields['Member'] == f['Member'])
            .fold<int>(n, (n, e) => n + paise(e.fields['Percentage']!));
        require(
          n > 0 && total <= 10000,
          'Nominee shares must be positive and total at most 100%',
        );
      case 'Share Management':
        needed(['Member', 'Range', 'Issue date']);
        (int, int) parse(String range) {
          final pair = range.split('-');
          final a = int.tryParse(pair.first.trim()) ?? 0,
              b = int.tryParse(pair.last.trim()) ?? 0;
          require(pair.length <= 2 && a > 0 && a <= b, 'Invalid share range');
          return (a, b);
        }
        final (a, b) = parse(value('Range'));
        if (value('Denomination').isNotEmpty) {
          require(shareValue(f) > 0, 'Check share denomination');
        }
        for (final e in others) {
          final (x, y) = parse(e.fields['Range']!);
          require(b < x || a > y, 'Overlapping shares');
        }
      case 'Managing Committee':
        needed(['Post', 'Start date', 'End date']);
        require(
          !others.any(
            (e) => e.fields['Post'] == f['Post'] && overlap(e) && same(e),
          ),
          'Duplicate term',
        );
      case 'Caretaker / POA':
        needed(['Flat', 'Start date', 'End date']);
      case 'Loan & Lien':
        needed(['Flat', 'Lender', 'Start date']);
    }
  }
}

typedef OpeningSummary = ({
  int principal,
  int interest,
  int advance,
  int net,
  bool posted,
  bool locked,
});

extension OpeningAccountRules on Society {
  OpeningSummary openingFor(int year, String unit) {
    final rows = books(year).where((v) => v.unit == unit).toList();
    var principal = 0, interest = 0, advance = 0;
    var hasOpening = false;
    for (final v in rows.where((v) => v.type == 'Opening')) {
      hasOpening = true;
      final d = v.details;
      if (d.containsKey('principal') ||
          d.containsKey('interest') ||
          d.containsKey('advance')) {
        principal += int.tryParse(d['principal'] ?? '0') ?? 0;
        interest += int.tryParse(d['interest'] ?? '0') ?? 0;
        advance += int.tryParse(d['advance'] ?? '0') ?? 0;
      } else {
        final amount = v.lines[debt] ?? 0;
        if (amount > 0) {
          principal += amount;
        } else {
          advance -= amount;
        }
      }
    }
    return (
      principal: principal,
      interest: interest,
      advance: advance,
      net: principal + interest - advance,
      posted: hasOpening,
      locked: rows.isNotEmpty,
    );
  }
}
