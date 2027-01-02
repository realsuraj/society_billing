import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:society_desk/application/workspace.dart';
import 'package:society_desk/data/local.dart';
import 'package:society_desk/domain/csv.dart';
import 'package:society_desk/domain/operations.dart';
import 'package:society_desk/domain/society.dart';
import 'package:society_desk/presentation/ui.dart';

class _Sandbox extends Fake implements SocietyRepository {
  final Society society;
  _Sandbox([Society? s]) : society = s ?? cedar();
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

  group('Owner Profile domain, WhatsApp, and CSV', () {
    test('joined owners & nominees up to 5 allowed, 6 rejected', () {
      final s = cedar();
      final base = <String, String>{
        'Name': 'Test Owner',
        'Flat': 'A101',
        'Start date': '2026-05-01',
        'Phone': '9876543210',
        'Email': 'owner@example.com',
        for (var i = 1; i <= 5; i++) 'Joined owner $i': 'Joined $i',
        for (var i = 1; i <= 5; i++) 'Nominee $i': 'Nominee $i',
      };
      s.apply(2026, Save(owner, base));
      final saved = s.list(owner).last;
      expect(ownerJoined(saved.fields), hasLength(5));
      expect(ownerNominees(saved.fields), hasLength(5));

      expect(
        () => s.apply(
          2026,
          Save(owner, {
            ...base,
            'Start date': '2026-06-01',
            'Joined owner 6': 'Too many',
          }),
        ),
        throwsStateError,
      );
      expect(
        () => s.apply(
          2026,
          Save(owner, {
            ...base,
            'Start date': '2026-06-01',
            'Nominee 6': 'Too many',
          }),
        ),
        throwsStateError,
      );
      expect(
        () => s.apply(
          2026,
          Save(owner, {...base, 'Start date': '2026-06-01', 'Email': 'bad'}),
        ),
        throwsStateError,
      );
      expect(
        () => s.apply(
          2026,
          Save(owner, {...base, 'Start date': '2026-06-01', 'Phone': '12'}),
        ),
        throwsStateError,
      );
    });

    test('WhatsApp message & URI normalize 10-digit numbers', () {
      final s = cedar();
      s.apply(
        2026,
        const Save(owner, {
          'Name': 'Meera Joshi',
          'Flat': 'A101',
          'Start date': '2026-05-01',
          'Phone': '98765-43210',
          'Email': 'meera@example.com',
          'Joined owner 1': 'Raj Joshi',
          'Nominee 1': 'Dev Joshi',
        }),
      );
      final entry = s.list(owner).last;
      final msg = whatsappOwnerMessage(s, entry);
      expect(msg, contains('Meera Joshi'));
      expect(msg, contains('Raj Joshi'));
      expect(msg, contains('Dev Joshi'));
      expect(msg, contains('meera@example.com'));
      final uri = whatsappUri(entry.fields['Phone']!, msg);
      expect(uri.host, 'wa.me');
      expect(uri.path, '/919876543210');
      expect(uri.queryParameters['text'], msg);
    });

    test('CSV export/import round-trip, aliases, and atomic rollback', () {
      final s = cedar();
      s.apply(
        2026,
        const Save(owner, {
          'Name': 'Joshi, Aarav',
          'Flat': 'A101',
          'Start date': '2026-05-01',
          'Phone': '9876543210',
          'Email': 'aarav@example.com',
          'Address': '101, Cedar Tower',
          'Joined owner 1': 'Priya Joshi',
          'Nominee 1': 'Riya Joshi',
        }),
      );
      final csv = exportOwnersCsv(s.list(owner));
      final parsed = parseOwnersCsv(csv);
      expect(parsed.last['Name'], 'Joshi, Aarav');
      expect(parsed.last['Address'], '101, Cedar Tower');
      expect(parsed.last['Joined owner 1'], 'Priya Joshi');
      expect(parsed.last['Nominee 1'], 'Riya Joshi');

      // Friendly aliases + semicolon-packed list
      final aliasCsv =
          'Owner Name,Flat No,Start Date,Phone No,Email ID,Joined Owners,Nominees\n'
          'Alias User,A102,2026-07-01,9988776655,alias@example.com,J1;J2,N1;N2;N3';
      final aliasParsed = parseOwnersCsv(aliasCsv);
      expect(aliasParsed.single['Name'], 'Alias User');
      expect(aliasParsed.single['Joined owner 2'], 'J2');
      expect(aliasParsed.single['Nominee 3'], 'N3');

      // Reject > 5 joined owners in CSV
      final tooManyCsv =
          'Name,Flat,Start date,Joined Owners\n'
          'Bad,A101,2026-07-01,A;B;C;D;E;F';
      expect(() => parseOwnersCsv(tooManyCsv), throwsStateError);

      // Atomic rollback on invalid row 2
      final before = jsonEncode(s);
      expect(
        () => s.apply(
          2026,
          const ImportOwners([
            {'Name': 'Good', 'Flat': 'A101', 'Start date': '2026-08-01'},
            {'Name': 'Bad', 'Flat': 'UNKNOWN', 'Start date': '2026-08-01'},
          ]),
        ),
        throwsStateError,
      );
      expect(jsonEncode(s), before);

      // Update existing owner atomically
      s.apply(
        2026,
        const ImportOwners([
          {
            'Name': 'Demo Aarav Joshi',
            'Flat': 'A101',
            'Start date': '2026-04-01',
            'Phone': '9123456789',
            'Joined owner 1': 'Updated Co-owner',
          },
        ], updateExisting: true),
      );
      final updated = s
          .list(owner)
          .firstWhere(
            (e) =>
                e.fields['Flat'] == 'A101' &&
                e.fields['Start date'] == '2026-04-01',
          );
      expect(updated.fields['Phone'], '9123456789');
      expect(updated.fields['Joined owner 1'], 'Updated Co-owner');
    });
  });

