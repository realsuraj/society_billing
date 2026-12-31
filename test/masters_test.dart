import 'package:flutter_test/flutter_test.dart';
import 'package:society_desk/data/local.dart';
import 'package:society_desk/domain/society.dart';
import 'package:society_desk/domain/operations.dart';
import 'package:society_desk/presentation/ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'dart:convert';
import 'dart:io' as io;

void main() {
  sqfliteFfiInit();
  test('SET-02 SET-03 SET-04 SET-05 SET-06 SOC-01 SOC-02 SOC-03 SOC-04 SOC-05 SOC-06 SOC-07 SOC-09 SOC-11 disk reopen', () async {
    final dir = await io.Directory.systemTemp.createTemp('society-qa-');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/fixture.db';
    final repo = await LocalRepository.open(databaseFactoryFfi, path);
    const profile = {'Name': 'Test Society', 'City': 'Mumbai'};
    var s = await repo.create(profile, 2026);
    Future<void> post(Command c) async {
      s = await repo.execute(s.id, s.revision, 2026, c);
    }

    await expectLater(repo.create(profile, 2026), throwsStateError);
    await expectLater(repo.create({'Name': ''}, 2026), throwsStateError);
    await post(
      const Save('Society Profile', {
        'Name': 'Test Society',
        'City': 'Pune',
      }, 1),
    );
    await post(const AddYear(2027));
    await expectLater(post(const AddYear(2027)), throwsStateError);
    for (final name in ['East', 'West']) {
      final building = Save('Buildings', {'Name': name});
      await post(building);
      await expectLater(post(building), throwsStateError);
      final wing = Save('Wings', {'Code': 'A', 'Building': name});
      await post(wing);
      await expectLater(post(wing), throwsStateError);
    }
    await expectLater(
      post(const Save('Wings', {'Code': 'B'})),
      throwsStateError,
    );
    await expectLater(
      post(const Save(flat, {'Number': '101', 'Wing': 'A', 'Area': '500'})),
      throwsStateError,
    );
    for (final wing in s.list('Wings')) {
      final label = wing.fields['Building']!;
      final unit = Save(flat, {
        'Number': '$label-101',
        'Wing': wing.link,
        'Area': '650.50',
        'Terrace': '25',
        'Usage': label == 'East' ? 'Commercial' : 'Residential',
      });
      await post(unit);
      await expectLater(post(unit), throwsStateError);
      await post(
        Save(owner, {
          'Name': 'Demo Person',
          'Flat': '$label-101',
          'Start date': '2026-04-01',
        }),
      );
    }
    await repo.db.close();
    final db = await LocalRepository.open(databaseFactoryFfi, path);
    addTearDown(db.db.close);
    final saved = (await db.all()).last;
    expect(saved.list(owner).length, 2);
    expect(saved.list(flat).map((e) => e.fields['Wing']).toSet().length, 2);
    expect(saved.entries.first.fields['City'], 'Pune');
    expect(saved.years, [2026, 2027]);
    expect(saved.history, isNotEmpty);
  });
  test('MG-01 MG-03 MG-05 MG-07 MG-09 MG-10 share and authority records', () {
    final s = cedar();
    expect(s.journal, isEmpty);
    void add(String k, Fields f) => s.apply(2026, Save(k, f));
    const share = {
      'Certificate': 'S1',
      'Member': 'M-A101',
      'Range': '1-5',
      'Issue date': '2026-05-01',
      'Denomination': '50',
    };
    add('Share Management', share);
    expect(shareValue(share), 25000);
    expect(
      () => add('Share Management', {
        ...share,
        'Certificate': 'S2',
        'Range': '4-7',
      }),
      throwsStateError,
    );
    final period = {
      'Flat': 'A101',
      'Start date': '2026-04-01',
      'End date': '2026-05-01',
    };
    add('Loan & Lien', {'Reference': 'Loan1', 'Lender': 'Demo', ...period});
    add('Caretaker / POA', {'Name': 'Test', 'Authority': 'View', ...period});
    expect(effective(period, '2026-04-10'), true);
    expect(effective(period, '2026-05-02'), false);
    expect(s.ownerAt('A202', '2026-04-02')!.name, 'Demo Riya Kulkarni');
    expect(s.list('Parking').first.fields['Vehicle'], 'DEMO-CAR-001');
  });
  test(
    'BILL-01 BILL-02 BILL-07 BILL-10 BILL-16 BILL-17 BILL-18 CFG-05 PDF scope',
    () async {
      final s = cedar();
      expect(s.list(allocation), hasLength(8));
      expect(s.list(charge), hasLength(2));
      expect(
        () => s.apply(
          2026,
          const Save(charge, {
            'Name': 'Water',
            'Rate': '500',
            'Basis': 'Fixed',
          }),
        ),
        throwsStateError,
      );
      final preview = s.preview(2026, 4);
      expect(s.journal, isEmpty);
      for (final b in preview) {
        expect(b.amount, 300000);
        expect(b.lines.length, 3);
        expect(b.date, '2026-04-01');
        expect(b.details['due'], '2026-04-16');
      }
      s.apply(2026, const Generate(4));
      final snapshot = jsonEncode(s.journal);
      final rule = s.list(policy).single;
      s.apply(
        2026,
        Save(policy, {...rule.fields, 'Message': 'New message'}, rule.id),
      );
      expect(s.preview(2026, 5).first.memo, contains('New message'));
      expect(jsonEncode(s.journal), snapshot);
      final pdf = await registerPdf(
        s,
        2026,
        'Bill Register',
        s.books(2026),
        null,
      ).save();
      expect(ascii.decode(pdf.take(4).toList()), '%PDF');
      expect(
        () => registerPdf(s, 2027, 'Wrong', s.books(2026), null),
        throwsStateError,
      );
    },
  );
  test('REC-08 SQLite rollback after failed update and retry', () async {
    final repo = await LocalRepository.open(
      databaseFactoryFfi,
      inMemoryDatabasePath,
    );
    addTearDown(repo.db.close);
    var s = (await repo.all()).first;
    s = await repo.execute(s.id, s.revision, 2026, const Generate(4));
    await repo.db.execute(
      "CREATE TRIGGER fail_write BEFORE UPDATE ON societies BEGIN SELECT RAISE(ABORT, 'QA failure'); END",
    );
    const payment = Receive(
      1,
      150000,
      'Cash',
      '2026-04-04',
      requestId: 'Retry',
    );
    await expectLater(
      repo.execute(s.id, s.revision, 2026, payment),
      throwsA(isA<DatabaseException>()),
    );
    expect((await repo.all()).first.journal.length, 4);
    await repo.db.execute('DROP TRIGGER fail_write');
    await repo.execute(s.id, s.revision, 2026, payment);
    expect((await repo.all()).first.trial(2026)['Cash'], 150000);
  });
}
