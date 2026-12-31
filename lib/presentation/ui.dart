import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../application/workspace.dart';
import '../domain/society.dart';
import '../domain/operations.dart';
part 'records.dart';
part 'finance.dart';
part 'directory.dart';
part 'dashboard.dart';
part 'registers.dart';

const navy = Color(0xff142c46),
    blue = Color(0xff245fe5),
    green = Color(0xff087b68),
    muted = Color(0xff576a80);
const gap = SizedBox(height: 14);
const bold = TextStyle(fontWeight: FontWeight.w700, color: navy);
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
  Widget build(BuildContext context) => Scope(
    workspace,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Society Desk',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: blue)
            .copyWith(primary: blue, surface: Colors.white, onSurface: navy),
        scaffoldBackgroundColor: const Color(0xfff2f4f5),
        appBarTheme: const AppBarTheme(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          centerTitle: false,
          titleTextStyle: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xffdce4ef)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xffdce4ef)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(80, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: Color(0xffe4eaf2),
          space: 1,
        ),
      ),
      home: const Directory(),
    ),
  );
}

Widget box(Widget child, {Color color = Colors.white}) => Container(
  margin: const EdgeInsets.only(bottom: 10),
  clipBehavior: Clip.antiAlias,
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: const Color(0xffdfe7f1)),
  ),
  child: Material(color: color, child: child),
);
Widget badge(IconData icon, [Color color = blue]) => Container(
  padding: const EdgeInsets.all(11),
  decoration: BoxDecoration(
    color: color.withAlpha(23),
    borderRadius: BorderRadius.circular(13),
  ),
  child: Icon(icon, color: color),
);
Widget heading(String title) => Padding(
  padding: const EdgeInsets.only(top: 10, bottom: 12),
  child: Text(title, style: bold.copyWith(fontSize: 17)),
);
Widget search(String label, ValueChanged<String> onChanged) => TextField(
  onChanged: onChanged,
  decoration: InputDecoration(
    prefixIcon: const Icon(Icons.search),
    hintText: label,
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
Widget frame(BuildContext c, String title, Widget content, {Widget? action}) {
  final w = model(c);
  return Scaffold(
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
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
        ],
      ),
    ),
    body: SafeArea(child: content),
    floatingActionButton: action,
  );
}

void open(BuildContext c, String label) {
  if (label == 'Opening Balance- Member' || transfers.contains(label)) {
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
