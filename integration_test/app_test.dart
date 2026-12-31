import 'dart:io' show Platform;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:society_desk/domain/society.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:society_desk/application/workspace.dart';
import 'package:society_desk/data/local.dart';
import 'package:society_desk/presentation/ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('E2E-02 Post and collect on isolated SQLite', (t) async {
    final desktop = Platform.isWindows || Platform.isLinux;
    if (desktop) sqfliteFfiInit();
    final repo = await LocalRepository.open(
      desktop ? databaseFactoryFfi : databaseFactory,
      inMemoryDatabasePath,
    );
    addTearDown(repo.db.close);
    final w = Workspace(repo);
    await w.load();
    await t.pumpWidget(Desk(w));
    await t.pumpAndSettle();
    Future<void> tap(String text) async {
      final matches = find.text(text);
      if (matches.evaluate().isEmpty) {
        for (final state
            in t.stateList<ScrollableState>(find.byType(Scrollable)).toList()) {
          if (state.position.axis == Axis.vertical) {
            state.position.jumpTo(state.position.maxScrollExtent);
            await t.pumpAndSettle();
            if (matches.evaluate().isNotEmpty) break;
          }
        }
      }
      expect(
        matches,
        findsWidgets,
        reason:
            'Looking for $text in ${t.widgetList<Text>(find.byType(Text)).map((v) => v.data)}',
      );
      final target = matches.last;
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await tap(w.societies.first.name);
    await tap('Generate Bills');
    await tap('Post bills  •  ₹12,000');
    await tap('Confirm');
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    await tap('A101  Bill #1');
    await tap('Record Receipt');
    await tap('Review');
    await tap('Confirm');
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect((await repo.all()).first.trial(2026)['Cash'], 300000);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap('A102  Bill #2');
    await tap('Record Receipt');
    await t.enterText(find.byType(TextField).first, '1500');
    await tap('Review');
    await tap('Confirm');
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    final saved = (await repo.all()).first;
    expect(saved.trial(2026)[debt], 750000);
    final payment = saved.journal.last;
    expect(payment.type, 'Receipt');
    await w.submit(
      Receive(
        2,
        150000,
        'Cash',
        payment.date,
        requestId: payment.details['request']!,
      ),
    );
    expect(w.current.journal.length, 6);
    await w.submit(
      const Reverse(6, date: '2026-04-30', reason: 'QA cancellation'),
    );
    final trial = (await repo.all()).first.trial(2026);
    expect(trial[debt], 900000);
    expect(trial['Cash'], 300000);
    expect(trial.values.where((v) => v > 0).reduce((a, b) => a + b), 1200000);
    expect(trial.values.where((v) => v < 0).reduce((a, b) => a + b), -1200000);
  });
}
