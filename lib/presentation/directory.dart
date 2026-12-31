part of 'ui.dart';

const side = Color(0xff1a233a),
    accent = Color(0xff5489f6),
    ink = Color(0xff465e78);
final menuItems = <String, (IconData, List<String>)>{
  'Society': (
    Icons.maps_home_work,
    [
      'Society List',
      'Society Profile',
      'Buildings',
      'Wings & Blocks',
      flat,
      owner,
    ],
  ),
  'Banking': (Icons.account_balance, ['Bank Accounts']),
  'Billing': (
    Icons.note_add,
    [
      'Opening Balance- Member',
      charge,
      allocation,
      'Bill Generation',
      'Bill Reminder',
    ],
  ),
  'Sales': (
    Icons.request_quote,
    ['Sales', 'Customers', 'Customer receipt', 'Sales credit'],
  ),
  'Purchase': (Icons.shopping_bag, ['Purchase', 'Vendors', 'Vendor payment']),
  'Accounting': (
    Icons.account_balance_wallet,
    [
      'Receipts',
      'Payments',
      'Journal',
      'Contra',
      'Debit Note',
      'Credit Note',
      'Bank Reco',
      'Groups',
      'Ledgers',
      'Year End Closing',
    ],
  ),
  'Management': (
    Icons.hourglass_bottom,
    [
      'Membership',
      'Share',
      'Nomination',
      'Parking',
      'Tenant',
      'Loan & Lien',
      'Caretaker/POA',
    ],
  ),
  'Administration': (Icons.admin_panel_settings, ['Managing Committee']),
  'Reports': (
    Icons.assessment,
    [
      'Trial Balance',
      'Income & Expenditure',
      'Balance Sheet',
      'Opening balances',
      'Receipts & Payments',
      'Notes Register',
      'Member Outstanding',
      'General Ledger',
      'Member Ledger',
      'Bank & Cash',
      'Bill Register',
      'Charge Item Register',
      ...managementReports.keys,
      'Receipt Register',
      'Payment Register',
      'Sales Register',
      'Purchase Register',
      'Voucher Register',
    ],
  ),
  'Download Center': (Icons.download, ['Download Center']),
  'Settings': (
    Icons.settings,
    [
      'Financial Years',
      policy,
      'Membership Category',
      'Committee Posts',
      'Meetings',
      'Home',
    ],
  ),
  "User's Control": (
    Icons.supervised_user_circle,
    ['Users Detail', 'Staff Users'],
  ),
  'BroadCast': (Icons.campaign, ['Broadcast Drafts']),
};
const destinations = {
  'Wings & Blocks': 'Wings',
  'Bill Generation': 'Generate Bills',
  'Sales': 'Sale',
  'Purchase': 'Purchase entry',
  'Receipts': 'Record Receipt',
  'Payments': 'Payment',
  'Share': 'Share Management',
  'Caretaker/POA': 'Caretaker / POA',
  'Users Detail': 'Local Users',
};
Widget panel(Widget child) => Material(
  color: Colors.white,
  clipBehavior: Clip.antiAlias,
  shadowColor: const Color(0x44344860),
  elevation: 7,
  borderRadius: BorderRadius.circular(6),
  child: child,
);

class Directory extends StatefulWidget {
  const Directory({super.key});
  @override
  State<Directory> createState() => _DirectoryState();
}

class _DirectoryState extends State<Directory> {
  final shell = GlobalKey<ScaffoldState>();
  final pages = GlobalKey<NavigatorState>();
  String query = '', section = 'Dashboard';
  final filter = TextEditingController();
  @override
  void dispose() {
    filter.dispose();
    super.dispose();
  }

  String? expanded;
  void showPage(String label) {
    final navigator = pages.currentState;
    if (navigator == null) {
      open(context, label);
      return;
    }
    navigator.popUntil((route) => route.isFirst);
    if (label != 'Dashboard') {
      open(navigator.overlay!.context, destinations[label] ?? label);
    }
  }

  int limit = 10, page = 0;
  void reset() {
    model(context).select(null);
    setState(() {
      filter.clear();
      query = '';
      section = 'Dashboard';
      expanded = null;
      page = 0;
    });
  }

