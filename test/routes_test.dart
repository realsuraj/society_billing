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
  testWidgets('RPT-09 posted charge filter and drilldown', (t) async {
    screen(t, 1440);
    final db = Sandbox();
    final s = db.society..apply(2026, const Generate(4));
    final w = Workspace(db)
      ..societies = [s]
      ..select(s);
    await t.pumpWidget(Desk(w));
    await t.pumpAndSettle();
    open(t.element(find.byType(Dashboard)), 'Charge Item Register');
    await t.pumpAndSettle();
    expect(find.text('8 posted items'), findsOneWidget);
    expect(find.text('₹12,000'), findsOneWidget);
    for (final (name, total) in [
      ('Maintenance', '₹10,000'),
      ('Water', '₹2,000'),
    ]) {
      await t.enterText(find.byType(TextField), name);
      await t.pumpAndSettle();
      expect(find.text('4 posted items'), findsOneWidget);
      expect(find.text(total), findsOneWidget);
    }
    await tap(t, 'Water');
    expect(find.text('Bill #4'), findsOneWidget);
    expect(find.text('₹500 CR'), findsOneWidget);
  });
  testWidgets('RPT-20 historical outstanding and member ledger share cutoff', (
    t,
  ) async {
    screen(t, 1440);
    final db = Sandbox();
    final s = db.society
      ..apply(2026, const Generate(4))
      ..apply(2026, const Receive(1, 300000, 'Cash', '2026-05-10'))
      ..apply(2026, const Reverse(5, date: '2026-06-03', reason: 'Correction'));
    final w = Workspace(db)
      ..societies = [s]
      ..select(s);
    await t.pumpWidget(Desk(w));
    await t.pumpAndSettle();
    for (final (date, amount) in [
      ('2026-04-30', '₹12,000'),
      ('2026-05-31', '₹9,000'),
      ('2026-06-30', '₹12,000'),
    ]) {
      go(
        t.element(find.byType(Dashboard)),
        Report('Member Outstanding', initialCutoff: date),
      );
      await t.pumpAndSettle();
      expect(find.text(amount), findsOneWidget);
      if (date == '2026-05-31') {
        expect(find.text('A101'), findsNothing);
      } else {
        await tap(t, 'A101');
        expect(find.text('As of $date'), findsOneWidget);
        expect(
          find.text('A101  Receipt #5'),
          date == '2026-04-30' ? findsNothing : findsOneWidget,
        );
        await t.pageBack();
        await t.pumpAndSettle();
      }
      await t.pageBack();
      await t.pumpAndSettle();
    }
  });
  testWidgets('RPT-01 RPT-02 trial drilldown before and after reversal', (
    t,
  ) async {
    screen(t, 1440);
    final db = Sandbox();
    final s = db.society..apply(2026, const Generate(4));
    final w = Workspace(db)
      ..societies = [s]
      ..select(s);
    await t.pumpWidget(Desk(w));
    await t.pumpAndSettle();
    open(t.element(find.byType(Dashboard)), 'Trial Balance');
    await t.pumpAndSettle();
    expect(find.text('₹12,000 DR'), findsOneWidget);
    expect(find.text('₹10,000 CR'), findsOneWidget);
    expect(find.text('₹2,000 CR'), findsOneWidget);
    await tap(t, debt);
    for (final (n, unit) in ['A101', 'A102', 'A201', 'A202'].indexed) {
      expect(find.text('$unit  Bill #${n + 1}'), findsOneWidget);
    }
    await tap(t, debt);
    await w.submit(const Receive(1, 300000, 'Cash', '2026-04-03'));
    await w.submit(const Receive(2, 150000, 'Cash', '2026-04-04'));
    await t.pumpAndSettle();
    expect(find.text('₹7,500 DR'), findsOneWidget);
    expect(find.text('₹4,500 DR'), findsOneWidget);
    await w.submit(const Reverse(6));
    await t.pumpAndSettle();
    expect(find.text('₹9,000 DR'), findsOneWidget);
    expect(find.text('₹3,000 DR'), findsOneWidget);
    expect(find.text('₹12,000'), findsOneWidget);
  });
  testWidgets('BILL-24 unpaid draft excludes paid flats and makes no writes', (
    t,
  ) async {
    screen(t, 1440);
    final db = Sandbox();
    final s = db.society
      ..apply(2026, const Generate(4))
      ..apply(2026, const Receive(1, 300000, 'Cash', '2026-04-02'))
      ..apply(2026, const Receive(2, 150000, 'Cash', '2026-04-02'));
    final w = Workspace(db)
      ..societies = [s]
      ..select(s);
    final revision = s.revision;
    await t.pumpWidget(Desk(w));
    await t.pumpAndSettle();
    open(t.element(find.byType(Dashboard)), 'Bill Reminder');
    await t.pumpAndSettle();
    expect(find.textContaining('A101'), findsNothing);
    expect(find.text('A201 • ₹3,000'), findsOneWidget);
    expect(find.text('A202 • ₹3,000'), findsOneWidget);
    expect(find.textContaining('Missing contact'), findsNWidgets(3));
    await tap(t, 'A102 • ₹1,500');
    await tap(t, 'Preview selected (1)');
    expect(find.textContaining('outstanding balance for A102'), findsOneWidget);
    expect(s.revision, revision);
  });
  testWidgets('RPT-13 RPT-14 RPT-15 effective management registers', (t) async {
    screen(t, 1440);
    final db = Sandbox();
    final s = db.society;
    for (final n in ['60', '40']) {
      s.apply(
        2026,
        Save('Nomination', {
          'Name': 'Test $n',
          'Member': 'M-A101',
          'Start date': '2026-04-01',
          'Percentage': n,
          'Relationship': 'Sibling',
        }),
      );
    }
    s.apply(
      2026,
      const Save('Share Management', {
        'Certificate': 'C1',
        'Member': 'M-A101',
        'Range': '1-5',
        'Issue date': '2026-04-04',
        'Denomination': '50',
      }),
    );
    s.apply(
      2026,
      const Save('Loan & Lien', {
        'Reference': 'L1',
        'Flat': 'A101',
        'Lender': 'Test bank',
        'Start date': '2026-04-01',
        'End date': '2026-06-30',
      }),
    );
    final w = Workspace(db)
      ..societies = [s]
      ..select(s);
    await t.pumpWidget(Desk(w));
    await t.pumpAndSettle();
    for (final (title, expected) in [
      ('Nomination Register', 'Test 60 • 60%'),
      ('Bank Lien', 'L1 • Test bank'),
      ('Tenant Listing', 'Owner Demo Riya Kulkarni'),
      ('Parking Allotment', 'P01 • DEMO-CAR-001'),
      ('Share Register', 'C1 • 1-5 • ₹250'),
      ('Member List', '4 records'),
      ('Intercom', '4 records'),
    ]) {
      open(t.element(find.byType(Dashboard)), title);
      await t.pumpAndSettle();
      expect(find.textContaining(expected), findsOneWidget, reason: title);
      if (title == 'Nomination Register') {
        expect(find.text('Test 40 • 40%'), findsOneWidget);
      }
      if (title == 'Bank Lien') {
        expect(find.textContaining('Expired'), findsOneWidget);
      }
      await t.enterText(find.byType(TextField), 'A101');
      await t.pumpAndSettle();
      expect(find.textContaining('A202'), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
    }
  });
  testWidgets('RPT-04 RPT-10 RPT-11 running ledger and reversal filters', (
    t,
  ) async {
    screen(t, 1440);
    final db = Sandbox();
    final s = db.society
      ..apply(2026, const Generate(4))
      ..apply(2026, const Receive(1, 300000, 'Cash', '2026-04-02'))
      ..apply(2026, const Receive(2, 150000, 'Cash', '2026-04-02'))
      ..apply(2026, const Reverse(6, date: '2026-04-03', reason: 'Correction'));
    final w = Workspace(db)
      ..societies = [s]
      ..select(s);
    await t.pumpWidget(Desk(w));
    await t.pumpAndSettle();
    Future<void> show(Report page) async {
      go(t.element(find.byType(Dashboard)), page);
      await t.pumpAndSettle();
    }

    Future<void> back() async {
      await t.pageBack();
      await t.pumpAndSettle();
    }

    await show(const Report('General Ledger', unit: 'Maintenance'));
    expect(find.textContaining('Closing balance   ₹10,000 CR'), findsOneWidget);
    await tap(t, 'A102  Bill #2');
    expect(find.text('Bill #2'), findsOneWidget);
    await back();
    await back();
    await show(
      const Report('Member Ledger', unit: 'A102', initialCutoff: '2026-04-02'),
    );
    expect(find.textContaining('Closing balance   ₹1,500 DR'), findsOneWidget);
    expect(find.textContaining('₹1,500 CR'), findsOneWidget);
    await tap(t, 'A102  Receipt #6');
    expect(find.text('Receipt #6'), findsOneWidget);
    await back();
    await back();
    await show(const Report('Receipt Register'));
    expect(find.text('Gross receipts ₹4,500'), findsOneWidget);
    expect(find.text('Net receipts ₹3,000'), findsOneWidget);
    await tap(t, 'Reversed');
    expect(find.text('A102  Receipt #6'), findsOneWidget);
    expect(find.text('A101  Receipt #5'), findsNothing);
    await tap(t, 'Offset');
    expect(find.text('A102  Reversal #7'), findsOneWidget);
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
