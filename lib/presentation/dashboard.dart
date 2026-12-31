part of 'ui.dart';

class Dashboard extends StatelessWidget {
  const Dashboard({super.key});
  @override
  Widget build(BuildContext context) {
    final w = model(context);
    final s = w.current;
    final books = s.books(w.year);
    final billed = books
        .where((v) => v.type == 'Bill')
        .fold<int>(0, (n, v) => n + v.amount);
    final collected = books
        .where((v) => v.type == 'Receipt' || v.type == 'Reversal')
        .fold<int>(0, (n, v) => n - (v.lines[debt] ?? 0));
    final cards = [
      (
        'Owners Profile',
        owner,
        Icons.contact_page,
        const Color(0xff00baca),
        '${s.list(owner).length}',
      ),
      (
        'Tickets',
        'Complaints',
        Icons.sell,
        const Color(0xfff9a23d),
        '${s.list("Complaints").length}',
      ),
      (
        'Member',
        'Membership',
        Icons.people_alt,
        const Color(0xfffb5961),
        '${s.list("Membership").length}',
      ),
      (
        'Active Members',
        'Membership',
        Icons.shuffle,
        accent,
        '${s.list("Membership").where((e) => e.fields["Member status"] == "Active").length}',
      ),
    ];
    final pending = s
        .books(w.year)
        .where((v) => v.payable && s.balance(v) > 0)
        .length;
    Widget feed(bool notices) => panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: Icon(
              notices ? Icons.note_alt_outlined : Icons.notifications_none,
              color: ink,
            ),
            title: Text(
              notices ? 'Notice Board' : 'Notifications',
              style: bold.copyWith(color: ink, fontSize: 17),
            ),
            onTap: () =>
                open(context, notices ? 'Notices' : 'Member Outstanding'),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Text(
              notices
                  ? s.list('Notices').lastOrNull?.name ?? 'No notices found.'
                  : pending == 0
                  ? 'No notifications found.'
                  : '$pending bills outstanding',
              style: const TextStyle(color: muted),
            ),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, size) {
        final wide = size.maxWidth >= 760;
        final pad = wide ? 30.0 : 16.0;
        final spacing = wide ? 24.0 : 14.0;
        final columns = wide
            ? 4
            : size.maxWidth < 330
            ? 1
            : 2;
        final width =
            (size.maxWidth - pad * 2 - spacing * (columns - 1)) / columns;
        return ListView(
          padding: EdgeInsets.symmetric(
            horizontal: pad,
            vertical: wide ? 54 : 22,
          ),
          children: [
            Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final (label, target, icon, color, count) in cards)
                  SizedBox(
                    width: width,
                    child: panel(
                      InkWell(
                        onTap: () => label == 'Active Members'
                            ? go(
                                context,
                                const Records(
                                  'Membership',
                                  filter: {'Member status': 'Active'},
                                ),
                              )
                            : open(context, target),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: wide ? 32 : 18,
                            horizontal: 4,
                          ),
                          child: Column(
                            children: [
                              CircleAvatar(
                                radius: wide ? 26 : 21,
                                backgroundColor: color.withAlpha(35),
                                child: Icon(icon, color: color),
                              ),
                              gap,
                              Text(
                                label,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: wide ? 16 : 14,
                                  color: muted,
                                ),
                              ),
                              Text(
                                count,
                                style: TextStyle(
                                  color: ink,
                                  fontSize: wide ? 32 : 24,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: wide ? 46 : 26),
            Text(
              s.name,
              textAlign: TextAlign.center,
              style: bold.copyWith(color: accent, fontSize: wide ? 24 : 20),
            ),
            gap,
            const Divider(),
            SizedBox(height: wide ? 32 : 18),
            if (books.isNotEmpty)
              Wrap(
                alignment: WrapAlignment.spaceEvenly,
                children: [
                  for (final (title, amount, target) in [
                    ('Billed', billed, 'Bill Register'),
                    ('Collected', collected, 'Receipt Register'),
                    (
                      'Outstanding',
                      s.trial(w.year)[debt] ?? 0,
                      'Member Outstanding',
                    ),
                  ])
                    TextButton(
                      onPressed: () => open(context, target),
                      child: Text('$title  ${money(amount)}'),
                    ),
                ],
              ),
            gap,
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: feed(false)),
                  SizedBox(width: spacing),
                  Expanded(child: feed(true)),
                ],
              )
            else ...[
              feed(false),
              gap,
              feed(true),
            ],
            gap,
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                if (s.list(flat).isEmpty)
                  TextButton(
                    onPressed: () => open(context, 'Home'),
                    child: const Text('Set up society'),
                  ),
                TextButton(
                  onPressed: () => open(context, 'Generate Bills'),
                  child: const Text('Generate Bills'),
                ),
                TextButton(
                  onPressed: () => open(context, 'Record Receipt'),
                  child: const Text('Record Receipt'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
