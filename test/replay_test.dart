import 'package:flutter_test/flutter_test.dart';
import 'package:society_desk/application/workspace.dart';
import 'package:society_desk/data/local.dart';
import 'package:society_desk/domain/society.dart';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test('QA-003 REC-08 E2E-02 replay after reload and stale retry', () async {
    final repo = await LocalRepository.open(
      databaseFactoryFfi,
      inMemoryDatabasePath,
    );
    addTearDown(repo.db.close);
    final w = Workspace(repo);
    await w.load();
    w.select(w.societies.first);
    await w.submit(const Generate(4));
    void check(int due, int cash) {
      final t = w.current.trial(2026);
      expect(t[debt], due);
      expect(t['Cash'] ?? 0, cash);
      expect(t.values.where((v) => v > 0).reduce((a, b) => a + b), 1200000);
      expect(t.values.where((v) => v < 0).reduce((a, b) => a + b), -1200000);
    }

    check(1200000, 0);
    await w.submit(const Receive(1, 300000, 'Cash', '2026-04-04'));
    final before = w.current.revision;
    const r = Receive(2, 150000, 'Cash', '2026-04-05', requestId: 'retry');
    await w.submit(r);
    await w.load();
    w.select(w.societies.first);
    await w.submit(r);
    expect((await repo.execute('demo1', before, 2026, r)).journal.length, 6);
    await expectLater(
      w.submit(const Receive(2, 1, 'Cash', '2026-04-05', requestId: 'retry')),
      throwsStateError,
    );
    check(750000, 450000);
    await w.submit(const Reverse(6));
    check(900000, 300000);
    await w.submit(r);
    check(900000, 300000);
    await w.submit(
      const Receive(2, 150000, 'Cash', '2026-04-05', requestId: 'new'),
    );
    check(750000, 450000);
  });
  test('QA-032 delayed response preserves selection', () async {
    final repo = await LocalRepository.open(
      databaseFactoryFfi,
      inMemoryDatabasePath,
    );
    addTearDown(repo.db.close);
    final w = Workspace(repo);
    await w.load();
    w.select(w.societies.first);
    final pending = w.submit(const Generate(4));
    w.select(w.societies.last);
    await pending;
    expect(w.current.id, 'demo2');
    expect(w.societies.first.journal.length, 4);
  });
}
