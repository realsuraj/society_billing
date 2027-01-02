import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../application/workspace.dart';
import '../data/platform_actions.dart';
import '../domain/csv.dart';
import '../domain/society.dart';
import '../domain/operations.dart';
part 'records.dart';
part 'finance.dart';
part 'directory.dart';
part 'dashboard.dart';
part 'registers.dart';
part 'owners.dart';
part 'opening.dart';
part 'allocations.dart';
part 'bill_template.dart';

const navy = Color(0xff1c362d),
    blue = Color(0xff1d6f52),
    green = Color(0xff1d6f52),
    muted = Color(0xff5f726b),
    softMint = Color(0xffe7f3ed),
    tableHeader = Color(0xffeff6f3),
    hairline = Color(0xffe0eae5),
    canvasTop = Color(0xfff1f7f4),
    canvasBottom = Color(0xffe3f0ea);
const gap = SizedBox(height: 14);
const bold = TextStyle(fontWeight: FontWeight.w600, color: Color(0xff1b2b25));
String fy(int y) => 'FY $y–${(y + 1) % 100}';
String money(int n) =>
    '₹${n < 0 ? '-' : ''}${NumberFormat.decimalPattern('en_IN').format(n.abs() ~/ 100)}${n % 100 == 0 ? '' : '.${(n.abs() % 100).toString().padLeft(2, '0')}'}';

class Scope extends InheritedNotifier<Workspace> {
  const Scope(Workspace model, {super.key, required super.child})
    : super(notifier: model);
}

Workspace model(BuildContext c) =>
    c.dependOnInheritedWidgetOfExactType<Scope>()!.notifier!;

class Desk extends StatelessWidget {
  final Workspace workspace;
  const Desk(this.workspace, {super.key});
  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: navy).copyWith(
      primary: navy,
      secondary: blue,
      surface: Colors.white,
      onSurface: const Color(0xff1b2b25),
    );
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    return Scope(
      workspace,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Society Desk',
        theme: base.copyWith(
          scaffoldBackgroundColor: canvasTop,
          appBarTheme: AppBarTheme(
            backgroundColor: const Color(0xfff4f9f7),
            foregroundColor: const Color(0xff1b2b25),
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: false,
            iconTheme: const IconThemeData(color: Color(0xff344a42)),
            titleTextStyle: base.textTheme.titleLarge?.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: const Color(0xff1b2b25),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: const Color(0xfffafcfb),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: hairline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: hairline),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: blue, width: 1.4),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: navy,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size(80, 42),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: base.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xff233a32),
              backgroundColor: Colors.white,
              minimumSize: const Size(64, 42),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              side: const BorderSide(color: hairline),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: base.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          floatingActionButtonTheme: FloatingActionButtonThemeData(
            backgroundColor: navy,
            foregroundColor: Colors.white,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          chipTheme: ChipThemeData(
            backgroundColor: Colors.white,
            selectedColor: softMint,
            side: const BorderSide(color: hairline),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          dividerTheme: const DividerThemeData(
            color: hairline,
            space: 1,
            thickness: 1,
          ),
        ),
        home: const Directory(),
      ),
    );
  }
}

Widget mintCanvas(Widget child) => DecoratedBox(
  decoration: const BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [canvasTop, Color(0xffedf6f2), canvasBottom],
    ),
  ),
  child: child,
);

