part of 'ui.dart';

const side = Color(0xffffffff),
    accent = Color(0xff1d6f52),
    ink = Color(0xff1b2b25);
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
Widget panel(Widget child) => Container(
  clipBehavior: Clip.antiAlias,
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: hairline),
    boxShadow: const [
      BoxShadow(
        color: Color(0x0f1c362d),
        blurRadius: 14,
        offset: Offset(0, 4),
      ),
    ],
  ),
  child: Material(color: Colors.white, child: child),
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

    const itemText = Color(0xff384b44);
    final style = Theme.of(context);
    return Container(
      margin: mobile ? EdgeInsets.zero : const EdgeInsets.fromLTRB(12, 12, 0, 12),
      decoration: BoxDecoration(
        color: side,
        borderRadius: mobile ? BorderRadius.zero : BorderRadius.circular(18),
        border: mobile ? null : Border.all(color: hairline),
        boxShadow: mobile
            ? null
            : const [
                BoxShadow(
                  color: Color(0x101c362d),
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: side,
        child: Theme(
          data: style.copyWith(
            dividerColor: Colors.transparent,
            listTileTheme: const ListTileThemeData(
              dense: true,
              iconColor: Color(0xff5b7068),
              textColor: itemText,
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 0),
              minLeadingWidth: 22,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(10)),
              ),
            ),
          ),
          child: SafeArea(
            child: ListView(
              key: ValueKey(w.selected?.id),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 4, 12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Society Desk',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xfff4f8f6),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: hairline),
                        ),
                        child: const Icon(
                          Icons.apartment_rounded,
                          color: accent,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                if (active) ...[
                  const Padding(
                    padding: EdgeInsets.only(left: 6, bottom: 4),
                    child: Text(
                      'Society',
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xfff9fcfa),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: hairline),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.grid_view_rounded,
                          size: 16,
                          color: accent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            w.current.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                ListTile(
                  leading: const Icon(Icons.grid_view_rounded, size: 19),
                  title: const Text('Dashboard'),
                  selected: active && section == 'Dashboard',
                  selectedTileColor: softMint,
                  selectedColor: navy,
                  onTap: () => navigate('Dashboard'),
                ),
                const SizedBox(height: 6),
                for (final e in menuItems.entries.where(
                  (e) => active || e.key == 'Society',
                ))
                  if (e.value.$2.length == 1 && e.key != 'Administration')
                    ListTile(
                      leading: Icon(e.value.$1, size: 19),
                      title: Text(e.key),
                      onTap: () => navigate(e.value.$2.single),
                    )
                  else
                    ExpansionTile(
                      leading: Icon(e.value.$1, size: 19),
                      title: Text(
                        e.key,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      key: ValueKey((e.key, expanded == e.key)),
                      initiallyExpanded: !active || expanded == e.key,
                      onExpansionChanged: (value) {
                        if (active) {
                          setState(() => expanded = value ? e.key : null);
                        }
                      },
                      collapsedIconColor: const Color(0xff5b7068),
                      collapsedTextColor: itemText,
                      textColor: navy,
                      iconColor: accent,
                      childrenPadding: const EdgeInsets.only(left: 10),
                      children: [
                        for (final name in active ? e.value.$2 : ['Society List'])
                          ListTile(
                            leading: const Icon(Icons.arrow_forward, size: 15),
                            title: Text(
                              name == 'Home' ? 'Setup checklist' : name,
                              style: const TextStyle(fontSize: 13),
                            ),
                            selected: !active || section == name,
                            selectedColor: navy,
                            selectedTileColor: softMint,
                            onTap: () => navigate(name),
                          ),
                      ],
                    ),
                gap,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget header(bool mobile) {
    final w = model(context);
    final active = w.selected;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xfff4f9f7),
        border: Border(bottom: BorderSide(color: hairline)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: mobile ? 8 : 24,
            vertical: 10,
          ),
          child: Row(
            children: [
              if (mobile)
                IconButton(
                  tooltip: 'Menu',
                  onPressed: () => shell.currentState?.openDrawer(),
                  icon: const Icon(Icons.menu, color: ink),
                ),
              if (active != null) ...[
                Expanded(
                  child: Text(
                    active.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: hairline),
                    ),
                    child: Text(
                      mobile ? fy(w.year) : '${w.year} - ${w.year + 1}',
                      style: const TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (!mobile || active == null)
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: navy,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(80, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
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
                  child: const Text(
                    'SELECT SOCIETY',
                    style: TextStyle(fontSize: 12.5),
                  ),
                )
              else
                IconButton(
                  onPressed: reset,
                  tooltip: 'Select society',
                  icon: const Icon(Icons.swap_horiz, color: ink),
                ),
              if (active == null) const Spacer(),
              if (!mobile && active != null) ...[
                IconButton(
                  tooltip: 'Notifications',
                  onPressed: () => showPage('Member Outstanding'),
                  icon: const Icon(Icons.notifications_none, color: muted),
                ),
                IconButton(
                  tooltip: 'Settings',
                  onPressed: () => showPage(policy),
                  icon: const Icon(Icons.settings_outlined, color: muted),
                ),
              ],
              if (!mobile)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text('Local admin', style: TextStyle(color: muted)),
                ),
              if (!mobile || active == null)
                const CircleAvatar(
                  radius: 17,
                  backgroundColor: softMint,
                  child: Icon(Icons.person, color: accent, size: 19),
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
      0 => IconButton(
        tooltip: 'Edit society',
        onPressed: () => choose(s, 'Society Profile'),
        icon: const Icon(Icons.edit_outlined, size: 19, color: accent),
      ),
      1 => IconButton(
        tooltip: 'Select society',
        onPressed: () => choose(s),
        icon: const Icon(Icons.arrow_forward_rounded, color: navy),
      ),
      2 => TextButton(
        onPressed: () => choose(s, 'Joined Flat'),
        child: const Text('Joined Flat', style: TextStyle(color: accent)),
      ),
      _ => IconButton(
        tooltip: 'Settings',
        onPressed: () => choose(s, policy),
        icon: const Icon(Icons.settings_outlined, size: 19, color: muted),
      ),
    };
    final visible = results.skip(page * limit).take(limit).toList();
    return ListView(
      padding: EdgeInsets.all(mobile ? 16 : 24),
      children: [
        Text(
          'Societies',
          style: bold.copyWith(fontSize: 26, color: ink),
        ),
        gap,
        panel(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => go(context, const Editor('Add Society')),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Society'),
                ),
              ],
            ),
          ),
        ),
        gap,
        panel(
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => setState(() {
                        filter.clear();
                        query = '';
                        page = 0;
                      }),
                      icon: const Icon(Icons.refresh, size: 17),
                      label: const Text('Refresh'),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: mobile ? 360 : 260,
                      ),
                      child: SizedBox(
                        height: 40,
                        child: TextField(
                          controller: filter,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search, size: 18, color: muted),
                            hintText: 'Search records...',
                            contentPadding: EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onChanged: (v) => setState(() {
                            query = v;
                            page = 0;
                          }),
                          onSubmitted: (v) => setState(() {
                            query = v;
                            page = 0;
                          }),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(),
              if (mobile)
                for (final s in visible) ...[
                  ListTile(
                    leading: badge(Icons.apartment),
                    title: Text(s.name, style: bold),
                    subtitle: Text(s.entries.first.fields['City'] ?? ''),
                    onTap: () => choose(s),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 16, bottom: 8),
                    child: Wrap(
                      spacing: 4,
                      children: [for (int i = 0; i < 4; i++) controls(s, i)],
                    ),
                  ),
                  const Divider(),
                ]
              else
                LayoutBuilder(
                  builder: (context, space) => SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minWidth: space.maxWidth),
                      child: DataTable(
                        headingRowColor: const WidgetStatePropertyAll(
                          tableHeader,
                        ),
                        headingTextStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xff3e564d),
                        ),
                        dividerThickness: 0.7,
                        columns: const [
                          DataColumn(label: Text('Sr. no.')),
                          DataColumn(label: Text('Society')),
                          DataColumn(label: Text('City')),
                          DataColumn(label: Text('Edit')),
                          DataColumn(label: Text('Select')),
                          DataColumn(label: Text('Settings')),
                        ],
                        rows: [
                          for (final (index, s) in visible.indexed)
                            DataRow(
                              cells: [
                                DataCell(Text('${page * limit + index + 1}')),
                                DataCell(
                                  Text(
                                    s.name,
                                    style: const TextStyle(
                                      color: accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  onTap: () => choose(s),
                                ),
                                DataCell(
                                  Text(s.entries.first.fields['City'] ?? ''),
                                ),
                                DataCell(controls(s, 0)),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [controls(s, 1), controls(s, 2)],
                                  ),
                                ),
                                DataCell(controls(s, 3)),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (results.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No societies found', style: TextStyle(color: muted)),
                ),
              tablePagination(
                total: results.length,
                page: page,
                limit: limit,
                onPage: (next) => setState(() => page = next),
                onLimit: (next) => setState(() {
                  limit = next;
                  page = 0;
                }),
              ),
            ],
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
        backgroundColor: Colors.transparent,
        drawer: mobile
            ? Drawer(backgroundColor: side, child: sidebar(true))
            : null,
        body: mintCanvas(
          Row(
            children: [
              if (!mobile)
                SizedBox(
                  width: 240,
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
      ),
    );
  }
}