  group('Opening Accounts & Variable Charge Allocation', () {
    test('SetOpeningAccounts records principal, interest, advance accurately', () {
      final s = cedar();
      s.apply(
        2026,
        const SetOpeningAccounts([
          OpeningEntry('A101', 100000, 15000, 20000),
          OpeningEntry('A102', 0, 0, 50000),
          OpeningEntry('A201', 200000, 0, 200000),
        ]),
      );
      final a101 = s.openingFor(2026, 'A101');
      expect(a101.principal, 100000);
      expect(a101.interest, 15000);
      expect(a101.advance, 20000);
      expect(a101.net, 95000);
      expect(a101.posted, isTrue);

      final a102 = s.openingFor(2026, 'A102');
      expect(a102.advance, 50000);
      expect(a102.net, -50000);

      final a201 = s.openingFor(2026, 'A201');
      expect(a201.principal, 200000);
      expect(a201.advance, 200000);
      expect(a201.net, 0);

      expect(s.trial(2026)[debt], 45000);
      expect(
        s.trial(2026).values.fold<int>(0, (sum, v) => sum + v),
        0,
      );

      // Advance offsets future bill
      s.apply(2026, const Generate(4));
      final a102Bill = s.journal.firstWhere(
        (v) => v.type == 'Bill' && v.unit == 'A102',
      );
      expect(s.balance(a102Bill), 250000);

      // Atomic rollback on invalid item
      final s2 = cedar();
      final before = jsonEncode(s2);
      expect(
        () => s2.apply(
          2026,
          const SetOpeningAccounts([
            OpeningEntry('A101', 10000, 0, 0),
            OpeningEntry('A102', 0, 0, 0),
          ]),
        ),
        throwsStateError,
      );
      expect(jsonEncode(s2), before);
    });

    test('Variable charge allows rate 0 and bills manual override amount', () {
      final s = cedar();
      expect(
        () => s.apply(
          2026,
          const Save(charge, {'Name': 'BadFixed', 'Rate': '0', 'Basis': 'Fixed'}),
        ),
        throwsStateError,
      );
      s.apply(
        2026,
        const Save(charge, {'Name': 'Repair Fund', 'Rate': '0', 'Basis': 'Variable'}),
      );
      s.apply(
        2026,
        const SaveAllocations([
          AllocationInput({
            'Charge': 'Repair Fund',
            'Flat': 'A101',
            'Override rate': '750.00',
            'Reason': 'Manual variable entry',
          }),
          AllocationInput({
            'Charge': 'Repair Fund',
            'Flat': 'A102',
            'Override rate': '1250.00',
            'Reason': 'Manual variable entry',
          }),
        ]),
      );
      final preview = s.preview(2026, 4);
      expect(preview.firstWhere((b) => b.unit == 'A101').lines['Repair Fund'], -75000);
      expect(preview.firstWhere((b) => b.unit == 'A102').lines['Repair Fund'], -125000);
      expect(
        preview.firstWhere((b) => b.unit == 'A201').lines.containsKey('Repair Fund'),
        isFalse,
      );
      expect(preview.firstWhere((b) => b.unit == 'A101').amount, 375000);
    });
  });