Widget tablePagination({
  required int total,
  required int page,
  required int limit,
  required ValueChanged<int> onPage,
  required ValueChanged<int> onLimit,
}) {
  final start = total == 0 ? 0 : page * limit + 1;
  final end = (page * limit + limit).clamp(0, total);
  final maxPage = total == 0 ? 0 : (total - 1) ~/ limit;
  Widget navButton(IconData icon, VoidCallback? onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: hairline),
      ),
      child: Icon(
        icon,
        size: 18,
        color: onTap == null ? const Color(0xffb5c3bc) : navy,
      ),
    ),
  );
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: [
        Text(
          'Showing $start to $end of $total entries',
          style: const TextStyle(color: muted, fontSize: 13),
        ),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            const Text('Show', style: TextStyle(color: muted, fontSize: 13)),
            Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: hairline),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: limit,
                  isDense: true,
                  items: [
                    for (final n in [10, 20, 50])
                      DropdownMenuItem(value: n, child: Text('$n')),
                  ],
                  onChanged: (v) {
                    if (v != null) onLimit(v);
                  },
                ),
              ),
            ),
            const Text('entries', style: TextStyle(color: muted, fontSize: 13)),
            const SizedBox(width: 4),
            navButton(Icons.chevron_left, page > 0 ? () => onPage(page - 1) : null),
            Container(
              height: 34,
              constraints: const BoxConstraints(minWidth: 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: navy,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${page + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            navButton(
              Icons.chevron_right,
              page < maxPage ? () => onPage(page + 1) : null,
            ),
          ],
        ),
      ],
    ),
  );
}

Widget box(Widget child, {Color color = Colors.white}) => Container(
  margin: const EdgeInsets.only(bottom: 10),
  clipBehavior: Clip.antiAlias,
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: hairline),
    boxShadow: const [
      BoxShadow(
        color: Color(0x0d1c362d),
        blurRadius: 10,
        offset: Offset(0, 3),
      ),
    ],
  ),
  child: Material(color: color, child: child),
);
Widget badge(IconData icon, [Color color = blue]) => Container(
  padding: const EdgeInsets.all(9),
  decoration: BoxDecoration(
    color: color.withAlpha(22),
    borderRadius: BorderRadius.circular(10),
  ),
  child: Icon(icon, color: color, size: 20),
);
Widget heading(String title) => Padding(
  padding: const EdgeInsets.only(top: 10, bottom: 12),
  child: Text(title, style: bold.copyWith(fontSize: 17)),
);
Widget search(String label, ValueChanged<String> onChanged) => SizedBox(
  height: 42,
  child: TextField(
    onChanged: onChanged,
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search, size: 19, color: muted),
      hintText: label,
      hintStyle: const TextStyle(color: muted, fontSize: 13.5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
    ),
  ),
);
Widget body(List<Widget> children) => Align(
  alignment: Alignment.topCenter,
  child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 840),
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 100),
      children: children,
    ),
  ),
);
void go(BuildContext c, Widget page) =>
    Navigator.push(c, MaterialPageRoute(builder: (_) => page));
void message(BuildContext c, Object e) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(
      content: Text(
        e is StateError
            ? e.message
            : e is FormatException
            ? e.message
            : e is String
            ? e
            : 'Save failed (${e.runtimeType}). Check the fields and retry.',
      ),
    ),
  );
Widget frame(
  BuildContext c,
  String title,
  Widget content, {
  Widget? action,
  PreferredSizeWidget? bottom,
  List<Widget>? actions,
}) {
  final w = model(c);
  return Scaffold(
    backgroundColor: Colors.transparent,
    appBar: AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (w.selected != null)
            Text(
              '${w.current.name}  •  ${fy(w.year)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: muted,
                fontSize: 12,
                fontWeight: FontWeight.normal,
              ),
            ),
        ],
      ),
      shape: const Border(bottom: BorderSide(color: hairline)),
      actions: actions,
      bottom: bottom,
    ),
    body: mintCanvas(SafeArea(child: content)),
    floatingActionButton: action,
  );
}

void open(BuildContext c, String label) {
  if (label == owner) {
    go(c, const OwnerProfilesPage());
    return;
  }
  if (label == 'Opening Balance- Member') {
    go(c, const OpeningAccountsPage());
    return;
  }
  if (label == charge) {
    go(c, const ChargeListPage());
    return;
  }
  if (label == allocation) {
    go(c, const AllocateChargesPage());
    return;
  }
  if (transfers.contains(label)) {
    go(c, Editor(label));
    return;
  }
  if (schemas.containsKey(label)) {
    if (label == policy || label == 'Society Profile') {
      go(c, Editor(label, existing: model(c).current.list(label).firstOrNull));
    } else {
      go(c, Records(label));
    }
  } else if (label == 'Generate Bills') {
    go(c, const Billing());
  } else {
    go(c, Report(label));
  }
}