  Widget sidebar(bool mobile) {
    final w = model(context);
    final active = w.selected != null;
    void navigate(String name) {
      if (mobile) shell.currentState?.closeDrawer();
      if (name == 'Society List') {
        reset();
        return;
      }
      setState(() => section = name);
      if (active) showPage(name);
    }

    const pale = Color(0xffabbcd7);
    final style = Theme.of(context);
    return Material(
      color: side,
      child: Theme(
        data: style.copyWith(
          dividerColor: Colors.transparent,
          listTileTheme: const ListTileThemeData(
            iconColor: pale,
            textColor: pale,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(6)),
            ),
          ),
        ),
        child: SafeArea(
          child: ListView(
            key: ValueKey(w.selected?.id),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: [
              const SizedBox(height: 16),
              const Row(
                children: [
                  SizedBox(width: 8),
                  Icon(Icons.apartment_rounded, color: accent, size: 32),
                  SizedBox(width: 9),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Society Desk',
                        style: TextStyle(
                          color: accent,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              ListTile(
                leading: const Icon(Icons.dashboard),
                title: const Text('Dashboard'),
                selected: active && section == 'Dashboard',
                selectedTileColor: const Color(0xff233455),
                selectedColor: accent,
                onTap: () => navigate('Dashboard'),
              ),
              for (final e in menuItems.entries.where(
                (e) => active || e.key == 'Society',
              ))
                if (e.value.$2.length == 1 && e.key != 'Administration')
                  ListTile(
                    leading: Icon(e.value.$1),
                    title: Text(e.key),
                    onTap: () => navigate(e.value.$2.single),
                  )
                else
                  ExpansionTile(
                    leading: Icon(e.value.$1),
                    title: Text(e.key),
                    key: ValueKey((e.key, expanded == e.key)),
                    initiallyExpanded: !active || expanded == e.key,
                    onExpansionChanged: (value) {
                      if (active) {
                        setState(() => expanded = value ? e.key : null);
                      }
                    },
                    collapsedIconColor: pale,
                    collapsedTextColor: pale,
                    textColor: accent,
                    iconColor: accent,
                    backgroundColor: Colors.white.withAlpha(14),
                    children: [
                      for (final name in active ? e.value.$2 : ['Society List'])
                        ListTile(
                          leading: const Icon(Icons.arrow_forward, size: 18),
                          title: Text(
                            name == 'Home' ? 'Setup checklist' : name,
                          ),
                          selected: !active || section == name,
                          selectedColor: accent,
                          selectedTileColor: Colors.white10,
                          onTap: () => navigate(name),
                        ),
                    ],
                  ),
              gap,
            ],
          ),
        ),
      ),
    );
  }

  Widget header(bool mobile) {
    final w = model(context);
    final active = w.selected;
    return Material(
      elevation: 6,
      shadowColor: Colors.black26,
      color: const Color(0xfff5f7f9),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: mobile ? 4 : 24,
            vertical: 10,
          ),
          child: Row(
            children: [
              if (mobile)
                IconButton(
                  tooltip: 'Menu',
                  onPressed: () => shell.currentState?.openDrawer(),
                  icon: const Icon(Icons.menu),
                ),
              if (active != null) ...[
                Expanded(
                  child: Text(
                    active.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                PopupMenuButton<int>(
                  tooltip: 'Financial year',
                  onSelected: (year) {
                    showPage('Dashboard');
                    w.select(active, year);
                  },
                  itemBuilder: (_) => [
                    for (final year in active.years)
                      PopupMenuItem(value: year, child: Text(fy(year))),
                  ],
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.redAccent),
                    ),
                    child: Text(
                      mobile ? fy(w.year) : '${w.year} - ${w.year + 1}',
                      style: const TextStyle(
                        color: Color(0xffc53545),
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (!mobile || active == null)
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  onPressed: active == null
                      ? () {
                          if (mobile) {
                            shell.currentState?.openDrawer();
                          } else {
                            setState(() {
                              filter.clear();
                              query = '';
                              page = 0;
                            });
                          }
                        }
                      : reset,
                  child: const Text('SELECT SOCIETY'),
                )
              else
                IconButton(
                  onPressed: reset,
                  tooltip: 'Select society',
                  icon: const Icon(Icons.swap_horiz),
                ),
              if (active == null) const Spacer(),
              if (!mobile && active != null) ...[
                IconButton(
                  tooltip: 'Notifications',
                  onPressed: () => showPage('Member Outstanding'),
                  icon: const Icon(Icons.notifications_none),
                ),
                IconButton(
                  tooltip: 'Settings',
                  onPressed: () => showPage(policy),
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
              if (!mobile)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('Local admin', style: TextStyle(color: ink)),
                ),
              if (!mobile || active == null)
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: Color(0xffdfeaff),
                  child: Icon(Icons.person, color: blue),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget directory(bool mobile) {
    final w = model(context);
    final results = w.societies
        .where(
          (s) => '${s.name} ${s.entries.first.fields['City']}'
              .toLowerCase()
              .contains(query.toLowerCase()),
        )
        .toList();
    void choose(Society s, [String? destination]) {
      w.select(s);
      if (destination != null) open(context, destination);
    }

    Widget controls(Society s, int i) => switch (i) {
      0 => IconButton.filled(
        style: IconButton.styleFrom(backgroundColor: const Color(0xff20be87)),
        tooltip: 'Edit society',
        onPressed: () => choose(s, 'Society Profile'),
        icon: const Icon(Icons.edit, size: 20),
      ),
      1 => IconButton.filledTonal(
        tooltip: 'Select society',
        onPressed: () => choose(s),
        icon: const Icon(Icons.arrow_circle_right_outlined, color: blue),
      ),
      2 => TextButton(
        onPressed: () => choose(s, 'Joined Flat'),
        child: const Text('Joined Flat'),
      ),
      _ => IconButton(
        tooltip: 'Settings',
        onPressed: () => choose(s, policy),
        icon: const Icon(Icons.settings_outlined, color: blue),
      ),
    };
    final visible = results.skip(page * limit).take(limit);
    return ListView(
      padding: EdgeInsets.all(mobile ? 16 : 30),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              mobile ? 'Society List' : 'Society',
              style: bold.copyWith(fontSize: 22, color: ink),
            ),
            if (!mobile)
              const Text(
                '   |   ⌂    ›    Society List',
                style: TextStyle(color: blue),
              ),
            TextButton.icon(
              onPressed: () => go(context, const Editor('Add Society')),
              icon: const Icon(Icons.add),
              label: const Text('Add Society'),
            ),
          ],
        ),
        gap,
        panel(
          Padding(
            padding: EdgeInsets.all(mobile ? 12 : 22),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: filter,
                        decoration: const InputDecoration(hintText: 'Search'),
                        onChanged: (v) {
                          if (mobile || v.isEmpty) {
                            setState(() {
                              query = v;
                              page = 0;
                            });
                          }
                        },
                        onSubmitted: (v) => setState(() {
                          query = v;
                          page = 0;
                        }),
                      ),
                    ),
                    if (!mobile) ...[
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        onPressed: () => setState(() {
                          query = filter.text;
                          page = 0;
                        }),
                        child: const Text('Go'),
                      ),
                      const SizedBox(width: 20),
                      const Text('Show Per Page   '),
                      DropdownButton<int>(
                        value: limit,
                        items: [
                          for (final n in [10, 25, 50])
                            DropdownMenuItem(value: n, child: Text('$n')),
                        ],
                        onChanged: (n) => setState(() {
                          limit = n!;
                          page = 0;
                        }),
                      ),
                    ],
                  ],
                ),
                gap,
                if (mobile)
                  for (final s in visible) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: badge(Icons.apartment),
                      title: Text(s.name, style: bold),
                      subtitle: Text(s.entries.first.fields['City']!),
                      onTap: () => choose(s),
                    ),
                    Wrap(
                      spacing: 6,
                      children: [for (int i = 0; i < 4; i++) controls(s, i)],
                    ),
                    gap,
                    const Divider(),
                  ]
                else
                  Table(
                    columnWidths: const {
                      0: FixedColumnWidth(48),
                      2: FractionColumnWidth(.13),
                      3: FractionColumnWidth(.31),
                      4: FractionColumnWidth(.15),
                    },
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    border: TableBorder.all(color: const Color(0xffe4e9ef)),
                    children: [
                      TableRow(
                        decoration: const BoxDecoration(
                          color: Color(0xff405772),
                        ),
                        children: [
                          for (final label in [
                            '#',
                            'SOCIETY',
                            'EDIT',
                            'SELECT',
                            'SETTING',
                          ])
                            Padding(
                              padding: const EdgeInsets.all(10),
                              child: Text(
                                label,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      for (final (index, s) in visible.indexed)
                        TableRow(
                          children: [
                            Center(child: Text('${page * limit + index + 1}')),
                            InkWell(
                              onTap: () => choose(s),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 24,
                                ),
                                child: Text(
                                  s.name,
                                  style: const TextStyle(
                                    color: ink,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ),
                            Center(child: controls(s, 0)),
                            Wrap(
                              alignment: WrapAlignment.center,
                              children: [controls(s, 1), controls(s, 2)],
                            ),
                            Center(child: controls(s, 3)),
                          ],
                        ),
                    ],
                  ),
                if (results.isEmpty) const Text('No societies found'),
                if (results.length > limit)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        onPressed: page > 0
                            ? () => setState(() => page--)
                            : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text('${page + 1}'),
                      IconButton(
                        onPressed: (page + 1) * limit < results.length
                            ? () => setState(() => page++)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final mobile = MediaQuery.sizeOf(context).width < 960;
    final active = model(context).selected != null;
    return PopScope(
      canPop: !active,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && shell.currentState?.isDrawerOpen != true) {
          if (pages.currentState?.canPop() ?? false) {
            pages.currentState!.pop();
          } else {
            reset();
          }
        }
      },
      child: Scaffold(
        key: shell,
        drawer: mobile
            ? Drawer(backgroundColor: side, child: sidebar(true))
            : null,
        body: Row(
          children: [
            if (!mobile)
              SizedBox(
                width:
                    MediaQuery.sizeOf(context).width.clamp(1350, 1900) * 0.17,
                child: sidebar(false),
              ),
            Expanded(
              child: Column(
                children: [
                  header(mobile),
                  Expanded(
                    child: SafeArea(
                      top: false,
                      child: active
                          ? Navigator(
                              key: pages,
                              onGenerateRoute: (_) => MaterialPageRoute(
                                builder: (_) => const Dashboard(),
                              ),
                            )
                          : directory(mobile),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