  group('Widget tests for new tabbed views', () {
    testWidgets('OwnerProfilesPage tabs, WhatsApp dialog, and max 5 cap', (t) async {
      screen(t, 1440);
      final db = _Sandbox();
      final w = Workspace(db)
        ..societies = [db.society]
        ..select(db.society);
      await t.pumpWidget(Desk(w));
      await t.pumpAndSettle();
      open(t.element(find.byType(Dashboard)), owner);
      await t.pumpAndSettle();

      expect(find.text('Profiles'), findsOneWidget);
      expect(find.text('Import / Export'), findsOneWidget);

      // Open WhatsApp share dialog
      await t.tap(find.byTooltip('Share on WhatsApp').first);
      await t.pumpAndSettle();
      expect(find.text('Share on WhatsApp'), findsOneWidget);
      expect(find.text('Open WhatsApp'), findsOneWidget);
      await t.tap(find.text('Close'));
      await t.pumpAndSettle();

      // Open Add Owner and test max 5 joined owners
      await t.tap(find.text('Add Owner'));
      await t.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        await t.ensureVisible(find.text('Add Joined owner'));
        await t.tap(find.text('Add Joined owner'));
        await t.pumpAndSettle();
      }
      expect(find.text('Joined Owners (5/5)'), findsOneWidget);
      expect(find.text('Max 5 reached'), findsOneWidget);
    });

    testWidgets('OpeningAccountsPage posts principal/interest/advance', (t) async {
      screen(t, 1440);
      final db = _Sandbox();
      final w = Workspace(db)
        ..societies = [db.society]
        ..select(db.society);
      await t.pumpWidget(Desk(w));
      await t.pumpAndSettle();
      open(t.element(find.byType(Dashboard)), 'Opening Balance- Member');
      await t.pumpAndSettle();

      expect(find.text('All Flats'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Posted'), findsOneWidget);

      await t.enterText(find.widgetWithText(TextField, 'Principal (₹)').first, '1000');
      await t.enterText(find.widgetWithText(TextField, 'Interest (₹)').first, '150');
      await t.enterText(find.widgetWithText(TextField, 'Advance (₹)').first, '200');
      await t.pumpAndSettle();

      await t.tap(find.text('Post').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Confirm'));
      await t.pumpAndSettle();

      final sum = db.society.openingFor(2026, 'A101');
      expect(sum.principal, 100000);
      expect(sum.interest, 15000);
      expect(sum.advance, 20000);
      expect(sum.net, 95000);
    });

    testWidgets('OpeningAccountsPage Add Entry works even when bills exist', (
      t,
    ) async {
      screen(t, 1440);
      final s = cedar()..apply(2026, const Generate(4));
      final db = _Sandbox(s);
      final w = Workspace(db)
        ..societies = [s]
        ..select(s);
      await t.pumpWidget(Desk(w));
      await t.pumpAndSettle();
      open(t.element(find.byType(Dashboard)), 'Opening Balance- Member');
      await t.pumpAndSettle();

      await t.tap(find.text('Add Entry').first);
      await t.pumpAndSettle();
      expect(find.text('Add Opening Account Entry'), findsOneWidget);

      await t.enterText(
        find.widgetWithText(TextField, 'Principal Amount (₹)'),
        '2000',
      );
      await t.enterText(
        find.widgetWithText(TextField, 'Interest Amount (₹)'),
        '250',
      );
      await t.enterText(
        find.widgetWithText(TextField, 'Advance Amount (₹)'),
        '500',
      );
      await t.tap(find.text('Save Entry'));
      await t.pumpAndSettle();

      final sum = s.openingFor(2026, 'A101');
      expect(sum.principal, 200000);
      expect(sum.interest, 25000);
      expect(sum.advance, 50000);
      expect(sum.net, 175000);
      expect(sum.posted, isTrue);
    });

    testWidgets('AllocateChargesPage matrix auto-fills Fixed, asks Variable, sets remaining', (t) async {
      screen(t, 1440);
      final s = cedar();
      s.apply(
        2026,
        const Save(charge, {
          'Name': 'Repair Fund',
          'Rate': '0',
          'Basis': 'Variable',
        }),
      );
      final db = _Sandbox(s);
      final w = Workspace(db)
        ..societies = [s]
        ..select(s);
      await t.pumpWidget(Desk(w));
      await t.pumpAndSettle();
      open(t.element(find.byType(Dashboard)), allocation);
      await t.pumpAndSettle();

      expect(find.text('Matrix'), findsOneWidget);
      expect(find.text('Preview & Set Remaining'), findsOneWidget);
      expect(find.text('Preview & Set Remaining (4)'), findsOneWidget);

      // Go to Preview & Set Remaining tab
      await t.tap(find.text('Preview & Set Remaining'));
      await t.pumpAndSettle();
      expect(find.text('Set Remaining (4)'), findsOneWidget);

      await t.enterText(
        find.widgetWithText(TextField, 'Amount for remaining (₹)'),
        '400',
      );
      await t.tap(find.text('Set remaining'));
      await t.pumpAndSettle();
      expect(find.text('Remaining unset: 0'), findsOneWidget);

      await t.ensureVisible(find.text('Confirm & Save Allocations (4)'));
      await t.tap(find.text('Confirm & Save Allocations (4)'));
      await t.pumpAndSettle();
      await t.tap(find.text('Confirm'));
      await t.pumpAndSettle();

      final saved = s
          .list(allocation)
          .where((e) => e.fields['Charge'] == 'Repair Fund')
          .toList();
      expect(saved, hasLength(4));
      expect(
        saved.every((e) => e.fields['Override rate'] == '400.00'),
        isTrue,
      );
    });

    testWidgets('MaintenanceBillPreview and Bill PDF match reference layout', (
      t,
    ) async {
      screen(t, 1440);
      final s = cedar();
      s.apply(
        2026,
        const Save('Bank Accounts', {
          'Name': 'Sample Bank',
          'Branch': 'Borivali West',
          'Notes': 'IFSC: SAMP0001234',
        }),
      );
      final a101Owner = s
          .list(owner)
          .firstWhere((e) => e.fields['Flat'] == 'A101');
      s.apply(
        2026,
        Save(owner, {
          ...a101Owner.fields,
          'Joined owner 1': 'Co Owner Name',
        }, a101Owner.id),
      );
      s.apply(2026, const SetOpeningAccounts([OpeningEntry('A101', 0, 0, 26400)]));
      s.apply(2026, const Generate(4));
      final bill = s.journal.firstWhere(
        (v) => v.type == 'Bill' && v.unit == 'A101',
      );
      final pdfBytes = await registerPdf(
        s,
        2026,
        'Bill Register',
        [bill],
        null,
      ).save();
      expect(ascii.decode(pdfBytes.take(4).toList()), '%PDF');

      final db = _Sandbox(s);
      final w = Workspace(db)
        ..societies = [s]
        ..select(s);
      await t.pumpWidget(Desk(w));
      await t.pumpAndSettle();
      go(t.element(find.byType(Dashboard)), Document(bill));
      await t.pumpAndSettle();

      expect(find.text('Maintenance Bill Cum Receipt'), findsOneWidget);
      expect(find.text('Summary of Charge'), findsOneWidget);
      expect(find.text('Charges Name'), findsOneWidget);
      expect(find.text('Net Payable'), findsOneWidget);
      expect(find.text('RECEIPT - RECEIVED WITH THANKS'), findsOneWidget);
      expect(find.textContaining('Co Owner Name'), findsOneWidget);
      expect(find.textContaining('Sample Bank'), findsOneWidget);
      expect(find.text('2,736'), findsOneWidget);
      expect(find.text('-264'), findsOneWidget);
    });

    testWidgets('No RenderFlex overflow or TextStyle lerp error at 929x772', (
      t,
    ) async {
      t.view.physicalSize = const Size(929, 772);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final s = cedar()..apply(2026, const Generate(4));
      final bill = s.journal.firstWhere((v) => v.type == 'Bill');
      final db = _Sandbox(s);
      final w = Workspace(db)..societies = [s];
      await t.pumpWidget(Desk(w));
      await t.pumpAndSettle();
      await t.tap(find.text(s.name));
      await t.pumpAndSettle();
      for (final route in [
        owner,
        'Opening Balance- Member',
        charge,
        allocation,
        'Bill Register',
      ]) {
        open(t.element(find.byType(Dashboard)), route);
        await t.pumpAndSettle();
        await t.pageBack();
        await t.pumpAndSettle();
      }
      go(t.element(find.byType(Dashboard)), Document(bill));
      await t.pumpAndSettle();
      expect(find.text('Maintenance Bill Cum Receipt'), findsOneWidget);
    });
  });
}
