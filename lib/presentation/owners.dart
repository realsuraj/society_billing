part of 'ui.dart';

const _whatsappGreen = Color(0xff1fa855);

String _safeFileSlug(String name) {
  final slug = name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return slug.isEmpty ? 'society' : slug;
}

Widget _actionMenuIcon() => Container(
  width: 34,
  height: 34,
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(8),
    border: Border.all(color: hairline),
  ),
  child: const Icon(Icons.more_vert, size: 18, color: Color(0xff344a42)),
);

Future<void> showOwnerWhatsappDialog(
  BuildContext context,
  Society society,
  Entry profile,
) => showDialog<void>(
  context: context,
  builder: (_) => _WhatsappShareDialog(
    society: society,
    profile: profile,
    hostContext: context,
  ),
);

class _WhatsappShareDialog extends StatefulWidget {
  final Society society;
  final Entry profile;
  final BuildContext hostContext;
  const _WhatsappShareDialog({
    required this.society,
    required this.profile,
    required this.hostContext,
  });

  @override
  State<_WhatsappShareDialog> createState() => _WhatsappShareDialogState();
}

class _WhatsappShareDialogState extends State<_WhatsappShareDialog> {
  late final TextEditingController _phoneCtrl = TextEditingController(
    text: widget.profile.fields['Phone'] ?? '',
  );
  late final TextEditingController _textCtrl = TextEditingController(
    text: whatsappOwnerMessage(widget.society, widget.profile),
  );

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalized = normalizeWhatsappPhone(_phoneCtrl.text);
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.share, color: _whatsappGreen),
          SizedBox(width: 8),
          Text('Share on WhatsApp'),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'WhatsApp phone number (optional)',
                  helperText: normalized.isEmpty
                      ? 'Leave blank to choose a contact in WhatsApp'
                      : 'Target: +$normalized',
                ),
                onChanged: (_) => setState(() {}),
              ),
              gap,
              TextField(
                controller: _textCtrl,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'Message preview',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.copy, size: 18),
          label: const Text('Copy'),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: _textCtrl.text));
            if (widget.hostContext.mounted) {
              message(widget.hostContext, 'Copied WhatsApp message');
            }
          },
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: _whatsappGreen),
          icon: const Icon(Icons.open_in_new, size: 18),
          label: const Text('Open WhatsApp'),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: _textCtrl.text));
            final uri = whatsappUri(_phoneCtrl.text, _textCtrl.text);
            final launched = await openExternalUrl(uri);
            if (mounted && context.mounted) Navigator.pop(context);
            if (widget.hostContext.mounted) {
              message(
                widget.hostContext,
                launched
                    ? 'Opened WhatsApp share (message also copied)'
                    : 'Message copied to clipboard; paste in WhatsApp',
              );
            }
          },
        ),
      ],
    );
  }
}

class OwnerProfilesPage extends StatefulWidget {
  final Fields filter;
  final int initialTab;
  const OwnerProfilesPage({
    this.filter = const {},
    this.initialTab = 0,
    super.key,
  });

  @override
  State<OwnerProfilesPage> createState() => _OwnerProfilesPageState();
}

