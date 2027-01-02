part of 'operations.dart';

const cycles = {
  'Monthly': 1,
  'Bi-monthly': 2,
  'Quarterly': 3,
  'Half-yearly': 6,
  'Annual': 12,
};
const bases = [
  'Fixed',
  'Variable',
  'Area',
  'Terrace',
  'Vehicle',
  'Progressive',
  'Tenant',
  'Meter',
  'Additional',
];

List<String> ownerListField(Fields fields, String prefix) {
  final values = <String>[];
  for (var i = 1; i <= 5; i++) {
    final value = (fields['$prefix $i'] ?? '').trim();
    if (value.isNotEmpty) values.add(value);
  }
  return values;
}

List<String> ownerJoined(Fields fields) =>
    ownerListField(fields, 'Joined owner');

List<String> ownerNominees(Fields fields) => ownerListField(fields, 'Nominee');

String normalizeWhatsappPhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 10) return '91$digits';
  return digits;
}

String whatsappOwnerMessage(Society society, Entry profile) {
  final f = profile.fields;
  final joined = ownerJoined(f);
  final nominees = ownerNominees(f);
  final lines = <String>[
    society.name,
    'Owner Profile',
    'Flat: ${f['Flat'] ?? ''}',
    'Name: ${f['Name'] ?? ''}',
    if ((f['Start date'] ?? '').isNotEmpty) 'Start Date: ${f['Start date']}',
    if ((f['Phone'] ?? '').isNotEmpty) 'Phone: ${f['Phone']}',
    if ((f['Email'] ?? '').isNotEmpty) 'Email: ${f['Email']}',
    if (joined.isNotEmpty) 'Joined Owners: ${joined.join(', ')}',
    if (nominees.isNotEmpty) 'Nominees: ${nominees.join(', ')}',
    if ((f['Address'] ?? '').isNotEmpty) 'Address: ${f['Address']}',
  ];
  return lines.join('\n');
}

Uri whatsappUri(String phone, String message) {
  final digits = normalizeWhatsappPhone(phone);
  final encoded = Uri.encodeComponent(message);
  return Uri.parse(
    digits.isEmpty
        ? 'https://wa.me/?text=$encoded'
        : 'https://wa.me/$digits?text=$encoded',
  );
}

DateTime calendar(String value) {
  final parsed = DateTime.tryParse(value);
  require(
    parsed != null && iso(parsed) == value,
    'Invalid calendar date: $value',
  );
  return DateTime.utc(parsed!.year, parsed.month, parsed.day);
}

int dayForPeriod(String period, int day) => day.clamp(
  1,
  DateTime.utc(
    int.parse(period.substring(0, 4)),
    int.parse(period.substring(5)) + 1,
    0,
  ).day,
);
bool effective(Fields f, String date) {
  final start = f['Start date'] ?? '';
  final end = f['End date'] ?? '';
  return start.compareTo(date) <= 0 &&
      (end.isEmpty || end.compareTo(date) >= 0);
}

int exactAmount(BigInt n, int divisor) {
  final value = (n + BigInt.from(divisor ~/ 2)) ~/ BigInt.from(divisor);
  require(
    value.isValidInt && value <= BigInt.from(900000000000000),
    'Amount outside supported range',
  );
  return value.toInt();
}

extension BillingRules on Society {
  Entry? ownerAt(String unit, String date) {
    final eligible =
        list(owner)
            .where((e) => e.fields['Flat'] == unit && effective(e.fields, date))
            .toList()
          ..sort(
            (a, b) => (b.fields['Start date'] ?? '').compareTo(
              a.fields['Start date'] ?? '',
            ),
          );
    return eligible.firstOrNull;
  }

  int simpleInterest(Voucher bill, String through, int basisPoints, int grace) {
    final due = bill.details['due'];
    require(
      due != null && basisPoints >= 0 && basisPoints <= 10000 && grace >= 0,
      'Invalid interest terms',
    );
    final start = calendar(due!).add(Duration(days: grace + 1));
    final end = calendar(through);
    var accrued = BigInt.zero;
    for (var d = start; !d.isAfter(end); d = d.add(const Duration(days: 1))) {
      accrued +=
          BigInt.from(balance(bill, asOf: iso(d))) * BigInt.from(basisPoints);
    }
    return exactAmount(accrued, 3650000);
  }

