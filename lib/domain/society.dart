import 'dart:convert';

typedef Fields = Map<String, String>;
typedef Json = Map<String, dynamic>;

int paise(String value) {
  if (!RegExp(r'^\d{1,9}(\.\d{1,2})?$').hasMatch(value)) {
    throw const FormatException('Enter rupees with up to two decimal places');
  }
  final parts = value.split('.');
  return int.parse(parts.first) * 100 +
      (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
}

String decimal(int n) =>
    '${n < 0 ? '-' : ''}${n.abs() ~/ 100}.${(n.abs() % 100).toString().padLeft(2, '0')}';

class Entry {
  final int id;
  final String kind;
  final Fields fields;
  Entry(this.id, this.kind, Fields fields) : fields = Map.unmodifiable(fields);
  String get link => kind == 'Wings' ? '$name • ${fields["Building"]}' : name;
  String get name => fields.values.first;
  Json toJson() => {'id': id, 'kind': kind, 'fields': fields};
  factory Entry.read(Json j) =>
      Entry(j['id'], j['kind'], Fields.from(j['fields']));
}

class Voucher {
  final int number, year, invoice;
  final String type, date, unit, memo;
  final Map<String, int> lines;
  final Fields details;
  Voucher(
    this.number,
    this.year,
    this.type,
    this.date,
    this.unit,
    this.memo,
    Map<String, int> lines, [
    this.invoice = 0,
    Fields details = const {},
  ]) : lines = Map.unmodifiable(lines),
       details = Map.unmodifiable(details) {
    if (lines.values.fold(0, (a, b) => a + b) != 0 || amount <= 0) {
      throw StateError('Invalid journal');
    }
  }
  bool get payable =>
      type == 'Bill' || (type == 'Opening' && (lines[debt] ?? 0) > 0);
  String get registerType =>
      type == 'Reversal' ? details['originalType'] ?? 'Receipt' : type;
  bool reverses(Voucher original) =>
      type == 'Reversal' &&
      (details['original'] == '${original.number}' ||
          memo == '${original.type} #${original.number}');
  int appliedTo(int number) {
    final split = details['apply:$number'];
    if (split != null) return int.parse(split);
    if (details.keys.any((key) => key.startsWith('apply:'))) return 0;
    return invoice == number ? (lines[debt] ?? 0) : 0;
  }

  int get amount => lines.values.where((n) => n > 0).fold(0, (a, b) => a + b);
  Json toJson() => {
    'number': number,
    'year': year,
    'type': type,
    'date': date,
    'unit': unit,
    'memo': memo,
    'lines': lines,
    'invoice': invoice,
    'details': details,
  };
  factory Voucher.read(Json j) => Voucher(
    j['number'],
    j['year'],
    j['type'],
    j['date'],
    j['unit'],
    j['memo'],
    Map<String, int>.from(j['lines']),
    j['invoice'],
    Fields.from(j['details'] ?? {}),
  );
}

const debt = 'Member receivables';

class Society {
  final String id;
  int revision;
  final List<int> years;
  final List<Entry> entries;
  final List<Voucher> journal;
  final List<Json> history = [];
  Society(this.id, this.revision, this.years, this.entries, this.journal);
  factory Society.create(String id, Fields profile, int year) =>
      Society(id, 0, [year], [Entry(1, 'Society Profile', profile)], []);
  String get name => entries.first.name;
  List<Entry> list(String kind) =>
      entries.where((e) => e.kind == kind).toList();
  List<Voucher> books(int year, {String? asOf}) => journal
      .where(
        (v) => v.year == year && (asOf == null || v.date.compareTo(asOf) <= 0),
      )
      .toList();
  bool closed(int year) => list('Closed year').any((e) => e.name == '$year');
  int member(int year, String unit, {String? asOf}) => books(
    year,
    asOf: asOf,
  ).where((v) => v.unit == unit).fold(0, (n, v) => n + (v.lines[debt] ?? 0));
  int balance(Voucher bill, {String? asOf}) {
    if (!bill.payable) return bill.lines[debt] ?? bill.amount;
    final rows = books(bill.year, asOf: asOf).where((v) => v.unit == bill.unit);
    if (!rows.any((v) => v.number == bill.number)) return 0;
    final credit = rows
        .where((v) => v.type == 'Opening' && (v.lines[debt] ?? 0) < 0)
        .fold<int>(0, (n, v) => n - v.lines[debt]!);
    var unused = credit;
    final invoices = rows.where((v) => v.payable).toList()
      ..sort((a, b) => a.number.compareTo(b.number));
    for (final v in invoices) {
      final net = rows.fold<int>(v.amount, (n, r) => n + r.appliedTo(v.number));
      final offset = unused.clamp(0, net);
      if (v.number == bill.number) return net - offset;
      unused -= offset;
    }
    return 0;
  }

  Map<String, int> trial(int year, {String? asOf}) {
    final result = <String, int>{};
    for (final v in books(year, asOf: asOf)) {
      v.lines.forEach((k, n) => result[k] = (result[k] ?? 0) + n);
    }
    return result;
  }

  Json toJson() => {
    'id': id,
    'revision': revision,
    'years': years,
    'entries': entries,
    'journal': journal,
    'history': history,
  };
  factory Society.read(Json j) => Society(
    j['id'],
    j['revision'],
    List<int>.from(j['years']),
    [for (final e in j['entries']) Entry.read(e)],
    [for (final v in j['journal']) Voucher.read(v)],
  )..history.addAll(List<Json>.from(j['history'] ?? []));
}

sealed class Command {
  const Command();
}

class Save extends Command {
  final String kind;
  final Fields fields;
  final int? id;
  const Save(this.kind, this.fields, [this.id]);
}

class AddYear extends Command {
  final int year;
  const AddYear(this.year);
}

class Opening extends Command {
  final String unit;
  final int amount;
  const Opening(this.unit, this.amount);
}

class OpeningEntry {
  final String unit;
  final int principal, interest, advance;
  const OpeningEntry(this.unit, this.principal, this.interest, this.advance);
}

class SetOpeningAccounts extends Command {
  final List<OpeningEntry> items;
  final bool allowAfterTransactions;
  const SetOpeningAccounts(
    this.items, {
    this.allowAfterTransactions = false,
  });
}

class ImportOwners extends Command {
  final List<Fields> rows;
  final bool updateExisting;
  const ImportOwners(this.rows, {this.updateExisting = false});
}

class AllocationInput {
  final Fields fields;
  final int? id;
  const AllocationInput(this.fields, [this.id]);
}

class SaveAllocations extends Command {
  final List<AllocationInput> items;
  const SaveAllocations(this.items);
}

class Reconcile extends Command {
  final int number;
  final String bank;
  const Reconcile(this.number, this.bank);
}

class Generate extends Command {
  final int month;
  final Set<String>? units;
  const Generate(this.month, {this.units});
}

class Receive extends Command {
  final int bill, amount;
  final String account, date;
  final String requestId, reference;
  final bool oldestFirst;
  const Receive(
    this.bill,
    this.amount,
    this.account,
    this.date, {
    this.oldestFirst = false,
    this.requestId = '',
    this.reference = '',
  });
  String get fingerprint => jsonEncode([
    bill,
    amount,
    account,
    date,
    reference.trim(),
    if (oldestFirst) true,
  ]);
  String get key =>
      requestId.trim().isEmpty ? 'legacy:$fingerprint' : requestId.trim();
}

class Reverse extends Command {
  final int number;
  final String? date;
  final String reason;
  const Reverse(this.number, {this.date, this.reason = 'Receipt reversal'});
}

class MemberNote extends Command {
  final int bill, delta;
  final String account, date, reason;
  final String requestId;
  const MemberNote(
    this.bill,
    this.delta,
    this.account,
    this.date,
    this.reason, {
    this.requestId = '',
  });
}

class CloseYear extends Command {
  const CloseYear();
}

class PostLines extends Command {
  final String type, date, reference, party, memo;
  final Map<String, int> lines;
  PostLines(
    this.type,
    this.date,
    this.reference,
    this.lines, {
    this.party = '',
    this.memo = '',
  });
}

class ImportStatement extends Command {
  final String bank, csv;
  const ImportStatement(this.bank, this.csv);
}

class MatchStatement extends Command {
  final int row;
  final int? voucher;
  const MatchStatement(this.row, this.voucher);
}

class Transfer extends Command {
  final String type, date, dr, cr, note;
  final int amount;
  final String requestId;
  const Transfer(
    this.type,
    this.date,
    this.dr,
    this.cr,
    this.amount,
    this.note, {
    this.requestId = '',
  });
}

abstract interface class SocietyRepository {
  Future<List<Society>> all();
  Future<Society> create(Fields profile, int year);
  Future<Society> execute(String id, int revision, int year, Command command);
}