class _OwnerProfilesPageState extends State<OwnerProfilesPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: 2,
    vsync: this,
    initialIndex: widget.initialTab,
  );
  String _query = '';
  String _contactFilter = 'All';
  int _page = 0;
  int _limit = 20;
  final _searchCtrl = TextEditingController();
  final _exportPathCtrl = TextEditingController();
  final _importPathCtrl = TextEditingController();
  final _importCsvCtrl = TextEditingController();
  bool _updateExisting = true;
  bool _busy = false;
  List<({int row, Fields fields, String status, String? error})>? _previewRows;
  String? _importError;
  bool _pathInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_pathInitialized) {
      _pathInitialized = true;
      final slug = _safeFileSlug(model(context).current.name);
      defaultExportPath('owner_profiles_$slug.csv').then((value) {
        if (mounted && _exportPathCtrl.text.isEmpty) {
          setState(() => _exportPathCtrl.text = value);
        }
      });
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _searchCtrl.dispose();
    _exportPathCtrl.dispose();
    _importPathCtrl.dispose();
    _importCsvCtrl.dispose();
    super.dispose();
  }

  List<Entry> _filteredOwners(Society s) {
    final q = _query.trim().toLowerCase();
    return s.list(owner).where((e) {
      if (!widget.filter.entries.every((f) => e.fields[f.key] == f.value)) {
        return false;
      }
      if (_contactFilter == 'With Phone' &&
          (e.fields['Phone'] ?? '').trim().isEmpty) {
        return false;
      }
      if (_contactFilter == 'With Joined' &&
          ownerJoined(e.fields).isEmpty) {
        return false;
      }
      if (_contactFilter == 'With Nominee' &&
          ownerNominees(e.fields).isEmpty) {
        return false;
      }
      if (q.isEmpty) return true;
      return e.fields.values.join(' ').toLowerCase().contains(q);
    }).toList();
  }

  void _buildPreview(Society s, int year) {
    try {
      final parsed = parseOwnersCsv(_importCsvCtrl.text);
      final draft = Society.read(jsonDecode(jsonEncode(s)));
      final preview =
          <({int row, Fields fields, String status, String? error})>[];
      for (var i = 0; i < parsed.length; i++) {
        final fields = parsed[i];
        final existing = _updateExisting
            ? draft
                  .list(owner)
                  .where(
                    (e) =>
                        e.fields['Flat'] == (fields['Flat'] ?? '').trim() &&
                        e.fields['Start date'] ==
                            (fields['Start date'] ?? '').trim(),
                  )
                  .firstOrNull
            : null;
        try {
          draft.apply(year, Save(owner, fields, existing?.id));
          preview.add((
            row: i + 2,
            fields: fields,
            status: existing == null ? 'New' : 'Update',
            error: null,
          ));
        } on Object catch (e) {
          final err = e is StateError
              ? e.message
              : e is FormatException
              ? e.message
              : e.toString();
          preview.add((
            row: i + 2,
            fields: fields,
            status: 'Error',
            error: err,
          ));
        }
      }
      setState(() {
        _previewRows = preview;
        _importError = null;
      });
    } on Object catch (e) {
      setState(() {
        _previewRows = null;
        _importError = e is StateError
            ? e.message
            : e is FormatException
            ? e.message
            : e.toString();
      });
    }
  }

  Future<void> _exportCsv(
    Society s, {
    required bool template,
    required bool copyOnly,
  }) async {
    final csv = template
        ? ownerTemplateCsv(sampleFlat: s.list(flat).firstOrNull?.name)
        : exportOwnersCsv(_filteredOwners(s));
    if (copyOnly) {
      await Clipboard.setData(ClipboardData(text: csv));
      if (mounted) {
        message(context, template ? 'Template CSV copied' : 'Owner CSV copied');
      }
      return;
    }
    setState(() => _busy = true);
    try {
      final slug = _safeFileSlug(s.name);
      final filename = template
          ? 'owner_profiles_template.csv'
          : 'owner_profiles_$slug.csv';
      final saved = await saveTextFile(
        filename,
        csv,
        pathOverride: template ? null : _exportPathCtrl.text,
      );
      if (mounted) {
        message(
          context,
          saved == null
              ? 'Could not write CSV file; use Copy CSV instead'
              : 'Exported to $saved',
        );
      }
    } catch (e) {
      if (mounted) message(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _commitImport() async {
    final preview = _previewRows;
    if (preview == null || preview.isEmpty) return;
    if (preview.any((r) => r.error != null)) {
      message(context, 'Fix CSV errors before importing');
      return;
    }
    final w = model(context);
    setState(() => _busy = true);
    try {
      await w.submit(
        ImportOwners([
          for (final row in preview) row.fields,
        ], updateExisting: _updateExisting),
      );
      if (mounted) {
        setState(() {
          _previewRows = null;
          _importCsvCtrl.clear();
        });
        message(context, 'Imported ${preview.length} owner profile(s)');
        _tabs.animateTo(0);
      }
    } catch (e) {
      if (mounted) message(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _profilesTab(Society s) {
    final items = _filteredOwners(s);
    final maxPage = items.isEmpty ? 0 : (items.length - 1) ~/ _limit;
    final page = _page.clamp(0, maxPage);
    final visible = items.skip(page * _limit).take(_limit).toList();
    final wide = MediaQuery.sizeOf(context).width >= 760;

    return ListView(
      padding: EdgeInsets.all(wide ? 20 : 12),
      children: [
        // Top clean action bar (matches reference layout)
        panel(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () =>
                      go(context, OwnerEditor(preset: widget.filter)),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Owner'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _tabs.animateTo(1),
                  icon: const Icon(Icons.upload_outlined, size: 18),
                  label: const Text('Import CSV'),
                ),
                if (widget.filter.isNotEmpty)
                  Text(
                    widget.filter.values.join(' • '),
                    style: const TextStyle(color: muted, fontSize: 13),
                  ),
              ],
            ),
          ),
        ),
        gap,
        // Main unified table card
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
                      children: [
                        PopupMenuButton<String>(
                          tooltip: 'Filter owners',
                          onSelected: (value) => setState(() {
                            _contactFilter = value;
                            _page = 0;
                          }),
                          itemBuilder: (_) => [
                            for (final opt in [
                              'All',
                              'With Phone',
                              'With Joined',
                              'With Nominee',
                            ])
                              PopupMenuItem(value: opt, child: Text(opt)),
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
                                  _contactFilter == 'All'
                                      ? 'Filter'
                                      : _contactFilter,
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
                            _searchCtrl.clear();
                            _query = '';
                            _contactFilter = 'All';
                            _page = 0;
                          }),
                          icon: const Icon(Icons.refresh, size: 17),
                          label: const Text('Refresh'),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: wide ? 240 : 200,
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
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            onChanged: (v) => setState(() {
                              _query = v;
                              _page = 0;
                            }),
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(80, 40),
                          ),
                          onPressed: _busy
                              ? null
                              : () => _exportCsv(
                                  s,
                                  template: false,
                                  copyOnly: false,
                                ),
                          icon: const Icon(Icons.download_outlined, size: 17),
                          label: const Text('Export'),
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
                      'No matching owner profiles.',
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
                        dataRowMinHeight: 54,
                        dataRowMaxHeight: 68,
                        horizontalMargin: 14,
                        columnSpacing: 14,
                        dividerThickness: 0.7,
                        headingTextStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xff3e564d),
                        ),
                        columns: const [
                          DataColumn(label: Text('#')),
                          DataColumn(label: Text('Flat')),
                          DataColumn(label: Text('Owner Name')),
                          DataColumn(label: Text('Joined (max 5)')),
                          DataColumn(label: Text('Nominees (max 5)')),
                          DataColumn(label: Text('Phone')),
                          DataColumn(label: Text('Email')),
                          DataColumn(label: Text('Actions')),
                        ],
                        rows: [
                          for (final (index, entry) in visible.indexed)
                            () {
                              final f = entry.fields;
                              final joined = ownerJoined(f);
                              final nominees = ownerNominees(f);
                              return DataRow(
                                cells: [
                                  DataCell(Text('${page * _limit + index + 1}')),
                                  DataCell(
                                    Text(
                                      f['Flat'] ?? '',
                                      style: const TextStyle(
                                        color: blue,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    onTap: () => go(context, Detail(entry.id)),
                                  ),
                                  DataCell(
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 180,
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            f['Name'] ?? '',
                                            overflow: TextOverflow.ellipsis,
                                            style: bold,
                                          ),
                                          Text(
                                            'From ${f['Start date'] ?? ''}',
                                            style: const TextStyle(
                                              color: muted,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    onTap: () => go(context, Detail(entry.id)),
                                  ),
                                  DataCell(
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 130,
                                      ),
                                      child: Text(
                                        joined.isEmpty
                                            ? '—'
                                            : '${joined.length}/$maxOwnerExtras · ${joined.join(', ')}',
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 130,
                                      ),
                                      child: Text(
                                        nominees.isEmpty
                                            ? '—'
                                            : '${nominees.length}/$maxOwnerExtras · ${nominees.join(', ')}',
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      (f['Phone'] ?? '').isEmpty
                                          ? '—'
                                          : f['Phone']!,
                                    ),
                                  ),
                                  DataCell(
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 150,
                                      ),
                                      child: Text(
                                        (f['Email'] ?? '').isEmpty
                                            ? '—'
                                            : f['Email']!,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: 'Share on WhatsApp',
                                          icon: const Icon(
                                            Icons.share_outlined,
                                            color: _whatsappGreen,
                                            size: 19,
                                          ),
                                          onPressed: () =>
                                              showOwnerWhatsappDialog(
                                                context,
                                                s,
                                                entry,
                                              ),
                                        ),
                                        PopupMenuButton<String>(
                                          tooltip: 'Actions',
                                          onSelected: (action) {
                                            if (action == 'edit') {
                                              go(
                                                context,
                                                OwnerEditor(existing: entry),
                                              );
                                            } else if (action == 'view') {
                                              go(context, Detail(entry.id));
                                            } else if (action == 'whatsapp') {
                                              showOwnerWhatsappDialog(
                                                context,
                                                s,
                                                entry,
                                              );
                                            }
                                          },
                                          itemBuilder: (_) => const [
                                            PopupMenuItem(
                                              value: 'edit',
                                              child: Text('Edit'),
                                            ),
                                            PopupMenuItem(
                                              value: 'whatsapp',
                                              child: Text('Share on WhatsApp'),
                                            ),
                                            PopupMenuItem(
                                              value: 'view',
                                              child: Text('View Details'),
                                            ),
                                          ],
                                          child: _actionMenuIcon(),
                                        ),
                                      ],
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

  Widget _importExportTab(Society s, int year) {
    final closedYear = s.closed(year);
    final preview = _previewRows;
    final errorCount = preview?.where((r) => r.error != null).length ?? 0;
    final csvPreview = exportOwnersCsv(_filteredOwners(s));
    return body([
      panel(
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Export Owner Profiles (CSV)', style: bold.copyWith(fontSize: 16)),
              const SizedBox(height: 6),
              Text(
                'Exports ${_filteredOwners(s).length} profile(s) with Name, Flat, Start date, Phone, Email, Address, Occupation, Joined owner 1–5, and Nominee 1–5.',
                style: const TextStyle(color: muted, fontSize: 13),
              ),
              if (supportsFilePaths) ...[
                gap,
                TextField(
                  controller: _exportPathCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Export file path (.csv)',
                  ),
                ),
              ],
              gap,
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _exportCsv(s, template: false, copyOnly: false),
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: Text(
                      supportsFilePaths ? 'Export CSV File' : 'Download CSV',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _exportCsv(s, template: false, copyOnly: true),
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Copy CSV'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _exportCsv(s, template: true, copyOnly: false),
                    icon: const Icon(Icons.description_outlined, size: 18),
                    label: const Text('Export Template'),
                  ),
                ],
              ),
              gap,
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Preview CSV content'),
                children: [
                  SelectableText(
                    csvPreview,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      gap,
      panel(
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Import Owner Profiles (CSV)', style: bold.copyWith(fontSize: 16)),
              const SizedBox(height: 6),
              if (closedYear)
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Financial year is closed. Switch to an open year to import.',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Update existing owners'),
                subtitle: const Text('Matches by Flat and Start date'),
                value: _updateExisting,
                onChanged: (value) => setState(() {
                  _updateExisting = value;
                  _previewRows = null;
                }),
              ),
              if (supportsFilePaths) ...[
                gap,
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _importPathCtrl,
                        decoration: const InputDecoration(
                          labelText: 'CSV file path',
                          hintText: r'C:\path\to\owners.csv',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              try {
                                final text = await readTextFile(
                                  _importPathCtrl.text,
                                );
                                if (text != null && mounted) {
                                  _importCsvCtrl.text = text;
                                  _buildPreview(s, year);
                                }
                              } catch (e) {
                                if (mounted) message(context, e);
                              }
                            },
                      child: const Text('Load Path'),
                    ),
                  ],
                ),
              ],
              gap,
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () async {
                            final text = await pickTextFile();
                            if (text != null && mounted) {
                              _importCsvCtrl.text = text;
                              _buildPreview(s, year);
                            }
                          },
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: const Text('Choose CSV File'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      _importCsvCtrl.text = ownerTemplateCsv(
                        sampleFlat: s.list(flat).firstOrNull?.name,
                      );
                      setState(() {
                        _previewRows = null;
                        _importError = null;
                      });
                    },
                    icon: const Icon(Icons.table_chart_outlined, size: 18),
                    label: const Text('Load Template'),
                  ),
                ],
              ),
              gap,
              TextField(
                controller: _importCsvCtrl,
                maxLines: 7,
                decoration: const InputDecoration(
                  labelText: 'Paste CSV data',
                  alignLabelWithHint: true,
                  helperMaxLines: 3,
                  helperText:
                      'Required: Name, Flat, Start date. Optional: Phone, Email, Address, Occupation, Joined owner 1–5, Nominee 1–5.',
                ),
                onChanged: (_) => setState(() {
                  _previewRows = null;
                  _importError = null;
                }),
              ),
              gap,
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _buildPreview(s, year),
                    icon: const Icon(Icons.preview, size: 18),
                    label: const Text('Preview Import'),
                  ),
                  FilledButton.icon(
                    onPressed:
                        _busy ||
                            closedYear ||
                            preview == null ||
                            preview.isEmpty ||
                            errorCount > 0
                        ? null
                        : _commitImport,
                    icon: const Icon(Icons.check, size: 18),
                    label: Text(
                      preview == null
                          ? 'Import Owners'
                          : 'Import ${preview.length} Owner(s)',
                    ),
                  ),
                ],
              ),
              if (_importError != null) ...[
                gap,
                Text(
                  _importError!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ],
              if (preview != null) ...[
                gap,
                Text(
                  errorCount == 0
                      ? 'Preview OK: ${preview.length} row(s) ready to import.'
                      : '$errorCount row(s) have errors. Fix them before importing.',
                  style: TextStyle(
                    color: errorCount == 0 ? green : Colors.redAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                for (final row in preview)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      row.error == null
                          ? (row.status == 'Update'
                                ? Icons.sync
                                : Icons.add_circle_outline)
                          : Icons.error_outline,
                      color: row.error == null ? green : Colors.redAccent,
                    ),
                    title: Text(
                      'Row ${row.row}: ${row.fields['Flat'] ?? '?'} • ${row.fields['Name'] ?? '?'}',
                    ),
                    subtitle: Text(
                      row.error ??
                          '${row.status} • Joined ${ownerJoined(row.fields).length}/$maxOwnerExtras • Nominees ${ownerNominees(row.fields).length}/$maxOwnerExtras',
                      style: TextStyle(
                        color: row.error == null ? muted : Colors.redAccent,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final w = model(context);
    final s = w.current;
    return frame(
      context,
      owner,
      TabBarView(
        controller: _tabs,
        children: [_profilesTab(s), _importExportTab(s, w.year)],
      ),
      bottom: TabBar(
        controller: _tabs,
        labelColor: navy,
        unselectedLabelColor: muted,
        indicatorColor: navy,
        indicatorWeight: 2.5,
        tabs: const [
          Tab(text: 'Profiles'),
          Tab(text: 'Import / Export'),
        ],
      ),
    );
  }
}

class OwnerEditor extends StatefulWidget {
  final Entry? existing;
  final Fields preset;
  const OwnerEditor({this.existing, this.preset = const {}, super.key});

  @override
  State<OwnerEditor> createState() => _OwnerEditorState();
}

class _OwnerEditorState extends State<OwnerEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _address;
  late final TextEditingController _occupation;
  late final List<TextEditingController> _joined;
  late final List<TextEditingController> _nominees;
  late String _flat;
  late String _startDate;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final f = {...?widget.existing?.fields, ...widget.preset};
    _name = TextEditingController(text: f['Name'] ?? '');
    _phone = TextEditingController(text: f['Phone'] ?? '');
    _email = TextEditingController(text: f['Email'] ?? '');
    _address = TextEditingController(text: f['Address'] ?? '');
    _occupation = TextEditingController(text: f['Occupation'] ?? '');
    _flat = f['Flat'] ?? '';
    _startDate = f['Start date'] ?? iso(DateTime.now());
    _joined = [
      for (final value in ownerJoined(f)) TextEditingController(text: value),
    ];
    _nominees = [
      for (final value in ownerNominees(f)) TextEditingController(text: value),
    ];
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _occupation.dispose();
    for (final c in _joined) {
      c.dispose();
    }
    for (final c in _nominees) {
      c.dispose();
    }
    super.dispose();
  }

  Fields _collectFields() {
    final fields = <String, String>{
      'Name': _name.text.trim(),
      'Flat': _flat.trim(),
      'Start date': _startDate.trim(),
      'Phone': _phone.text.trim(),
      'Email': _email.text.trim(),
      'Address': _address.text.trim(),
      'Occupation': _occupation.text.trim(),
    };
    final joinedValues = _joined
        .map((c) => c.text.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    for (var i = 0; i < joinedValues.length; i++) {
      fields['Joined owner ${i + 1}'] = joinedValues[i];
    }
    final nomineeValues = _nominees
        .map((c) => c.text.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    for (var i = 0; i < nomineeValues.length; i++) {
      fields['Nominee ${i + 1}'] = nomineeValues[i];
    }
    return fields;
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final w = model(context);
    setState(() => _busy = true);
    try {
      await w.submit(Save(owner, _collectFields(), widget.existing?.id));
      if (mounted) {
        message(context, 'Owner profile saved');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) message(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _multiListSection({
    required String title,
    required String singular,
    required List<TextEditingController> controllers,
  }) => box(
    Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$title (${controllers.length}/$maxOwnerExtras)',
                  style: bold.copyWith(fontSize: 15),
                ),
              ),
              OutlinedButton.icon(
                onPressed: controllers.length >= maxOwnerExtras
                    ? null
                    : () => setState(
                        () => controllers.add(TextEditingController()),
                      ),
                icon: const Icon(Icons.add, size: 18),
                label: Text(
                  controllers.length >= maxOwnerExtras
                      ? 'Max $maxOwnerExtras reached'
                      : 'Add $singular',
                ),
              ),
            ],
          ),
          if (controllers.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'No $title added (optional, max $maxOwnerExtras).',
                style: const TextStyle(color: muted, fontSize: 13),
              ),
            ),
          for (var i = 0; i < controllers.length; i++) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: controllers[i],
                    decoration: InputDecoration(
                      labelText: '$singular ${i + 1}',
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove $singular ${i + 1}',
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.redAccent,
                  ),
                  onPressed: () {
                    setState(() {
                      final removed = controllers.removeAt(i);
                      removed.dispose();
                    });
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = model(context).current;
    final flats = s.list(flat).map((e) => e.link).toSet().toList();
    final isEditing = widget.existing != null;
    if (_flat.isEmpty && flats.isNotEmpty) _flat = flats.first;
    return frame(
      context,
      isEditing ? 'Edit Owner Profile' : 'Add Owner Profile',
      Form(
        key: _form,
        child: body([
          panel(
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'Name *'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  gap,
                  if (flats.isEmpty)
                    OutlinedButton.icon(
                      onPressed: () => open(context, flat),
                      icon: const Icon(Icons.add),
                      label: const Text('Set up Flat Details first'),
                    )
                  else
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: flats.contains(_flat) ? _flat : null,
                      decoration: const InputDecoration(labelText: 'Flat *'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                      items: [
                        for (final value in flats)
                          DropdownMenuItem(value: value, child: Text(value)),
                      ],
                      onChanged: isEditing
                          ? null
                          : (v) => setState(() => _flat = v!),
                    ),
                  gap,
                  TextFormField(
                    key: ValueKey('owner_start_$_startDate'),
                    initialValue: _startDate,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Start date *',
                      suffixIcon: Icon(Icons.calendar_today_outlined),
                    ),
                    onTap: isEditing
                        ? null
                        : () async {
                            final picked = await showDatePicker(
                              context: context,
                              firstDate: DateTime(1900),
                              lastDate: DateTime(2202),
                              initialDate:
                                  DateTime.tryParse(_startDate) ??
                                  DateTime.now(),
                            );
                            if (picked != null) {
                              setState(() => _startDate = iso(picked));
                            }
                          },
                  ),
                  gap,
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone No'),
                    validator: (v) {
                      final value = (v ?? '').trim();
                      if (value.isEmpty) return null;
                      final digits = value.replaceAll(RegExp(r'\D'), '');
                      if (!RegExp(r'^[0-9+\-\s()]+$').hasMatch(value) ||
                          digits.length < 7 ||
                          digits.length > 15) {
                        return 'Enter a valid phone number';
                      }
                      return null;
                    },
                  ),
                  gap,
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email ID'),
                    validator: (v) {
                      final value = (v ?? '').trim();
                      if (value.isEmpty) return null;
                      if (!RegExp(
                        r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                      ).hasMatch(value)) {
                        return 'Enter a valid email address';
                      }
                      return null;
                    },
                  ),
                  gap,
                  _multiListSection(
                    title: 'Joined Owners',
                    singular: 'Joined owner',
                    controllers: _joined,
                  ),
                  _multiListSection(
                    title: 'Nominees',
                    singular: 'Nominee',
                    controllers: _nominees,
                  ),
                  TextFormField(
                    controller: _address,
                    decoration: const InputDecoration(labelText: 'Address'),
                  ),
                  gap,
                  TextFormField(
                    controller: _occupation,
                    decoration: const InputDecoration(labelText: 'Occupation'),
                  ),
                  gap,
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        onPressed: _busy || flats.isEmpty ? null : _save,
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: const Text('Save Owner Profile'),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _whatsappGreen,
                        ),
                        onPressed: () {
                          final previewEntry = Entry(
                            widget.existing?.id ?? 0,
                            owner,
                            _collectFields(),
                          );
                          showOwnerWhatsappDialog(context, s, previewEntry);
                        },
                        icon: const Icon(Icons.share, size: 18),
                        label: const Text('Share on WhatsApp'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
