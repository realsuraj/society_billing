import 'package:flutter_test/flutter_test.dart';
import 'package:society_desk/data/local.dart';
import 'package:society_desk/domain/society.dart';
import 'package:society_desk/domain/operations.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test('E2E-01 BILL-09 BILL-19 BILL-20 create from scratch, repair missing owner and race posts', () async {
    final repo = await LocalRepository.open(
      databaseFactoryFfi,
      inMemoryDatabasePath,
    );
    addTearDown(repo.db.close);
    var s = await repo.create({
      'Name': 'Fixture Tower',
      'City': 'Test City',
    }, 2026);
    expect(s.journal, isEmpty);
    expect(
      s.accounts,
      containsAll(['Cash', 'General expense', 'Other income']),
    );
    Future<void> add(String kind, Fields fields) async {
      s = await repo.execute(s.id, s.revision, 2026, Save(kind, fields));
    }

    await add('Buildings', {'Name': 'Tower'});
    await add('Wings', {'Building': 'Tower', 'Code': 'A'});
    for (final head in ['Maintenance', 'Water']) {
      await add(charge, {
        'Name': head,
        'Basis': 'Fixed',
        'Rate': head == 'Maintenance' ? '2500' : '500',
      });
    }
    for (final unit in ['A101', 'A102', 'A201', 'A202']) {
      await add(flat, {
        'Number': unit,
        'Area': '650',
        'Wing': s.list('Wings').single.link,
        'Usage': 'Residential',
      });
      if (unit != 'A202') {
        await add(owner, {
          'Name': 'Test $unit',
          'Flat': unit,
          'Start date': '2026-04-01',
        });
      }
      for (final head in s.list(charge)) {
        await add(allocation, {'Charge': head.name, 'Flat': unit});
      }
    }
    await add(policy, {
      'Bill day': '1',
      'Due after days': '15',
      'Message': 'Test footer',
    });
    Future<Society> issue() =>
        repo.execute(s.id, s.revision, 2026, const Generate(4));
    await expectLater(
      issue(),
      throwsA(
        isA<StateError>().having((e) => e.message, 'flat', contains('A202')),
      ),
    );
    expect((await repo.all()).last.journal, isEmpty);
    await add(owner, {
      'Name': 'Test A202',
      'Flat': 'A202',
      'Start date': '2026-04-01',
    });
    expect(s.preview(2026, 4).length, 4);
    Future<bool> race() async {
      try {
        await issue();
        return true;
      } on StateError catch (e) {
        expect(e.message, contains('Changes detected'));
        return false;
      }
    }

    expect(await Future.wait([race(), race()]), unorderedEquals([true, false]));
    s = (await repo.all()).last;
    expect(s.journal, hasLength(4));
    expect(s.journal.map((v) => v.unit).toSet(), hasLength(4));
    expect(
      s.journal.every(
        (v) => v.amount == 300000 && v.memo.contains('Test footer'),
      ),
      isTrue,
    );
    expect(s.trial(2026), {
      debt: 1200000,
      'Maintenance': -1000000,
      'Water': -200000,
    });
    await expectLater(
      issue(),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'duplicate',
          contains('Already billed'),
        ),
      ),
    );
    expect((await repo.all()).last.journal, hasLength(4));
  });
}
