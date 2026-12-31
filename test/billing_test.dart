import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:society_desk/data/local.dart';
import 'package:society_desk/domain/society.dart';
import 'package:society_desk/domain/operations.dart';

void main() {
  late Society s;
  void put(String kind, Fields f, [int? id]) =>
      s.apply(2026, Save(kind, f, id));
  void rules(Fields overrides) {
    final item = s.list(policy).single;
    put(policy, {...item.fields, ...overrides}, item.id);
  }

  void add(
    String basis,
    String rate, {
    Fields extra = const {},
    Fields link = const {},
  }) {
    put(charge, {'Name': basis, 'Rate': rate, 'Basis': basis, ...extra});
    put(allocation, {'Charge': basis, 'Flat': 'A202', ...link});
  }

  setUp(() => s = cedar());
  test('CFG-05 posted policy and amounts survive rate changes', () {
    s.apply(2026, const Generate(4));
    final posted = jsonEncode(s.journal);
    final item = s.list(charge).firstWhere((e) => e.name == 'Maintenance');
    put(charge, {...item.fields, 'Rate': '2600'}, item.id);
    rules({'Annual interest %': '15'});
    expect(jsonEncode(s.journal), posted);
    expect(s.trial(2026)[debt], 1200000);
    final next = s.preview(2026, 5).first;
    expect(next.amount, 310000);
    expect(jsonDecode(next.details['policy']!)['Annual interest %'], '15');
  });
  test('BILL-05 BILL-06 monthly readings remain separate', () {
    add(
      'Meter',
      '10',
      link: {'Previous': '100', 'Current': '115', 'Period': '2026-04'},
    );
    const reading = {
      'Charge': 'Meter',
      'Flat': 'A202',
      'Previous': '115',
      'Current': '125',
      'Period': '2026-05',
    };
    put(allocation, reading);
    expect(() => put(allocation, reading), throwsStateError);
    expect(
      () => put(allocation, {...reading, 'Period': '2026-06', 'Current': '10'}),
      throwsStateError,
    );
    expect(s.preview(2026, 4).last.lines['Meter'], -15000);
    expect(s.preview(2026, 5).last.lines['Meter'], -10000);
    final head = s.list(charge).last;
    expect(
      () => put(charge, {...head.fields, 'Basis': 'Fixed'}, head.id),
      throwsStateError,
    );
  });
  test('BILL-11 BILL-13 annual and half-yearly, grace and exact rate', () {
    for (final (cycle, total) in [
      ('Annual', 3600000),
      ('Half-yearly', 1800000),
    ]) {
      rules({'Frequency': cycle});
      expect(s.preview(2026, 4).first.amount, total);
    }
    rules({
      'Frequency': 'Monthly',
      'Annual interest %': '21',
      'Grace days': '2',
    });
    s.apply(2026, const Generate(4));
    final saved = Society.read(jsonDecode(jsonEncode(s)));
    final cfg = saved.list(policy).single.fields;
    int interest(String date) => saved.simpleInterest(
      saved.journal.first,
      date,
      paise(cfg['Annual interest %']!),
      int.parse(cfg['Grace days']!),
    );
    expect(interest('2026-04-15'), 0);
    expect(interest('2026-04-18'), 0);
    expect(interest('2026-04-19'), 173);
  });
  test('SOC-11 QA-010 effective owners and frozen April', () {
    put(owner, {'Name': 'Next', 'Flat': 'A101', 'Start date': '2026-05-01'});
    s.apply(2026, const Generate(4));
    expect(s.journal.first.memo, contains('Aarav'));
    expect(s.preview(2026, 5).first.memo, contains('Next'));
  });
  test('BILL-09 BILL-11 BILL-12 BILL-19 scope and cycles', () {
    rules({'Frequency': 'Quarterly'});
    expect(s.preview(2026, 4).fold<int>(0, (n, b) => n + b.amount), 3600000);
    s.apply(2026, const Generate(4, units: {'A101'}));
    expect(() => s.preview(2026, 5), throwsStateError);
    expect(s.preview(2026, 4, units: {'A102'}).single.amount, 900000);
    rules({'Frequency': 'Bi-monthly', 'Timing': 'Arrears', 'Bill day': '31'});
    expect(s.preview(2026, 1).first.date, '2027-02-28');
    expect(s.preview(2026, 1).first.amount, 600000);
    expect(() => s.preview(2026, 3), throwsStateError);
    s.entries.removeWhere((e) => e.kind == policy);
    expect(() => s.preview(2026, 8), throwsStateError);
  });
  test('BILL-03 BILL-04 BILL-05 BILL-06 exact basis calculations', () {
    add('Area', '2');
    add('Terrace', '1');
    add('Tenant', '200');
    add(
      'Meter',
      '10',
      link: {'Previous': '120', 'Current': '135', 'Period': '2026-04'},
    );
    add('Additional', '400', link: {'Period': '2026-04'});
    add('Progressive', '100', extra: {'Tier rates': '100,200,300'});
    for (int i = 1; i <= 3; i++) {
      put('Parking', {
        'Slot': 'B$i',
        'Vehicle': 'TEST$i',
        'Flat': 'A202',
        'Class': '4 wheeler',
      });
      expect(
        s.preview(2026, 4).last.lines['Progressive'],
        [0, -10000, -30000, -60000][i],
      );
    }
    final b = s.preview(2026, 4).last;
    expect(b.lines['Area'], -205000);
    expect(b.lines['Terrace'], -7500);
    expect(b.lines['Tenant'], -20000);
    expect(b.lines['Meter'], -15000);
    expect(b.lines['Additional'], -40000);
    expect(s.preview(2026, 5).last.lines.containsKey('Additional'), false);
    expect(() => add('Unknown', '1'), throwsStateError);
  });
  test('BILL-14 ACT/365 segmented preview', () {
    s.apply(2026, const Generate(4));
    expect(s.simpleInterest(s.journal.first, '2026-04-26', 2100, 0), 1726);
    s.apply(2026, const Receive(1, 150000, 'Cash', '2026-04-22'));
    expect(s.simpleInterest(s.journal.first, '2026-04-26', 2100, 0), 1295);
  });
  test('MG-04 MG-06 MG-08 ADM-01 calendar and overlap', () {
    expect(
      () => put('Parking', {...s.list('Parking').single.fields, 'Slot': 'new'}),
      throwsStateError,
    );
    for (final date in ['2026-02-30', '2026-05-01']) {
      expect(
        () => put('Tenant', {
          ...s.list('Tenant').single.fields,
          'Name': 'Other',
          'Start date': date,
        }),
        throwsStateError,
      );
    }
    void nominate(String percent) => put('Nomination', {
      'Name': percent,
      'Member': 'M-A101',
      'Percentage': percent,
      'Start date': '2026-04-02',
    });
    nominate('60');
    nominate('40');
    expect(() => nominate('10'), throwsStateError);
    put('Committee Posts', {'Title': 'Chair'});
    expect(
      () => put('Managing Committee', {
        'Name': 'Demo',
        'Post': 'Chair',
        'Start date': '2026-06-01',
        'End date': '2026-05-01',
      }),
      throwsStateError,
    );
  });
}
