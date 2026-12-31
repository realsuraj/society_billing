import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:society_desk/application/workspace.dart';
import 'package:society_desk/data/local.dart';
import 'package:society_desk/domain/society.dart';
import 'package:society_desk/domain/operations.dart';
import 'package:society_desk/presentation/ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test('April billing, receipt, reversal, isolation and rollback', () async {
    final repo = await LocalRepository.open(
      databaseFactoryFfi,
      inMemoryDatabasePath,
    );
    addTearDown(repo.db.close);
    final w = Workspace(repo);
    await w.load();
    w.select(w.societies.first);
    expect(w.current.preview(2026, 4).length, 4);
    await w.submit(const Generate(4));
    expect(w.current.trial(2026), {
      debt: 1200000,
      'Maintenance': -1000000,
      'Water': -200000,
    });
    await expectLater(w.submit(const Generate(4)), throwsStateError);
    await expectLater(
      w.submit(const Receive(1, 300001, 'Cash', '2026-04-03')),
      throwsStateError,
    );
    await w.submit(const Receive(1, 300000, 'Cash', '2026-04-03'));
    await w.submit(const Receive(2, 150000, 'Cash', '2026-04-03'));
    expect(w.current.trial(2026)[debt], 750000);
    expect(w.current.trial(2026)['Cash'], 450000);
    expect(w.current.journal.take(4).map(w.current.balance), [
      0,
      150000,
      300000,
      300000,
    ]);
    await w.submit(const Reverse(6));
    await expectLater(w.submit(const Reverse(6)), throwsStateError);
    final saved = await repo.all();
    expect(saved.first.trial(2026)[debt], 900000);
    expect(saved.first.trial(2026)['Cash'], 300000);
    expect(saved.last.journal, isEmpty);
    await w.submit(const AddYear(2027));
    expect(w.current.books(w.year), isEmpty);
  });
  for (final width in [1100, 1920]) {
    testWidgets('society-first navigation at $width', (t) async {
      t.view.physicalSize = Size(width.toDouble(), 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final w = Workspace(LocalRepositoryFake())
        ..societies = [
          cedar(),
          Society.create('other', {
            'Name': 'Maple Court',
            'City': 'Pune',
          }, 2026),
        ];
      await t.pumpWidget(Desk(w));
      expect(find.text('Billing'), findsNothing);
      await t.tap(find.text(w.societies.first.name));
      await t.pumpAndSettle();
      await t.tap(find.text('Billing'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Bill Generation'));
      await t.pumpAndSettle();
      await t.tap(find.text('Bill Generation'));
      await t.pumpAndSettle();
      expect(find.text('₹12,000'), findsOneWidget);
      await t.tap(find.text('SELECT SOCIETY'));
      await t.pumpAndSettle();
      expect(find.text('Billing'), findsNothing);
      await t.tap(find.text('Maple Court'));
      await t.pumpAndSettle();
      expect(find.text('Notice Board'), findsOneWidget);
      expect(find.text('Bill Generation'), findsNothing);
      expect(w.current.journal, isEmpty);
      expect(w.current.id, 'other');
    });
  }
}

class LocalRepositoryFake extends Fake implements SocietyRepository {}
