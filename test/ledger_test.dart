import 'package:flutter_test/flutter_test.dart';
import 'package:society_desk/data/local.dart';
import 'package:society_desk/domain/society.dart';
import 'package:society_desk/domain/operations.dart';

void main() {
  late Society s;
  void post(Command c) => s.apply(2026, c);
  setUp(() => s = cedar());
  test('SAL-01 SAL-02 SAL-03 PUR-01 PUR-02 PUR-03 PUR-04 linked trade', () {
    post(const Save('Customers', {'Name': 'Test buyer'}));
    post(const Save('Vendors', {'Name': 'Test vendor'}));
    void trade(String kind, String ref, Map<String, int> lines, String party) =>
        post(PostLines(kind, '2026-04-02', ref, lines, party: party));
    trade('Sale', 'S1', {'Other income': -100000}, 'Test buyer');
    trade('Customer receipt', 'R1', {'Cash': 70000}, 'Test buyer');
    trade('Sales credit', 'C1', {'Other income': 10000}, 'Test buyer');
    expect(s.trial(2026)['Customer / Test buyer'], 20000);
    post(const Save('Ledgers', {'Name': 'Testing', 'Group': 'Expense'}));
    trade('Purchase entry', 'P1', {
      'General expense': 70000,
      'Testing': 50000,
    }, 'Test vendor');
    expect(
      () =>
          trade('Purchase entry', 'P1', {'General expense': 10}, 'Test vendor'),
      throwsStateError,
    );
    trade('Vendor payment', 'V1', {'Cash': -70000}, 'Test vendor');
    expect(s.trial(2026)['Vendor / Test vendor'], -50000);
  });
  test('GL-01 JRN-01 JRN-02 balanced multi-line and subgroup', () {
    post(const Save('Groups', {'Name': 'Services', 'Group': 'Expense'}));
    post(const Save('Ledgers', {'Name': 'Repairs', 'Group': 'Services'}));
    expect(s.nature('Repairs'), 'Expense');
    void journal(int n) => post(
      PostLines('Journal', '2026-04-05', 'J1', {
        'General expense': 10000,
        'Repairs': 5000,
        'Cash': n,
      }),
    );
    expect(() => journal(-14999), throwsStateError);
    expect(s.journal, isEmpty);
    journal(-15000);
    expect(s.journal.single.amount, 15000);
    expect(s.journal.single.lines.length, 3);
  });
  test('RECO-01 RECO-02 RECO-03 import match unmatch', () {
    post(const Save('Bank Accounts', {'Name': 'Demo'}));
    for (final n in [10000, 20000]) {
      post(Transfer('Contra', '2026-04-01', 'Demo', 'Cash', n, 'Test'));
    }
    const csv = ImportStatement(
      'Demo',
      '2026-04-01,A,100\n2026-04-01,B,200\n2026-04-02,C,250',
    );
    post(csv);
    expect(() => post(csv), throwsStateError);
    final rows = s.statementRows(2026);
    expect(rows.length, 3);
    for (int i = 0; i < 2; i++) {
      post(MatchStatement(rows[i].id, i + 1));
    }
    post(MatchStatement(rows.first.id, null));
    expect(s.matched(rows.first.id), isNull);
    post(MatchStatement(rows.first.id, 1));
    expect(
      rows.where((e) => s.matched(e.id) == null).single.fields['Amount'],
      '25000',
    );
  });
}
