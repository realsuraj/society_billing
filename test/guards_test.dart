import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:society_desk/data/local.dart';
import 'package:society_desk/domain/operations.dart';
import 'package:society_desk/domain/society.dart';

void main() {
  late Society s;
  void post(Command cmd) => s.apply(2026, cmd);
  void reject(Command cmd) {
    final before = jsonEncode(s);
    expect(() => post(cmd), throwsStateError);
    expect(jsonEncode(s), before);
  }

  setUp(() => s = cedar());
  test('SET-06 CON-01 CON-02 calendar boundary and exact contra', () {
    post(const Save('Bank Accounts', {'Name': 'QA Bank'}));
    post(const Generate(4));
    post(const Receive(1, 300000, 'Cash', '2026-04-01'));
    post(const Receive(2, 200000, 'Cash', '2026-04-01'));
    Transfer move(String day, int amount, [String dr = 'QA Bank']) =>
        Transfer('Contra', day, dr, 'Cash', amount, 'Test movement');
    reject(const AddYear(2026));
    for (final date in ['2026-03-31', '2027-04-01', '2027-02-29']) {
      reject(move(date, 100000));
    }
    for (final amount in [0, -100]) {
      reject(move('2026-05-02', amount));
    }
    for (final account in ['Cash', 'Missing', 'Water']) {
      reject(move('2026-05-02', 100000, account));
    }
    post(move('2027-03-31', 100000));
    expect(s.trial(2026)['Cash'], 400000);
    expect(s.trial(2026)['QA Bank'], 100000);
    expect(s.ledgerRows(2026, 'Cash').last.$3, 400000);
    expect(s.ledgerRows(2026, 'QA Bank').single.$3, 100000);
    expect(s.journal.last.lines, {'Cash': -100000, 'QA Bank': 100000});
  });
  test('REC-04 REC-05 REC-07 invalid values and bank reference reuse', () {
    post(const Save('Bank Accounts', {'Name': 'QA Bank'}));
    post(const Generate(4));
    for (final value in ['abc', '0.001', '-2', '1.2.3', '']) {
      expect(() => paise(value), throwsFormatException);
    }
    for (final n in [0, -1, 350000]) {
      reject(Receive(1, n, 'Cash', '2026-04-01'));
    }
    reject(const Receive(1, 100, 'Cash', '2026-03-31'));
    reject(
      const Receive(1, 100, 'Foreign Bank', '2026-04-01', reference: 'ref'),
    );
    reject(const Receive(1, 100, 'QA Bank', '2026-04-01'));
    post(const Receive(1, 100, 'QA Bank', '2026-04-01', reference: 'REF'));
    reject(const Receive(2, 100, 'QA Bank', '2026-04-01', reference: ' ref '));
    expect(s.journal.length, 5);
    expect(s.trial(2026)['QA Bank'], 100);
  });
  test(
    'JRN-02 PAY-02 corrections cannot overpay vendor or reuse a reference',
    () {
      PostLines journal(int credit, [String key = 'Cash']) => PostLines(
        'Journal',
        '2026-04-01',
        'J1',
        {'General expense': 15000, key: credit},
      );
      reject(journal(-14999));
      reject(journal(-15000, 'Unknown'));
      post(journal(-15000));
      post(journal(-15000));
      expect(s.journal.length, 1);
      post(const Save('Vendors', {'Name': 'Supplier'}));
      post(
        PostLines('Purchase entry', '2026-04-01', 'P1', {
          'General expense': 120000,
        }, party: 'Supplier'),
      );
      PostLines pay(int n, [String bank = 'Cash']) => PostLines(
        'Vendor payment',
        '2026-05-01',
        'PV1',
        {bank: -n},
        party: 'Supplier',
      );
      for (final amount in [-1, 0, 120001]) {
        reject(pay(amount));
      }
      reject(pay(70000, 'Unknown'));
      final before = s.trial(2026);
      post(pay(70000));
      expect(s.trial(2026)['Vendor / Supplier'], -50000);
      post(const Reverse(3, date: '2026-05-02', reason: 'Cancelled'));
      expect(s.trial(2026), before);
      expect(s.journal[2].amount, 70000);
    },
  );
  test('CLOSE-01 CLOSE-03 outstanding bank and closed year guards', () {
    post(const Save('Bank Accounts', {'Name': 'QA Bank'}));
    post(const Generate(4));
    post(const Receive(1, 300000, 'QA Bank', '2026-04-02', reference: 'R1'));
    reject(const CloseYear());
    post(const AddYear(2027));
    reject(const CloseYear());
    post(const Reconcile(5, 'QA Bank'));
    final trial = s.trial(2026);
    post(const CloseYear());
    for (final c in <Command>[
      const Generate(5),
      const Receive(2, 100, 'Cash', '2026-05-01'),
      PostLines('Journal', '2026-05-01', 'J1', {
        'Cash': 100,
        'Other income': -100,
      }),
      const Opening('A102', 100),
      const Reverse(5),
      const CloseYear(),
    ]) {
      reject(c);
    }
    expect(s.trial(2026), trial);
  });
}