  int monthlyAmount(
    Entry unit,
    Entry item,
    Entry link,
    String month,
    String date,
  ) {
    final fields = item.fields;
    final basis = fields['Basis'];
    final override = link.fields['Override rate'] ?? '';
    final rate = paise(override.isEmpty ? fields['Rate']! : override);
    int count(String kind) => list(kind)
        .where(
          (e) => e.fields['Flat'] == unit.name && effective(e.fields, date),
        )
        .length;
    int times(int n) => exactAmount(BigInt.from(rate) * BigInt.from(n), 1);
    switch (basis) {
      case 'Fixed':
      case 'Variable':
        return rate;
      case 'Area':
      case 'Terrace':
        final size = unit.fields[basis] ?? '';
        return exactAmount(
          BigInt.from(rate) * BigInt.from(paise(size.isEmpty ? '0' : size)),
          100,
        );
      case 'Tenant':
        return count('Tenant') > 0 ? rate : 0;
      case 'Vehicle':
        return times(count('Parking'));
      case 'Progressive':
        final n = count('Parking');
        final tiers = fields['Tier rates']!
            .split(',')
            .map((v) => paise(v.trim()))
            .toList();
        require(n <= tiers.length, 'Missing vehicle tier for ${unit.name}');
        return tiers.take(n).fold(0, (a, b) => a + b);
      case 'Additional':
        return link.fields['Period'] == month ? rate : 0;
      case 'Meter':
        if (link.fields['Period'] != month) return 0;
        return times(
          int.parse(link.fields['Current']!) -
              int.parse(link.fields['Previous']!),
        );
      default:
        throw StateError('Unsupported basis for ${item.name}');
    }
  }

  List<Voucher> preview(int year, int month, {Set<String>? units}) {
    require(
      years.contains(year) && month >= 1 && month <= 12 && !closed(year),
      'Choose an open period',
    );
    final cfg = list(policy).firstOrNull;
    require(cfg != null, 'Configure Bill Posting before billing');
    final rules = cfg!.fields;
    final length = cycles[rules['Frequency'] ?? 'Monthly'];
    require(length != null, 'Choose billing frequency');
    final start = DateTime.utc(year + (month < 4 ? 1 : 0), month);
    final last = DateTime.utc(start.year, start.month + length!, 0);
    require(
      last.isBefore(DateTime.utc(year + 1, 4)),
      'Cycle crosses the financial year',
    );
    final anchor = rules['Timing'] == 'Arrears' ? last : start;
    final date = DateTime.utc(
      anchor.year,
      anchor.month,
      int.parse(rules['Bill day']!)
          .clamp(1, DateTime.utc(anchor.year, anchor.month + 1, 0).day),
    );
    final due = iso(
      date.add(Duration(days: int.parse(rules['Due after days']!))),
    );
    final months = [
      for (int i = 0; i < length; i++)
        iso(DateTime.utc(start.year, month + i)).substring(0, 7),
    ];
    final targets = list(flat)
        .where((u) => units == null || units.contains(u.name))
        .toList();
    require(
      targets.isNotEmpty && (units == null || targets.length == units.length),
      'Select valid flats',
    );
    final batch = <Voucher>[];
    for (final unit in targets) {
      require(
        !books(year).any(
          (v) =>
              v.type == 'Bill' &&
              v.unit == unit.name &&
              (v.details['periods'] ?? v.date.substring(0, 7))
                  .split(',')
                  .any(months.contains),
        ),
        'Already billed for ${unit.name} in this cycle',
      );
      final person = ownerAt(unit.name, iso(date));
      require(person != null, 'Add an effective owner for ${unit.name}');
      final heads = <String, int>{};
      final details = {
        'due': due,
        'periods': months.join(','),
        'owner': person!.name,
        'society': name,
        'policy': jsonEncode(rules),
      };
      for (final link in list(
        allocation,
      ).where((e) => e.fields['Flat'] == unit.name)) {
        final item = list(charge)
            .where((e) => e.name == link.fields['Charge'])
            .firstOrNull;
        require(item != null, 'Unknown charge for ${unit.name}');
        for (final period in months) {
          final when = iso(
            DateTime.utc(
              int.parse(period.substring(0, 4)),
              int.parse(period.substring(5)),
              dayForPeriod(period, int.parse(rules['Bill day']!)),
            ),
          );
          if (!effective(link.fields, when) || !effective(item!.fields, when)) {
            continue;
          }
          final value = monthlyAmount(unit, item, link, period, when);
          if (value > 0) {
            heads[item.name] = (heads[item.name] ?? 0) - value;
            details['line:$period:${item.id}'] = jsonEncode([
              item.fields,
              link.fields,
              value,
            ]);
          }
        }
      }
      require(
        heads.isNotEmpty,
        'Allocate applicable charges to ${unit.name} first',
      );
      final total = exactAmount(
        heads.values.fold<BigInt>(BigInt.zero, (n, v) => n - BigInt.from(v)),
        1,
      );
      batch.add(
        Voucher(
          journal.length + batch.length + 1,
          year,
          'Bill',
          iso(date),
          unit.name,
          '${person.name}\nDue $due\n${rules['Message'] ?? ''}'.trim(),
          {debt: total, ...heads},
          0,
          details,
        ),
      );
    }
    return batch;
  }
}
