import 'package:flutter_test/flutter_test.dart';
import 'package:society_desk/data/local.dart';
import 'package:society_desk/domain/society.dart';
import 'package:society_desk/domain/operations.dart';

void main() {
  late Society s;
  void post(Command c) => s.apply(2026, c);
  setUp(() => s = cedar());
  test('OPEN-01 OPEN-02 OPEN-03 signed balances and late guard', () {
    post(const Opening('A101', 200000));
    post(const Opening('A102', -50000));
    expect(s.trial(2026)[debt], 150000);
    expect(() => post(const Opening('A101', 1)), throwsStateError);
    post(const Generate(4));
    expect(s.balance(s.journal[3]), 250000);
    expect(() => post(const Opening('A201', 1)), throwsStateError);
  });
  test('NOTE-01 NOTE-02 immutable bill and signed notes', () {
    post(const Generate(4));
    final b = s.journal.first;
    post(const MemberNote(1, 10000, 'Water', '2026-04-02', 'Correction'));
    expect(s.balance(b), 310000);
    post(const MemberNote(1, -20000, 'Water', '2026-04-03', 'Correction'));
    expect(s.balance(b), 290000);
    expect(b.amount, 300000);
    expect(() => b.lines[debt] = 0, throwsUnsupportedError);
  });
  test('REC-06 FIFO can exhaust a receipt before the selected bill', () {
    post(const Generate(4));
    post(const Generate(5));
    post(const Receive(5, 100000, 'Cash', '2026-05-05', oldestFirst: true));
    expect(s.balance(s.journal.first), 200000);
    expect(s.balance(s.journal[4]), 300000);
    post(const Reverse(9));
    expect(s.balance(s.journal.first), 300000);
    expect(s.balance(s.journal[4]), 300000);
  });
  test('REC-06 split and reverse', () {
    post(const Generate(4));
    post(const Generate(5));
    post(const Receive(5, 400000, 'Cash', '2026-05-05', oldestFirst: true));
    expect(s.balance(s.journal.first), 0);
    expect(s.balance(s.journal[4]), 200000);
    post(const Reverse(9));
    expect(s.balance(s.journal.first), 300000);
    expect(s.balance(s.journal[4]), 300000);
  });
  test('REC-09 RPT-20 reversal value date', () {
    post(const Generate(4));
    post(const Receive(1, 300000, 'Cash', '2026-05-10'));
    post(const Reverse(5, date: '2026-06-03', reason: 'Correction'));
    expect(s.trial(2026, asOf: '2026-04-30')[debt], 1200000);
    expect(s.trial(2026, asOf: '2026-05-31')[debt], 900000);
    expect(s.trial(2026, asOf: '2026-06-30')[debt], 1200000);
    expect(s.balance(s.journal.first, asOf: '2026-05-31'), 0);
  });
  test('CLOSE-02 CLOSE-03 single carry and lock', () {
    post(const Generate(4));
    post(const Receive(1, 300000, 'Cash', '2026-05-10'));
    post(const AddYear(2027));
    post(const CloseYear());
    expect(s.trial(2027)[debt], 900000);
    expect(s.trial(2027)['Cash'], 300000);
    expect(s.trial(2027)['Retained surplus'], -1200000);
    expect(() => post(const Generate(5)), throwsStateError);
    expect(() => post(const CloseYear()), throwsStateError);
  });
  test('CON-01 CON-02 REC-04 QA-009 account integrity', () {
    post(const Save('Bank Accounts', {'Name': 'Demo'}));
    for (final n in ['Cash', 'cash', 'Other income', 'Demo']) {
      expect(
        () => post(Save('Ledgers', {'Name': n, 'Group': 'Assets'})),
        throwsStateError,
      );
    }
    for (final n in ['Missing', 'Water', 'Cash']) {
      expect(
        () =>
            post(Transfer('Contra', '2026-04-01', n, 'Cash', 100, 'transfer')),
        throwsStateError,
      );
    }
    post(const Generate(4));
    expect(
      () => post(const Receive(1, 100, 'Demo', '2026-04-02')),
      throwsStateError,
    );
    post(const Receive(1, 100, 'Demo', '2026-04-02', reference: 'TEST'));
    post(
      const Transfer('Contra', '2026-04-03', 'Cash', 'Demo', 100, 'transfer'),
    );
    expect(s.trial(2026)['Demo'], 0);
  });
}
