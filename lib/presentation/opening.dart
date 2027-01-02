part of 'ui.dart';

class _OpeningDraft {
  final TextEditingController principal = TextEditingController();
  final TextEditingController interest = TextEditingController();
  final TextEditingController advance = TextEditingController();

  void clear() {
    principal.clear();
    interest.clear();
    advance.clear();
  }

  void dispose() {
    principal.dispose();
    interest.dispose();
    advance.dispose();
  }
}

class OpeningAccountsPage extends StatefulWidget {
  const OpeningAccountsPage({super.key});

  @override
  State<OpeningAccountsPage> createState() => _OpeningAccountsPageState();
}

class _OpeningAccountsPageState extends State<OpeningAccountsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  final Map<String, _OpeningDraft> _drafts = {};
  final _searchCtrl = TextEditingController();
  String _query = '';
  int _page = 0;
  int _limit = 20;
  bool _busy = false;

  _OpeningDraft _draftFor(String unit) =>
      _drafts.putIfAbsent(unit, _OpeningDraft.new);

  @override
  void dispose() {
    _tabs.dispose();
    _searchCtrl.dispose();
    for (final draft in _drafts.values) {
      draft.dispose();
    }
    super.dispose();
  }

  int _parseOptionalPaise(String raw, String fieldLabel) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 0;
    try {
      return paise(trimmed);
    } on FormatException {
      throw FormatException('Enter valid rupees for $fieldLabel');
    }
  }

  int _previewPaise(TextEditingController c) {
    final raw = c.text.trim();
    if (raw.isEmpty) return 0;
    try {
      return paise(raw);
    } catch (_) {
      return 0;
    }
  }

  String _formatSigned(int amount) {
    if (amount == 0) return money(0);
    return '${money(amount.abs())} ${amount > 0 ? 'DR' : 'CR'}';
  }

  bool _hasDraftInput(String unit) {
    final draft = _drafts[unit];
    if (draft == null) return false;
    return draft.principal.text.trim().isNotEmpty ||
        draft.interest.text.trim().isNotEmpty ||
        draft.advance.text.trim().isNotEmpty;
  }

  Future<void> _postUnits(List<String> units) async {
    if (_busy || units.isEmpty) return;
    final w = model(context);
    final entries = <OpeningEntry>[];
    try {
      for (final unit in units) {
        final draft = _draftFor(unit);
        final principal = _parseOptionalPaise(
          draft.principal.text,
          '$unit Principal',
        );
        final interest = _parseOptionalPaise(
          draft.interest.text,
          '$unit Interest',
        );
        final advance = _parseOptionalPaise(
          draft.advance.text,
          '$unit Advance',
        );
        if (principal + interest + advance == 0) {
          throw StateError('Enter at least one non-zero amount for $unit');
        }
        entries.add(OpeningEntry(unit, principal, interest, advance));
      }
      final sumP = entries.fold<int>(0, (a, e) => a + e.principal);
      final sumI = entries.fold<int>(0, (a, e) => a + e.interest);
      final sumA = entries.fold<int>(0, (a, e) => a + e.advance);
      final net = sumP + sumI - sumA;
      final ok = await confirm(
        context,
        'Post ${entries.length} opening account(s)?',
        'Principal: ${money(sumP)}\nInterest: ${money(sumI)}\nAdvance: ${money(sumA)}\nNet: ${_formatSigned(net)}\n\nOpening entries cannot be edited after posting.',
      );
      if (!ok || !mounted) return;
      setState(() => _busy = true);
      await w.submit(SetOpeningAccounts(entries));
      for (final entry in entries) {
        _drafts[entry.unit]?.clear();
      }
      if (mounted) {
        message(context, 'Posted ${entries.length} opening account(s)');
      }
    } catch (e) {
      if (mounted) message(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showAddEntryDialog(
    Society s,
    int year, {
    String? initialUnit,
  }) async {
    final available = s
        .list(flat)
        .where((f) => !s.openingFor(year, f.name).posted)
        .toList();
    if (available.isEmpty) {
      message(
        context,
        s.list(flat).isEmpty
            ? 'Add flats first before adding opening entries'
            : 'All flats already have opening accounts posted for ${fy(year)}',
      );
      return;
    }
    final selected = await showDialog<OpeningEntry>(
      context: context,
      builder: (_) => _AddOpeningDialog(
        society: s,
        year: year,
        available: available,
        initialUnit: initialUnit,
      ),
    );
    if (selected == null || !mounted) return;
    final sum = s.openingFor(year, selected.unit);
    final w = model(context);
    setState(() => _busy = true);
    try {
      await w.submit(
        SetOpeningAccounts(
          [selected],
          allowAfterTransactions: sum.locked,
        ),
      );
      _drafts[selected.unit]?.clear();
      if (mounted) {
        message(context, 'Added opening account for ${selected.unit}');
      }
    } catch (e) {
      if (mounted) message(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _summaryChip(String label, String value) => Padding(
    padding: const EdgeInsets.only(right: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: muted, fontSize: 12)),
        Text(value, style: bold.copyWith(fontSize: 16)),
      ],
    ),
  );

  Widget _buildTab(int mode, Society s, int year) {
    final closedYear = s.closed(year);
    final allFlats = s.list(flat);
    final q = _query.trim().toLowerCase();
    var totalP = 0, totalI = 0, totalA = 0;
    final rows = <(Entry unit, OpeningSummary summary)>[];
    final readyUnits = <String>[];

    for (final unit in allFlats) {
      final sum = s.openingFor(year, unit.name);
      totalP += sum.principal;
      totalI += sum.interest;
      totalA += sum.advance;
      if (!sum.locked && !closedYear && _hasDraftInput(unit.name)) {
        readyUnits.add(unit.name);
      }
      if (mode == 1 && sum.locked) continue;
      if (mode == 2 && !sum.posted) continue;
      final ownerName =
          s.ownerAt(unit.name, iso(DateTime(year, 4)))?.name ?? '';
      if (q.isNotEmpty &&
          !'${unit.name} $ownerName'.toLowerCase().contains(q)) {
        continue;
      }
      rows.add((unit, sum));
    }
    final netTotal = totalP + totalI - totalA;
    final maxPage = rows.isEmpty ? 0 : (rows.length - 1) ~/ _limit;
    final page = _page.clamp(0, maxPage);
    final visible = rows.skip(page * _limit).take(_limit).toList();

    return ListView(
      padding: EdgeInsets.all(
        MediaQuery.sizeOf(context).width >= 760 ? 20 : 12,
      ),
      children: [
        panel(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Wrap(
                  runSpacing: 8,
                  children: [
                    _summaryChip('Principal', money(totalP)),
                    _summaryChip('Interest', money(totalI)),
                    _summaryChip('Advance', money(totalA)),
                    _summaryChip('Net Balance', _formatSigned(netTotal)),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _busy || closedYear || allFlats.isEmpty
                          ? null
                          : () => _showAddEntryDialog(s, year),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add Entry'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy || closedYear || readyUnits.isEmpty
                          ? null
                          : () => _postUnits(readyUnits),
                      icon: const Icon(Icons.check, size: 18),
                      label: Text('Post Entered (${readyUnits.length})'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (closedYear) ...[
          const SizedBox(height: 8),
          const Text(
            'Financial year is closed. Opening accounts are read-only.',
            style: TextStyle(color: Colors.redAccent),
          ),
        ],
        gap,
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(64, 40),
                      ),
                      onPressed: () => setState(() {
                        _searchCtrl.clear();
                        _query = '';
                        _page = 0;
                      }),
                      icon: const Icon(Icons.refresh, size: 17),
                      label: const Text('Refresh'),
                    ),
                    SizedBox(
                      width: 240,
                      height: 40,
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(
                            Icons.search,
                            size: 18,
                            color: muted,
                          ),
                          hintText: 'Search flat no or owner...',
                          hintStyle: TextStyle(color: muted, fontSize: 13),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onChanged: (v) => setState(() {
                          _query = v;
                          _page = 0;
                        }),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(),
              if (allFlats.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(28),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'No flats found. Add flats first.',
                          style: TextStyle(color: muted),
                        ),
                        gap,
                        OutlinedButton(
                          onPressed: () => open(context, flat),
                          child: const Text('Open Flat Details'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (visible.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(
                    child: Text(
                      'No matching flats.',
                      style: TextStyle(color: muted),
                    ),
                  ),
                )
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
                        headingRowHeight: 46,
                        dataRowMinHeight: 62,
                        dataRowMaxHeight: 74,
                        horizontalMargin: 12,
                        columnSpacing: 12,
                        dividerThickness: 0.7,
                        headingTextStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xff3e564d),
                        ),
                        columns: const [
                          DataColumn(label: Text('#')),
                          DataColumn(label: Text('Flat No')),
                          DataColumn(label: Text('Owner')),
                          DataColumn(label: Text('Principal (₹)')),
                          DataColumn(label: Text('Interest (₹)')),
                          DataColumn(label: Text('Advance (₹)')),
                          DataColumn(label: Text('Net')),
                          DataColumn(label: Text('Action')),
                        ],
                        rows: [
                          for (final (index, pair) in visible.indexed)
                            () {
                              final unit = pair.$1;
                              final sum = pair.$2;
                              final ownerName =
                                  s
                                      .ownerAt(
                                        unit.name,
                                        iso(DateTime(year, 4)),
                                      )
                                      ?.name ??
                                  'No owner';
                              final editable = !sum.locked && !closedYear;
                              final draft = _draftFor(unit.name);
                              final net = editable
                                  ? _previewPaise(draft.principal) +
                                        _previewPaise(draft.interest) -
                                        _previewPaise(draft.advance)
                                  : sum.net;
                              Widget input(
                                String label,
                                TextEditingController ctrl,
                              ) => SizedBox(
                                width: 108,
                                child: TextField(
                                  controller: ctrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: label,
                                    hintText: '0',
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 10,
                                    ),
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              );
                              return DataRow(
                                cells: [
                                  DataCell(Text('${page * _limit + index + 1}')),
                                  DataCell(
                                    Text(
                                      unit.name,
                                      style: const TextStyle(
                                        color: blue,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 140,
                                      ),
                                      child: Text(
                                        ownerName,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: muted),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    editable
                                        ? input('Principal (₹)', draft.principal)
                                        : Text(money(sum.principal)),
                                  ),
                                  DataCell(
                                    editable
                                        ? input('Interest (₹)', draft.interest)
                                        : Text(money(sum.interest)),
                                  ),
                                  DataCell(
                                    editable
                                        ? input('Advance (₹)', draft.advance)
                                        : Text(money(sum.advance)),
                                  ),
                                  DataCell(
                                    Text(
                                      _formatSigned(net),
                                      style: bold.copyWith(
                                        color: net == 0 ? muted : navy,
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    editable
                                        ? FilledButton(
                                            style: FilledButton.styleFrom(
                                              minimumSize: const Size(64, 34),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                  ),
                                            ),
                                            onPressed:
                                                _busy ||
                                                    !_hasDraftInput(unit.name)
                                                ? null
                                                : () => _postUnits([unit.name]),
                                            child: const Text('Post'),
                                          )
                                        : !sum.posted && !closedYear
                                        ? OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              minimumSize: const Size(74, 34),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                  ),
                                            ),
                                            onPressed: _busy
                                                ? null
                                                : () => _showAddEntryDialog(
                                                    s,
                                                    year,
                                                    initialUnit: unit.name,
                                                  ),
                                            icon: const Icon(
                                              Icons.add,
                                              size: 16,
                                            ),
                                            label: const Text('Add Entry'),
                                          )
                                        : Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: softMint,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              sum.posted ? 'Posted' : 'Locked',
                                              style: const TextStyle(
                                                color: blue,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                  ),
                                ],
                              );
                            }(),
                        ],
                      ),
                    ),
                  ),
                ),
              const Divider(),
              tablePagination(
                total: rows.length,
                page: page,
                limit: _limit,
                onPage: (next) => setState(() => _page = next),
                onLimit: (next) => setState(() {
                  _limit = next;
                  _page = 0;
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
    final w = model(context);
    final s = w.current;
    return frame(
      context,
      'Opening Account',
      TabBarView(
        controller: _tabs,
        children: [
          _buildTab(0, s, w.year),
          _buildTab(1, s, w.year),
          _buildTab(2, s, w.year),
        ],
      ),
      bottom: TabBar(
        controller: _tabs,
        labelColor: navy,
        unselectedLabelColor: muted,
        indicatorColor: navy,
        indicatorWeight: 2.5,
        tabs: const [
          Tab(text: 'All Flats'),
          Tab(text: 'Pending'),
          Tab(text: 'Posted'),
        ],
      ),
    );
  }
}

class _AddOpeningDialog extends StatefulWidget {
  final Society society;
  final int year;
  final List<Entry> available;
  final String? initialUnit;
  const _AddOpeningDialog({
    required this.society,
    required this.year,
    required this.available,
    this.initialUnit,
  });

  @override
  State<_AddOpeningDialog> createState() => _AddOpeningDialogState();
}

class _AddOpeningDialogState extends State<_AddOpeningDialog> {
  late String _selectedUnit =
      widget.available.any((f) => f.name == widget.initialUnit)
      ? widget.initialUnit!
      : widget.available.first.name;
  final _principalCtrl = TextEditingController();
  final _interestCtrl = TextEditingController();
  final _advanceCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _principalCtrl.dispose();
    _interestCtrl.dispose();
    _advanceCtrl.dispose();
    super.dispose();
  }

  int _preview(TextEditingController c) {
    final raw = c.text.trim();
    if (raw.isEmpty) return 0;
    try {
      return paise(raw);
    } catch (_) {
      return 0;
    }
  }

  int _parse(String raw, String label) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 0;
    try {
      return paise(trimmed);
    } on FormatException {
      throw FormatException('Enter valid rupees for $label');
    }
  }

  String _signed(int amount) => amount == 0
      ? money(0)
      : '${money(amount.abs())} ${amount > 0 ? 'DR' : 'CR'}';

  @override
  Widget build(BuildContext context) {
    final sum = widget.society.openingFor(widget.year, _selectedUnit);
    final net =
        _preview(_principalCtrl) +
        _preview(_interestCtrl) -
        _preview(_advanceCtrl);
    return AlertDialog(
      title: const Text('Add Opening Account Entry'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _selectedUnit,
                decoration: const InputDecoration(labelText: 'Flat No *'),
                items: [
                  for (final unit in widget.available)
                    DropdownMenuItem(
                      value: unit.name,
                      child: Text(
                        widget.society.openingFor(widget.year, unit.name).locked
                            ? '${unit.name} (has existing transactions)'
                            : unit.name,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _selectedUnit = value;
                      _error = null;
                    });
                  }
                },
              ),
              if (sum.locked) ...[
                const SizedBox(height: 8),
                Text(
                  'This flat already has transactions in ${fy(widget.year)}. Posting will record this opening entry dated ${iso(DateTime(widget.year, 4))}.',
                  style: const TextStyle(
                    color: Color(0xffb45309),
                    fontSize: 12.5,
                  ),
                ),
              ],
              gap,
              TextField(
                controller: _principalCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Principal Amount (₹)',
                  hintText: '0',
                ),
                onChanged: (_) => setState(() => _error = null),
              ),
              gap,
              TextField(
                controller: _interestCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Interest Amount (₹)',
                  hintText: '0',
                ),
                onChanged: (_) => setState(() => _error = null),
              ),
              gap,
              TextField(
                controller: _advanceCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Advance Amount (₹)',
                  hintText: '0',
                ),
                onChanged: (_) => setState(() => _error = null),
              ),
              gap,
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: softMint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Net Balance: ${_signed(net)}',
                  style: bold.copyWith(color: navy),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: const TextStyle(color: Colors.redAccent)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            try {
              final principal = _parse(
                _principalCtrl.text,
                '$_selectedUnit Principal',
              );
              final interest = _parse(
                _interestCtrl.text,
                '$_selectedUnit Interest',
              );
              final advance = _parse(
                _advanceCtrl.text,
                '$_selectedUnit Advance',
              );
              if (principal + interest + advance == 0) {
                setState(() => _error = 'Enter at least one non-zero amount');
                return;
              }
              Navigator.pop(
                context,
                OpeningEntry(_selectedUnit, principal, interest, advance),
              );
            } on FormatException catch (e) {
              setState(() => _error = e.message);
            }
          },
          child: const Text('Save Entry'),
        ),
      ],
    );
  }
}
