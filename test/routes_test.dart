import 'package:flutter_test/flutter_test.dart';
import 'package:society_desk/data/local.dart';
import 'package:society_desk/domain/society.dart';
import 'package:society_desk/domain/operations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:society_desk/application/workspace.dart';
import 'package:society_desk/presentation/ui.dart';

class Sandbox extends Fake implements SocietyRepository {
  final society = cedar();
  @override
  Future<Society> execute(
    String id,
    int revision,
    int year,
    Command cmd,
  ) async {
    expect(id, society.id);
    expect(revision, society.revision);
    society.apply(year, cmd);
    return society;
  }
}

void main() {
  void screen(WidgetTester t, double width) {
    t.view.physicalSize = Size(width, width == 390 ? 844 : 1050);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }

  Future<void> tap(WidgetTester t, String text) async {
    final target = find.text(text).last;
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  testWidgets('UX-02 390px society list, selection, drawer, FY', (t) async {
    screen(t, 390);
    final db = Sandbox();
    final w = Workspace(db)..societies = [db.society];
    await t.pumpWidget(Desk(w));
    await t.pumpAndSettle();
    await tap(t, db.society.name);
    expect(find.text('Notice Board'), findsOneWidget);
    await t.tap(find.byTooltip('Menu'));
    await t.pumpAndSettle();
    expect(find.text('Billing'), findsOneWidget);
    await tap(t, 'Dashboard');
    await t.tap(find.byTooltip('Financial year'));
    await t.pumpAndSettle();
    expect(find.text(fy(2026)), findsWidgets);
  });
  testWidgets('BILL-17 BILL-18 REC-01 REC-02 post through UI', (t) async {
    screen(t, 1440);
    final db = Sandbox();
    final w = Workspace(db)..societies = [db.society];
    await t.pumpWidget(Desk(w));
    await t.pumpAndSettle();
    for (final label in [
      db.society.name,
      'Billing',
      'Bill Generation',
      'Post bills  •  ₹12,000',
      'Confirm',
      'A101  Bill #1',
      'Record Receipt',
      'Review',
      'Confirm',
    ]) {
      await tap(t, label);
    }
    expect(db.society.journal.length, 5);
    expect(db.society.trial(2026)['Cash'], 300000);
    expect(db.society.balance(db.society.journal.first), 0);
  });
  for (final section in menuItems.entries) {
    testWidgets('UX-01 routes ${section.key}', (t) async {
      screen(t, 1500);
      final db = Sandbox();
      final s = db.society;
      s.apply(2026, const Generate(4));
      s.apply(2026, const Receive(1, 100, 'Cash', '2026-04-02'));
      final w = Workspace(db)
        ..societies = [s]
        ..select(s);
      await t.pumpWidget(Desk(w));
      await t.pumpAndSettle();
      for (final label in section.value.$2.where((n) => n != 'Society List')) {
        final name = destinations[label] ?? label;
        final c = t.element(find.byType(Dashboard));
        open(c, name);
        await t.pumpAndSettle();
        expect(find.byType(AppBar), findsOneWidget, reason: name);
        if (find.byType(Records).evaluate().isNotEmpty) {
          await tap(t, 'Add');
          expect(find.byType(Editor), findsOneWidget);
          await t.pageBack();
          await t.pumpAndSettle();
        }
        debugPrint('Rendered $label');
        await t.pageBack();
        await t.pumpAndSettle();
      }
    });
  }
}
