part of 'ui.dart';

Color _basisColor(String basis) => switch (basis) {
  'Fixed' => blue,
  'Variable' => const Color(0xffb45309),
  'Meter' || 'Additional' => navy,
  _ => muted,
};

class ChargeListPage extends StatefulWidget {
  const ChargeListPage({super.key});

  @override
  State<ChargeListPage> createState() => _ChargeListPageState();
}

class _ChargeListPageState extends State<ChargeListPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  final _searchCtrl = TextEditingController();
  String _query = '';
  int _page = 0;
  int _limit = 20;

  @override
  void dispose() {
    _tabs.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Widget _tabBody(Society s, int tab) {
    final q = _query.trim().toLowerCase();
    final items = s.list(charge).where((e) {
      final basis = e.fields['Basis'] ?? '';
      final matchesTab = switch (tab) {
        1 => basis == 'Fixed',
        2 => basis == 'Variable',
        3 => basis != 'Fixed' && basis != 'Variable',
        _ => true,
      };
      if (!matchesTab) return false;
      if (q.isEmpty) return true;
      return '${e.name} $basis ${e.fields['Rate'] ?? ''}'
          .toLowerCase()
          .contains(q);
    }).toList();
    final maxPage = items.isEmpty ? 0 : (items.length - 1) ~/ _limit;
    final page = _page.clamp(0, maxPage);
    final visible = items.skip(page * _limit).take(_limit).toList();

    return ListView(
      padding: EdgeInsets.all(
        MediaQuery.sizeOf(context).width >= 760 ? 20 : 12,
      ),
      children: [
        panel(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => go(context, const Editor(charge)),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Charge'),
                ),
                OutlinedButton.icon(
                  onPressed: () => open(context, allocation),
                  icon: const Icon(Icons.grid_on_outlined, size: 18),
                  label: const Text('Allocate Charges'),
                ),
              ],
            ),
          ),
        ),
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
                          hintText: 'Search records...',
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
              if (visible.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(
                    child: Text(
                      'No charges in this view.',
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
                        dividerThickness: 0.7,
                        headingTextStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xff3e564d),
                        ),
                        columns: const [
                          DataColumn(label: Text('Sr. no.')),
                          DataColumn(label: Text('Name')),
                          DataColumn(label: Text('Rate (₹)')),
                          DataColumn(label: Text('Basis')),
                          DataColumn(label: Text('Actions')),
                        ],
                        rows: [
                          for (final (index, item) in visible.indexed)
                            DataRow(
                              cells: [
                                DataCell(Text('${page * _limit + index + 1}')),
                                DataCell(
                                  Text(item.name, style: bold),
                                  onTap: () => go(context, Detail(item.id)),
                                ),
                                DataCell(
                                  Text(
                                    item.fields['Basis'] == 'Variable' &&
                                            paise(item.fields['Rate'] ?? '0') ==
                                                0
                                        ? 'Manual entry'
                                        : money(
                                            paise(item.fields['Rate'] ?? '0'),
                                          ),
                                  ),
                                ),
                                DataCell(
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _basisColor(
                                        item.fields['Basis'] ?? '',
                                      ).withAlpha(22),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      item.fields['Basis'] ?? '',
                                      style: TextStyle(
                                        color: _basisColor(
                                          item.fields['Basis'] ?? '',
                                        ),
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  PopupMenuButton<String>(
                                    tooltip: 'Actions',
                                    onSelected: (value) {
                                      if (value == 'edit') {
                                        go(
                                          context,
                                          Editor(charge, existing: item),
                                        );
                                      } else {
                                        go(context, Detail(item.id));
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Edit'),
                                      ),
                                      PopupMenuItem(
                                        value: 'view',
                                        child: Text('View Details'),
                                      ),
                                    ],
                                    child: _actionMenuIcon(),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              const Divider(),
              tablePagination(
                total: items.length,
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
    final s = model(context).current;
    return frame(
      context,
      charge,
      TabBarView(
        controller: _tabs,
        children: [for (var i = 0; i < 4; i++) _tabBody(s, i)],
      ),
      bottom: TabBar(
        controller: _tabs,
        labelColor: navy,
        unselectedLabelColor: muted,
        indicatorColor: navy,
        indicatorWeight: 2.5,
        tabs: const [
          Tab(text: 'All'),
          Tab(text: 'Fixed'),
          Tab(text: 'Variable'),
          Tab(text: 'Other'),
        ],
      ),
    );
  }
}

enum _CellState { unchanged, newEntry, update, remaining, skipped, invalid }

class _PlannedCell {
  final Entry unit;
  final Entry item;
  final Entry? existing;
  final _CellState state;
  final int? amountPaise;
  final Fields? fields;
  final String? error;
  const _PlannedCell({
    required this.unit,
    required this.item,
    required this.existing,
    required this.state,
    this.amountPaise,
    this.fields,
    this.error,
  });
}

class AllocateChargesPage extends StatefulWidget {
  const AllocateChargesPage({super.key});

  @override
  State<AllocateChargesPage> createState() => _AllocateChargesPageState();
}

class _AllocateChargesPageState extends State<AllocateChargesPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  final Map<String, TextEditingController> _cells = {};
  final Map<String, TextEditingController> _bulkFill = {};
  final Set<String> _includedAuto = {};
  final Set<String> _skippedRemaining = {};
  final Set<String> _touched = {};
  final _flatSearchCtrl = TextEditingController();
  final _savedSearchCtrl = TextEditingController();
  String _flatQuery = '';
  String _rowFilter = 'All';
  int _matrixPage = 0;
  int _matrixLimit = 20;
  String _savedQuery = '';
  int _savedPage = 0;
  int _savedLimit = 20;
  bool _busy = false;
  int _syncedRevision = -1;
  String _syncedSocietyId = '';

  String _cellKey(String unit, String chargeName) => '$unit\u0000$chargeName';

  bool _isPeriodBased(Entry ch) =>
      ['Meter', 'Additional'].contains(ch.fields['Basis']);

  bool _isFixed(Entry ch) => ch.fields['Basis'] == 'Fixed';

  bool _isVariable(Entry ch) => ch.fields['Basis'] == 'Variable';

  Entry? _existingRecurring(Society s, String unit, String chargeName) => s
      .list(allocation)
      .where(
        (e) =>
            e.fields['Flat'] == unit &&
            e.fields['Charge'] == chargeName &&
            (e.fields['Period'] ?? '').isEmpty,
      )
      .firstOrNull;

  void _syncWithSociety(Society s) {
    final reset = _syncedSocietyId != s.id;
    if (!reset && _syncedRevision == s.revision) return;
    _syncedSocietyId = s.id;
    _syncedRevision = s.revision;
    if (reset) {
      for (final c in _cells.values) {
        c.dispose();
      }
      _cells.clear();
      _includedAuto.clear();
      _skippedRemaining.clear();
      _touched.clear();
    }
    for (final unit in s.list(flat)) {
      for (final ch in s.list(charge)) {
        if (_isPeriodBased(ch)) continue;
        final key = _cellKey(unit.name, ch.name);
        if (_touched.contains(key)) continue;
        final existing = _existingRecurring(s, unit.name, ch.name);
        final ctrl = _cells.putIfAbsent(key, TextEditingController.new);
        if (existing != null) {
          final override = (existing.fields['Override rate'] ?? '').trim();
          if (override.isNotEmpty) {
            ctrl.text = override;
          } else if (_isFixed(ch)) {
            ctrl.text = ch.fields['Rate'] ?? '';
          } else {
            ctrl.text = '';
          }
          if (!_isFixed(ch) && !_isVariable(ch)) {
            _includedAuto.add(key);
          }
        } else if (_isFixed(ch)) {
          ctrl.text = ch.fields['Rate'] ?? '';
        } else {
          ctrl.text = '';
        }
      }
    }
  }

  TextEditingController _bulkControllerFor(String chargeName) =>
      _bulkFill.putIfAbsent(chargeName, TextEditingController.new);

  @override
  void dispose() {
    _tabs.dispose();
    _flatSearchCtrl.dispose();
    _savedSearchCtrl.dispose();
    for (final c in _cells.values) {
      c.dispose();
    }
    for (final c in _bulkFill.values) {
      c.dispose();
    }
    super.dispose();
  }

  int? _tryPaise(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    try {
      return paise(trimmed);
    } on FormatException {
      return -1;
    }
  }

  _PlannedCell _planCell(Society s, Entry unit, Entry ch) {
    final key = _cellKey(unit.name, ch.name);
    final existing = _existingRecurring(s, unit.name, ch.name);
    final raw = (_cells[key]?.text ?? '').trim();
    final parsed = _tryPaise(raw);
    final baseRate = paise(ch.fields['Rate'] ?? '0');

    if (parsed == -1) {
      return _PlannedCell(
        unit: unit,
        item: ch,
        existing: existing,
        state: _CellState.invalid,
        error: 'Invalid rupee amount',
      );
    }

    if (_isFixed(ch)) {
      if (parsed == null || parsed == 0) {
        if (existing != null) {
          return _PlannedCell(
            unit: unit,
            item: ch,
            existing: existing,
            state: _CellState.unchanged,
            amountPaise: existing.fields['Override rate']?.isNotEmpty == true
                ? paise(existing.fields['Override rate']!)
                : baseRate,
          );
        }
        return _PlannedCell(
          unit: unit,
          item: ch,
          existing: null,
          state: _skippedRemaining.contains(key)
              ? _CellState.skipped
              : _CellState.remaining,
        );
      }
      final usesOverride = parsed != baseRate;
      final fields = <String, String>{
        'Charge': ch.name,
        'Flat': unit.name,
        if (existing?.fields['Start date']?.isNotEmpty == true)
          'Start date': existing!.fields['Start date']!,
        if (existing?.fields['End date']?.isNotEmpty == true)
          'End date': existing!.fields['End date']!,
        if (usesOverride) ...{
          'Override rate': decimal(parsed),
          'Reason': existing?.fields['Reason']?.isNotEmpty == true
              ? existing!.fields['Reason']!
              : 'Manual rate override',
        },
      };
      if (existing != null) {
        final oldOverride = (existing.fields['Override rate'] ?? '').trim();
        final oldEffective = oldOverride.isEmpty
            ? baseRate
            : paise(oldOverride);
        if (oldEffective == parsed) {
          return _PlannedCell(
            unit: unit,
            item: ch,
            existing: existing,
            state: _CellState.unchanged,
            amountPaise: parsed,
          );
        }
        return _PlannedCell(
          unit: unit,
          item: ch,
          existing: existing,
          state: _CellState.update,
          amountPaise: parsed,
          fields: fields,
        );
      }
      return _PlannedCell(
        unit: unit,
        item: ch,
        existing: null,
        state: _CellState.newEntry,
        amountPaise: parsed,
        fields: fields,
      );
    }

    if (_isVariable(ch)) {
      if (parsed == null || parsed == 0) {
        if (existing != null) {
          final oldOverride = (existing.fields['Override rate'] ?? '').trim();
          return _PlannedCell(
            unit: unit,
            item: ch,
            existing: existing,
            state: _CellState.unchanged,
            amountPaise: oldOverride.isEmpty ? baseRate : paise(oldOverride),
          );
        }
        return _PlannedCell(
          unit: unit,
          item: ch,
          existing: null,
          state: _skippedRemaining.contains(key)
              ? _CellState.skipped
              : _CellState.remaining,
        );
      }
      final fields = <String, String>{
        'Charge': ch.name,
        'Flat': unit.name,
        if (existing?.fields['Start date']?.isNotEmpty == true)
          'Start date': existing!.fields['Start date']!,
        if (existing?.fields['End date']?.isNotEmpty == true)
          'End date': existing!.fields['End date']!,
        'Override rate': decimal(parsed),
        'Reason': existing?.fields['Reason']?.isNotEmpty == true
            ? existing!.fields['Reason']!
            : 'Manual variable entry',
      };
      if (existing != null) {
        final oldOverride = (existing.fields['Override rate'] ?? '').trim();
        final oldEffective = oldOverride.isEmpty
            ? baseRate
            : paise(oldOverride);
        if (oldEffective == parsed) {
          return _PlannedCell(
            unit: unit,
            item: ch,
            existing: existing,
            state: _CellState.unchanged,
            amountPaise: parsed,
          );
        }
        return _PlannedCell(
          unit: unit,
          item: ch,
          existing: existing,
          state: _CellState.update,
          amountPaise: parsed,
          fields: fields,
        );
      }
      return _PlannedCell(
        unit: unit,
        item: ch,
        existing: null,
        state: _CellState.newEntry,
        amountPaise: parsed,
        fields: fields,
      );
    }

    final included = existing != null || _includedAuto.contains(key);
    if (!included) {
      return _PlannedCell(
        unit: unit,
        item: ch,
        existing: null,
        state: _CellState.skipped,
      );
    }
    final fields = <String, String>{
      'Charge': ch.name,
      'Flat': unit.name,
      if (existing?.fields['Start date']?.isNotEmpty == true)
        'Start date': existing!.fields['Start date']!,
      if (existing?.fields['End date']?.isNotEmpty == true)
        'End date': existing!.fields['End date']!,
      if (parsed != null && parsed > 0) ...{
        'Override rate': decimal(parsed),
        'Reason': existing?.fields['Reason']?.isNotEmpty == true
            ? existing!.fields['Reason']!
            : 'Manual rate override',
      },
    };
    if (existing != null) {
      final oldOverride = (existing.fields['Override rate'] ?? '').trim();
      final newOverride = fields['Override rate'] ?? '';
      if ((oldOverride.isEmpty && newOverride.isEmpty) ||
          (oldOverride.isNotEmpty &&
              newOverride.isNotEmpty &&
              paise(oldOverride) == paise(newOverride))) {
        return _PlannedCell(
          unit: unit,
          item: ch,
          existing: existing,
          state: _CellState.unchanged,
          amountPaise: parsed ?? baseRate,
        );
      }
      return _PlannedCell(
        unit: unit,
        item: ch,
        existing: existing,
        state: _CellState.update,
        amountPaise: parsed ?? baseRate,
        fields: fields,
      );
    }
    return _PlannedCell(
      unit: unit,
      item: ch,
      existing: null,
      state: _CellState.newEntry,
      amountPaise: parsed ?? baseRate,
      fields: fields,
    );
  }

  List<_PlannedCell> _planAll(Society s) {
    final flats = s.list(flat);
    final recurringCharges = s
        .list(charge)
        .where((c) => !_isPeriodBased(c))
        .toList();
    return [
      for (final unit in flats)
        for (final ch in recurringCharges) _planCell(s, unit, ch),
    ];
  }

  void _fillFixedDefaults(Society s) {
    setState(() {
      for (final unit in s.list(flat)) {
        for (final ch in s.list(charge).where(_isFixed)) {
          final key = _cellKey(unit.name, ch.name);
          final existing = _existingRecurring(s, unit.name, ch.name);
          if (existing == null && (_cells[key]?.text.trim() ?? '').isEmpty) {
            _cells.putIfAbsent(key, TextEditingController.new).text =
                ch.fields['Rate'] ?? '';
            _skippedRemaining.remove(key);
            _touched.add(key);
          }
        }
      }
    });
  }

  void _applyRemainingForCharge(
    Society s,
    Entry ch,
    String rawValue, {
    bool skip = false,
  }) {
    if (!skip) {
      final parsed = _tryPaise(rawValue);
      if (parsed == null || parsed <= 0) {
        message(context, 'Enter a positive rupee amount for ${ch.name}');
        return;
      }
    }
    var count = 0;
    setState(() {
      for (final unit in s.list(flat)) {
        final plan = _planCell(s, unit, ch);
        if (plan.state != _CellState.remaining &&
            plan.state != _CellState.skipped) {
          continue;
        }
        final key = _cellKey(unit.name, ch.name);
        if (skip) {
          _skippedRemaining.add(key);
        } else {
          _cells.putIfAbsent(key, TextEditingController.new).text =
              rawValue.trim();
          _skippedRemaining.remove(key);
          _touched.add(key);
        }
        count++;
      }
    });
    message(
      context,
      skip
          ? 'Marked $count remaining cell(s) as skipped for ${ch.name}'
          : 'Set $count remaining cell(s) for ${ch.name} to ₹${rawValue.trim()}',
    );
  }

  Future<void> _saveAllocations(Society s, int year) async {
    if (_busy) return;
    final plans = _planAll(s);
    final invalid = plans.where((p) => p.state == _CellState.invalid).toList();
    if (invalid.isNotEmpty) {
      message(
        context,
        'Fix invalid amount for ${invalid.first.unit.name} / ${invalid.first.item.name}',
      );
      return;
    }
    final remaining = plans
        .where((p) => p.state == _CellState.remaining)
        .toList();
    final changes = plans
        .where(
          (p) => p.state == _CellState.newEntry || p.state == _CellState.update,
        )
        .toList();
    if (changes.isEmpty) {
      message(
        context,
        remaining.isNotEmpty
            ? 'Set amounts for the remaining cells before saving'
            : 'No allocation changes to save',
      );
      return;
    }
    final newCount = changes
        .where((p) => p.state == _CellState.newEntry)
        .length;
    final updateCount = changes
        .where((p) => p.state == _CellState.update)
        .length;
    final note = remaining.isEmpty
        ? 'All required cells are filled.'
        : '${remaining.length} cell(s) remain unset and will be skipped for now.';
    final ok = await confirm(
      context,
      'Save ${changes.length} allocation change(s)?',
      'New: $newCount\nUpdates: $updateCount\n$note',
    );
    if (!ok || !mounted) return;
    final w = model(context);
    setState(() => _busy = true);
    try {
      await w.submit(
        SaveAllocations([
          for (final p in changes) AllocationInput(p.fields!, p.existing?.id),
        ]),
      );
      _touched.clear();
      _skippedRemaining.clear();
      if (mounted) {
        message(context, 'Saved ${changes.length} allocation(s)');
      }
    } catch (e) {
      if (mounted) message(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _matrixTab(Society s, int year) {
    final closedYear = s.closed(year);
    final q = _flatQuery.trim().toLowerCase();
    final allCharges = s.list(charge);
    final recurringCharges = allCharges
        .where((c) => !_isPeriodBased(c))
        .toList();
    final periodCharges = allCharges.where(_isPeriodBased).toList();
    final flats = s.list(flat).where((f) {
      if (q.isNotEmpty && !f.name.toLowerCase().contains(q)) return false;
      if (_rowFilter == 'All') return true;
      final rowPlans = [
        for (final ch in recurringCharges) _planCell(s, f, ch),
      ];
      return switch (_rowFilter) {
        'Remaining' => rowPlans.any((p) => p.state == _CellState.remaining),
        'Modified' => rowPlans.any(
          (p) => p.state == _CellState.newEntry || p.state == _CellState.update,
        ),
        'Saved' => rowPlans.every((p) => p.state == _CellState.unchanged),
        _ => true,
      };
    }).toList();
    final maxPage = flats.isEmpty ? 0 : (flats.length - 1) ~/ _matrixLimit;
    final page = _matrixPage.clamp(0, maxPage);
    final visibleFlats = flats.skip(page * _matrixLimit).take(_matrixLimit).toList();
    final plans = _planAll(s);
    final remainingCount = plans
        .where((p) => p.state == _CellState.remaining)
        .length;
    final changeCount = plans
        .where(
          (p) => p.state == _CellState.newEntry || p.state == _CellState.update,
        )
        .length;

    if (s.list(flat).isEmpty || allCharges.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: panel(
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    s.list(flat).isEmpty
                        ? 'Add flats first before allocating charges.'
                        : 'Add charges first in Charge List.',
                    style: bold,
                  ),
                  gap,
                  FilledButton(
                    onPressed: () =>
                        open(context, s.list(flat).isEmpty ? flat : charge),
                    child: Text(
                      s.list(flat).isEmpty
                          ? 'Open Flat Details'
                          : 'Open Charge List',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.all(
        MediaQuery.sizeOf(context).width >= 760 ? 20 : 12,
      ),
      children: [
        panel(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () => _tabs.animateTo(1),
                  icon: const Icon(Icons.preview, size: 18),
                  label: Text(
                    remainingCount > 0
                        ? 'Preview & Set Remaining ($remainingCount)'
                        : 'Preview ($changeCount changes)',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _fillFixedDefaults(s),
                  icon: const Icon(Icons.auto_fix_high, size: 18),
                  label: const Text('Auto-fill Fixed'),
                ),
                OutlinedButton.icon(
                  onPressed: () => go(context, const Editor(allocation)),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
          ),
        ),
        if (closedYear) ...[
          const SizedBox(height: 8),
          const Text(
            'Financial year is closed. Switch to an open year to save changes.',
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
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        PopupMenuButton<String>(
                          tooltip: 'Filter rows',
                          onSelected: (value) => setState(() {
                            _rowFilter = value;
                            _matrixPage = 0;
                          }),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'All', child: Text('All')),
                            PopupMenuItem(
                              value: 'Remaining',
                              child: Text('Remaining'),
                            ),
                            PopupMenuItem(
                              value: 'Modified',
                              child: Text('Modified / New'),
                            ),
                            PopupMenuItem(value: 'Saved', child: Text('Saved')),
                          ],
                          child: Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: hairline),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.filter_alt_outlined,
                                  size: 17,
                                  color: Color(0xff233a32),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _rowFilter == 'All' ? 'Filter' : _rowFilter,
                                  style: const TextStyle(
                                    color: Color(0xff233a32),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(64, 40),
                          ),
                          onPressed: () => setState(() {
                            _flatSearchCtrl.clear();
                            _flatQuery = '';
                            _rowFilter = 'All';
                            _matrixPage = 0;
                          }),
                          icon: const Icon(Icons.refresh, size: 17),
                          label: const Text('Refresh'),
                        ),
                        if (periodCharges.isNotEmpty)
                          Text(
                            'Period-based (${periodCharges.map((c) => c.name).join(', ')}) in Saved List',
                            style: const TextStyle(color: muted, fontSize: 12),
                          ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 220,
                          height: 40,
                          child: TextField(
                            controller: _flatSearchCtrl,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(
                                Icons.search,
                                size: 18,
                                color: muted,
                              ),
                              hintText: 'Search records...',
                              hintStyle: TextStyle(color: muted, fontSize: 13),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            onChanged: (v) => setState(() {
                              _flatQuery = v;
                              _matrixPage = 0;
                            }),
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(80, 40),
                          ),
                          onPressed:
                              _busy || closedYear || changeCount == 0
                              ? () => _tabs.animateTo(1)
                              : () => _saveAllocations(s, year),
                          icon: const Icon(Icons.save_outlined, size: 17),
                          label: Text(
                            changeCount > 0 ? 'Save ($changeCount)' : 'Preview',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(),
              if (visibleFlats.isEmpty)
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
                        dataRowMinHeight: 52,
                        dataRowMaxHeight: 56,
                        headingRowHeight: 48,
                        horizontalMargin: 16,
                        columnSpacing: 22,
                        dividerThickness: 0.7,
                        headingRowColor: const WidgetStatePropertyAll(
                          tableHeader,
                        ),
                        headingTextStyle: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xff3e564d),
                          fontWeight: FontWeight.w600,
                        ),
                        columns: [
                          const DataColumn(label: Text('Sr. no.')),
                          const DataColumn(label: Text('Flat No')),
                          for (final ch in recurringCharges)
                            DataColumn(
                              label: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(ch.name),
                                  const SizedBox(width: 6),
                                  Text(
                                    _isFixed(ch)
                                        ? '(Fixed)'
                                        : _isVariable(ch)
                                        ? '(Manual)'
                                        : '(${ch.fields['Basis']})',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: _isVariable(ch)
                                          ? const Color(0xffb45309)
                                          : muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const DataColumn(label: Text('Total (₹)')),
                          const DataColumn(label: Text('Actions')),
                        ],
                        rows: [
                          for (final (index, unit) in visibleFlats.indexed)
                            _matrixRow(
                              s,
                              page * _matrixLimit + index + 1,
                              unit,
                              recurringCharges,
                              closedYear,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              const Divider(),
              tablePagination(
                total: flats.length,
                page: page,
                limit: _matrixLimit,
                onPage: (next) => setState(() => _matrixPage = next),
                onLimit: (next) => setState(() {
                  _matrixLimit = next;
                  _matrixPage = 0;
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }

  DataRow _matrixRow(
    Society s,
    int serial,
    Entry unit,
    List<Entry> recurringCharges,
    bool closedYear,
  ) {
    var rowTotal = 0;
    return DataRow(
      cells: [
        DataCell(Text('$serial', style: const TextStyle(color: muted))),
        DataCell(
          Text(
            unit.name,
            style: const TextStyle(
              color: blue,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
        for (final ch in recurringCharges)
          () {
            final key = _cellKey(unit.name, ch.name);
            final plan = _planCell(s, unit, ch);
            if (plan.amountPaise != null &&
                plan.state != _CellState.skipped &&
                plan.state != _CellState.remaining &&
                plan.state != _CellState.invalid) {
              rowTotal += plan.amountPaise!;
            }
            final ctrl = _cells.putIfAbsent(key, TextEditingController.new);
            if (!_isFixed(ch) && !_isVariable(ch)) {
              final checked =
                  plan.existing != null || _includedAuto.contains(key);
              return DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      value: checked,
                      onChanged: closedYear || plan.existing != null
                          ? null
                          : (v) => setState(() {
                              if (v == true) {
                                _includedAuto.add(key);
                              } else {
                                _includedAuto.remove(key);
                              }
                              _touched.add(key);
                            }),
                    ),
                    Text(
                      plan.existing != null
                          ? 'Saved'
                          : checked
                          ? 'Auto'
                          : '—',
                      style: const TextStyle(fontSize: 13, color: muted),
                    ),
                  ],
                ),
              );
            }
            final isRemaining = plan.state == _CellState.remaining;
            final isInvalid = plan.state == _CellState.invalid;
            final isEdited =
                plan.state == _CellState.newEntry ||
                plan.state == _CellState.update;
            return DataCell(
              SizedBox(
                width: 112,
                height: 36,
                child: TextField(
                  controller: ctrl,
                  enabled: !closedYear,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: isEdited ? FontWeight.w600 : FontWeight.w500,
                    color: isInvalid
                        ? Colors.redAccent
                        : isEdited
                        ? blue
                        : const Color(0xff1b2b25),
                  ),
                  decoration: InputDecoration(
                    filled: isRemaining || isEdited || isInvalid,
                    fillColor: isInvalid
                        ? const Color(0xfffef2f2)
                        : isRemaining
                        ? const Color(0xfffffbeb)
                        : isEdited
                        ? softMint.withAlpha(140)
                        : Colors.transparent,
                    prefixText: '₹ ',
                    prefixStyle: TextStyle(
                      fontSize: 13,
                      color: isRemaining ? const Color(0xffb45309) : muted,
                    ),
                    hintText: _isVariable(ch)
                        ? (paise(ch.fields['Rate'] ?? '0') > 0
                              ? ch.fields['Rate']
                              : 'Manual')
                        : '0',
                    hintStyle: TextStyle(
                      fontSize: 12.5,
                      color: isRemaining
                          ? const Color(0xffb45309)
                          : const Color(0xff9bb0a7),
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(7),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(7),
                      borderSide: isInvalid
                          ? const BorderSide(color: Colors.redAccent)
                          : isRemaining
                          ? const BorderSide(color: Color(0xfff59e0b))
                          : isEdited
                          ? const BorderSide(color: blue)
                          : const BorderSide(color: Colors.transparent),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(7),
                      borderSide: const BorderSide(color: blue, width: 1.3),
                    ),
                  ),
                  onChanged: (_) => setState(() {
                    _touched.add(key);
                    _skippedRemaining.remove(key);
                  }),
                ),
              ),
            );
          }(),
        DataCell(Text(money(rowTotal), style: bold)),
        DataCell(
          PopupMenuButton<String>(
            tooltip: 'Actions',
            onSelected: (value) {
              if (value == 'preview') {
                _tabs.animateTo(1);
              } else if (value == 'ledger') {
                go(context, Report('Member Ledger', unit: unit.name));
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'preview',
                child: Text('Open Preview & Set Remaining'),
              ),
              PopupMenuItem(
                value: 'ledger',
                child: Text('View Member Ledger'),
              ),
            ],
            child: _actionMenuIcon(),
          ),
        ),
      ],
    );
  }

  Widget _previewTab(Society s, int year) {
    final closedYear = s.closed(year);
    final recurringCharges = s
        .list(charge)
        .where((c) => !_isPeriodBased(c))
        .toList();
    final plans = _planAll(s);
    final remaining = plans
        .where((p) => p.state == _CellState.remaining)
        .toList();
    final changes = plans
        .where(
          (p) => p.state == _CellState.newEntry || p.state == _CellState.update,
        )
        .toList();
    final unchanged = plans
        .where((p) => p.state == _CellState.unchanged)
        .length;
    final invalid = plans.where((p) => p.state == _CellState.invalid).toList();
    final totalMonthly = plans
        .where(
          (p) =>
              p.amountPaise != null &&
              p.state != _CellState.remaining &&
              p.state != _CellState.skipped &&
              p.state != _CellState.invalid,
        )
        .fold<int>(0, (sum, p) => sum + p.amountPaise!);

    final remainingByCharge = <Entry, List<_PlannedCell>>{};
    for (final p in remaining) {
      remainingByCharge.putIfAbsent(p.item, () => []).add(p);
    }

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
                  spacing: 16,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Monthly Total',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                        Text(
                          money(totalMonthly),
                          style: bold.copyWith(fontSize: 20),
                        ),
                      ],
                    ),
                    Chip(
                      label: Text(
                        'New: ${changes.where((p) => p.state == _CellState.newEntry).length}',
                      ),
                    ),
                    Chip(
                      label: Text(
                        'Updates: ${changes.where((p) => p.state == _CellState.update).length}',
                      ),
                    ),
                    Chip(label: Text('Saved: $unchanged')),
                    Chip(
                      backgroundColor: remaining.isEmpty
                          ? softMint
                          : const Color(0xfffef3c7),
                      label: Text(
                        'Remaining unset: ${remaining.length}',
                        style: TextStyle(
                          color: remaining.isEmpty
                              ? blue
                              : const Color(0xffb45309),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                FilledButton.icon(
                  onPressed:
                      _busy ||
                          closedYear ||
                          invalid.isNotEmpty ||
                          changes.isEmpty
                      ? null
                      : () => _saveAllocations(s, year),
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: Text(
                    'Confirm & Save Allocations (${changes.length})',
                  ),
                ),
              ],
            ),
          ),
        ),
        if (invalid.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '${invalid.length} cell(s) have invalid amounts. Fix them in the Matrix tab.',
            style: const TextStyle(color: Colors.redAccent),
          ),
        ],
        if (remaining.isNotEmpty) ...[
          gap,
          heading('Set Remaining (${remaining.length})'),
          for (final entry in remainingByCharge.entries)
            panel(
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${entry.key.name} (${entry.key.fields['Basis']}) • ${entry.value.length} flat(s) remaining',
                      style: bold,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 190,
                          height: 40,
                          child: TextField(
                            controller: _bulkControllerFor(entry.key.name),
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: 'Amount for remaining (₹)',
                              hintText:
                                  paise(entry.key.fields['Rate'] ?? '0') > 0
                                  ? entry.key.fields['Rate']
                                  : 'Enter ₹',
                            ),
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(110, 40),
                          ),
                          onPressed: closedYear
                              ? null
                              : () => _applyRemainingForCharge(
                                  s,
                                  entry.key,
                                  _bulkControllerFor(entry.key.name).text,
                                ),
                          child: const Text('Set remaining'),
                        ),
                        if (paise(entry.key.fields['Rate'] ?? '0') > 0)
                          OutlinedButton(
                            onPressed: closedYear
                                ? null
                                : () => _applyRemainingForCharge(
                                    s,
                                    entry.key,
                                    entry.key.fields['Rate']!,
                                  ),
                            child: Text('Use ₹${entry.key.fields['Rate']}'),
                          ),
                        TextButton(
                          onPressed: closedYear
                              ? null
                              : () => _applyRemainingForCharge(
                                  s,
                                  entry.key,
                                  '',
                                  skip: true,
                                ),
                          child: const Text('Skip remaining'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Divider(),
                    for (final cell in entry.value)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 90,
                              child: Text(cell.unit.name, style: bold),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _cells.putIfAbsent(
                                  _cellKey(cell.unit.name, cell.item.name),
                                  TextEditingController.new,
                                ),
                                enabled: !closedYear,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  labelText: '${cell.item.name} (₹)',
                                ),
                                onChanged: (_) => setState(() {
                                  final k = _cellKey(
                                    cell.unit.name,
                                    cell.item.name,
                                  );
                                  _touched.add(k);
                                  _skippedRemaining.remove(k);
                                }),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
        gap,
        panel(
          LayoutBuilder(
            builder: (context, space) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: space.maxWidth),
                child: DataTable(
                  headingRowColor: const WidgetStatePropertyAll(tableHeader),
                  headingRowHeight: 46,
                  dividerThickness: 0.7,
                  headingTextStyle: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xff3e564d),
                    fontWeight: FontWeight.w600,
                  ),
                  columns: [
                    const DataColumn(label: Text('Flat No')),
                    for (final ch in recurringCharges)
                      DataColumn(label: Text(ch.name)),
                    const DataColumn(label: Text('Total')),
                  ],
                  rows: [
                    for (final unit in s.list(flat))
                      () {
                        var sum = 0;
                        return DataRow(
                          cells: [
                            DataCell(
                              Text(
                                unit.name,
                                style: const TextStyle(
                                  color: blue,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            for (final ch in recurringCharges)
                              () {
                                final p = _planCell(s, unit, ch);
                                final text = switch (p.state) {
                                  _CellState.remaining => 'Remaining',
                                  _CellState.skipped => '—',
                                  _CellState.invalid => 'Invalid',
                                  _ => money(p.amountPaise ?? 0),
                                };
                                if (p.amountPaise != null &&
                                    p.state != _CellState.remaining &&
                                    p.state != _CellState.skipped &&
                                    p.state != _CellState.invalid) {
                                  sum += p.amountPaise!;
                                }
                                final color = switch (p.state) {
                                  _CellState.remaining => const Color(
                                    0xffb45309,
                                  ),
                                  _CellState.invalid => Colors.redAccent,
                                  _CellState.newEntry ||
                                  _CellState.update => blue,
                                  _CellState.unchanged => navy,
                                  _ => muted,
                                };
                                return DataCell(
                                  Text(
                                    text,
                                    style: TextStyle(
                                      color: color,
                                      fontWeight:
                                          p.state == _CellState.newEntry ||
                                              p.state == _CellState.update ||
                                              p.state == _CellState.remaining
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                    ),
                                  ),
                                );
                              }(),
                            DataCell(Text(money(sum), style: bold)),
                          ],
                        );
                      }(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _savedTab(Society s) {
    final q = _savedQuery.trim().toLowerCase();
    final items = s
        .list(allocation)
        .where(
          (e) =>
              q.isEmpty ||
              e.fields.values.join(' ').toLowerCase().contains(q),
        )
        .toList();
    final maxPage = items.isEmpty ? 0 : (items.length - 1) ~/ _savedLimit;
    final page = _savedPage.clamp(0, maxPage);
    final visible = items.skip(page * _savedLimit).take(_savedLimit).toList();

    return ListView(
      padding: EdgeInsets.all(
        MediaQuery.sizeOf(context).width >= 760 ? 20 : 12,
      ),
      children: [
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
                        _savedSearchCtrl.clear();
                        _savedQuery = '';
                        _savedPage = 0;
                      }),
                      icon: const Icon(Icons.refresh, size: 17),
                      label: const Text('Refresh'),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        SizedBox(
                          width: 230,
                          height: 40,
                          child: TextField(
                            controller: _savedSearchCtrl,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(
                                Icons.search,
                                size: 18,
                                color: muted,
                              ),
                              hintText: 'Search records...',
                              hintStyle: TextStyle(color: muted, fontSize: 13),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            onChanged: (v) => setState(() {
                              _savedQuery = v;
                              _savedPage = 0;
                            }),
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(80, 40),
                          ),
                          onPressed: () =>
                              go(context, const Editor(allocation)),
                          icon: const Icon(Icons.add, size: 17),
                          label: const Text('Add'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(),
              if (visible.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(
                    child: Text(
                      'No saved allocations yet.',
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
                        dividerThickness: 0.7,
                        headingTextStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xff3e564d),
                        ),
                        columns: const [
                          DataColumn(label: Text('Sr. no.')),
                          DataColumn(label: Text('Flat No')),
                          DataColumn(label: Text('Charge')),
                          DataColumn(label: Text('Override Rate')),
                          DataColumn(label: Text('Period / Reason')),
                          DataColumn(label: Text('Actions')),
                        ],
                        rows: [
                          for (final (index, e) in visible.indexed)
                            DataRow(
                              cells: [
                                DataCell(
                                  Text('${page * _savedLimit + index + 1}'),
                                ),
                                DataCell(
                                  Text(
                                    e.fields['Flat'] ?? '',
                                    style: const TextStyle(
                                      color: blue,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                DataCell(Text(e.fields['Charge'] ?? '')),
                                DataCell(
                                  Text(
                                    (e.fields['Override rate'] ?? '').isEmpty
                                        ? 'Default'
                                        : '₹${e.fields['Override rate']}',
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    [
                                      if ((e.fields['Period'] ?? '').isNotEmpty)
                                        e.fields['Period']!,
                                      if ((e.fields['Reason'] ?? '').isNotEmpty)
                                        e.fields['Reason']!,
                                    ].join(' · '),
                                  ),
                                ),
                                DataCell(
                                  PopupMenuButton<String>(
                                    tooltip: 'Actions',
                                    onSelected: (value) {
                                      if (value == 'edit') {
                                        go(
                                          context,
                                          Editor(allocation, existing: e),
                                        );
                                      } else {
                                        go(context, Detail(e.id));
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Edit'),
                                      ),
                                      PopupMenuItem(
                                        value: 'view',
                                        child: Text('View Details'),
                                      ),
                                    ],
                                    child: _actionMenuIcon(),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              const Divider(),
              tablePagination(
                total: items.length,
                page: page,
                limit: _savedLimit,
                onPage: (next) => setState(() => _savedPage = next),
                onLimit: (next) => setState(() {
                  _savedLimit = next;
                  _savedPage = 0;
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
    _syncWithSociety(s);
    return frame(
      context,
      allocation,
      TabBarView(
        controller: _tabs,
        children: [
          _matrixTab(s, w.year),
          _previewTab(s, w.year),
          _savedTab(s),
        ],
      ),
      bottom: TabBar(
        controller: _tabs,
        labelColor: navy,
        unselectedLabelColor: muted,
        indicatorColor: navy,
        indicatorWeight: 2.5,
        tabs: const [
          Tab(text: 'Matrix'),
          Tab(text: 'Preview & Set Remaining'),
          Tab(text: 'Saved List'),
        ],
      ),
    );
  }
}
