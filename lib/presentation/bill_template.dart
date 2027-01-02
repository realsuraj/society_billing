part of 'ui.dart';

const _billSlate = Color(0xffb4c6e7);
const _billSlateInk = Color(0xff1e2d40);
final _billPdfSlate = PdfColor.fromHex('#b4c6e7');
final _billPdfBorder = PdfColor.fromHex('#8fa6c8');
final _billPdfMuted = PdfColor.fromHex('#475569');

String _pdfSafe(String value) => value
    .replaceAll('\u2022', '|')
    .replaceAll('\u2013', '-')
    .replaceAll('\u2014', '-')
    .replaceAll('\u20b9', 'INR ')
    .replaceAll('\u2018', "'")
    .replaceAll('\u2019', "'")
    .replaceAll('\u201c', '"')
    .replaceAll('\u201d', '"')
    .replaceAll('\u00a0', ' ')
    .replaceAll(RegExp(r'[^\x20-\x7E\r\n]'), '');

String _fmtBillDate(String isoDate) {
  final parsed = DateTime.tryParse(isoDate);
  if (parsed == null) return isoDate;
  return DateFormat('dd-MM-yyyy').format(parsed);
}

String _fmtBillNum(int paiseAmount, {bool dashIfZero = false}) {
  if (paiseAmount == 0 && dashIfZero) return '-';
  final negative = paiseAmount < 0;
  final absVal = paiseAmount.abs();
  final whole = NumberFormat.decimalPattern('en_IN').format(absVal ~/ 100);
  final frac = absVal % 100;
  final body = frac == 0
      ? whole
      : '$whole.${frac.toString().padLeft(2, '0')}';
  return negative ? '-$body' : body;
}

String _fmtPeriodLabel(Voucher v) {
  final raw = (v.details['periods'] ?? '').trim();
  final parts = raw.isEmpty
      ? [v.date.substring(0, 7)]
      : raw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  DateTime? parsePeriod(String p) => DateTime.tryParse('$p-01');
  final first = parsePeriod(parts.first);
  final last = parsePeriod(parts.last);
  if (first == null || last == null) return v.date;
  if (parts.length == 1) {
    return DateFormat('MMMM yyyy').format(first);
  }
  if (first.year == last.year) {
    return '${DateFormat('MMM').format(first)} To ${DateFormat('MMM yyyy').format(last)}';
  }
  return '${DateFormat('MMM yyyy').format(first)} To ${DateFormat('MMM yyyy').format(last)}';
}

class _BillViewData {
  final String societyName;
  final String societyAddress;
  final String societyReg;
  final String periodLabel;
  final String ownerDisplay;
  final String flatNo;
  final String billNo;
  final String billDate;
  final String dueDate;
  final String unitType;
  final String usage;
  final String billCycle;
  final String area;
  final List<(String name, int amount)> charges;
  final int interest;
  final int subTotal;
  final int totalBillAmount;
  final int previousArrears;
  final int interestArrears;
  final int advance;
  final int netPrevious;
  final int netPayable;
  final List<(String date, String bank, int amount)> receipts;
  final List<String> bankLines;
  final String customMessage;
  final bool reversed;

  const _BillViewData({
    required this.societyName,
    required this.societyAddress,
    required this.societyReg,
    required this.periodLabel,
    required this.ownerDisplay,
    required this.flatNo,
    required this.billNo,
    required this.billDate,
    required this.dueDate,
    required this.unitType,
    required this.usage,
    required this.billCycle,
    required this.area,
    required this.charges,
    required this.interest,
    required this.subTotal,
    required this.totalBillAmount,
    required this.previousArrears,
    required this.interestArrears,
    required this.advance,
    required this.netPrevious,
    required this.netPayable,
    required this.receipts,
    required this.bankLines,
    required this.customMessage,
    required this.reversed,
  });

  factory _BillViewData.from(Society s, Voucher v, {String? asOf}) {
    final profile = s.list('Society Profile').firstOrNull?.fields ?? const {};
    final societyName =
        v.details['society'] ?? profile['Name'] ?? s.name;
    final societyAddress = [
      profile['Address'] ?? '',
      profile['City'] ?? '',
    ].where((p) => p.trim().isNotEmpty).join(', ');
    final societyReg = (profile['Registration'] ?? '').trim();

    final ownerEntry = s.ownerAt(v.unit, v.date);
    final ownerNames = <String>[
      if (ownerEntry != null) ownerEntry.name else (v.details['owner'] ?? ''),
      if (ownerEntry != null) ...ownerJoined(ownerEntry.fields),
    ].where((n) => n.trim().isNotEmpty).toList();
    final ownerDisplay = ownerNames.isEmpty
        ? v.unit
        : ownerNames.join(' | ');

    final flatEntry = s.list(flat).where((e) => e.name == v.unit).firstOrNull;
    final usage = (flatEntry?.fields['Usage'] ?? 'Residential').trim();
    final area = (flatEntry?.fields['Area'] ?? '').trim();

    var billCycle = 'Monthly';
    var customMessage = '';
    final policyRaw = v.details['policy'];
    if (policyRaw != null && policyRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(policyRaw) as Map<String, dynamic>;
        billCycle = (decoded['Frequency'] ?? 'Monthly').toString();
        customMessage = (decoded['Message'] ?? '').toString().trim();
      } catch (_) {}
    } else {
      final cfg = s.list(policy).firstOrNull?.fields;
      billCycle = cfg?['Frequency'] ?? 'Monthly';
      customMessage = (cfg?['Message'] ?? '').trim();
    }

    final charges = <(String, int)>[
      for (final entry in v.lines.entries)
        if (entry.key != debt) (entry.key, -entry.value),
    ];
    final subTotal = v.amount;
    final rows = s.books(v.year, asOf: asOf);
    final interest = rows
        .where((r) => r.invoice == v.number && r.type.endsWith('Note'))
        .fold<int>(0, (sum, r) => sum + (r.lines[debt] ?? 0));
    final totalBillAmount = subTotal + interest;

    final opening = s.openingFor(v.year, v.unit);
    final otherPriorNet = rows
        .where(
          (r) =>
              r.unit == v.unit &&
              r.type != 'Opening' &&
              r.number < v.number,
        )
        .fold<int>(0, (sum, r) => sum + (r.lines[debt] ?? 0));
    final previousArrears =
        opening.principal + (otherPriorNet > 0 ? otherPriorNet : 0);
    final interestArrears = opening.interest;
    final advance =
        opening.advance + (otherPriorNet < 0 ? -otherPriorNet : 0);
    final netPrevious = previousArrears + interestArrears - advance;
    final netPayable = totalBillAmount + netPrevious;

    final reversed = rows.any((r) => r.reverses(v));
    final receiptRows = <(String, String, int)>[];
    for (final r in rows) {
      if (r.type != 'Receipt') continue;
      if (rows.any((rev) => rev.reverses(r))) continue;
      final applied = -r.appliedTo(v.number);
      if (applied <= 0) continue;
      final bank = r.lines.entries
              .where((e) => e.key != debt && e.value > 0)
              .firstOrNull
              ?.key ??
          'Cash';
      receiptRows.add((_fmtBillDate(r.date), bank, applied));
    }

    final bankLines = <String>[];
    final banks = s.list('Bank Accounts');
    for (var i = 0; i < banks.length; i++) {
      final f = banks[i].fields;
      final branch = (f['Branch'] ?? '').trim();
      final notes = (f['Notes'] ?? '').trim();
      final parts = <String>[
        banks[i].name,
        if (branch.isNotEmpty) '($branch)',
        if (notes.isNotEmpty) notes,
      ];
      bankLines.add('${i + 1}) ${parts.join(' ')}');
    }

    return _BillViewData(
      societyName: societyName,
      societyAddress: societyAddress,
      societyReg: societyReg,
      periodLabel: _fmtPeriodLabel(v),
      ownerDisplay: ownerDisplay,
      flatNo: v.unit,
      billNo: '${v.number}',
      billDate: _fmtBillDate(v.date),
      dueDate: _fmtBillDate(v.details['due'] ?? v.date),
      unitType: 'Flat',
      usage: usage.isEmpty ? 'Residential' : usage,
      billCycle: billCycle,
      area: area,
      charges: charges,
      interest: interest,
      subTotal: subTotal,
      totalBillAmount: totalBillAmount,
      previousArrears: previousArrears,
      interestArrears: interestArrears,
      advance: advance,
      netPrevious: netPrevious,
      netPayable: netPayable,
      receipts: receiptRows,
      bankLines: bankLines,
      customMessage: customMessage,
      reversed: reversed,
    );
  }

  List<String> get notes => [
    '1) Payment by Cheque in Favour of "$societyName". Mention your Name & Flat No behind the Cheque.',
    '2) If you are paying by cheque then the due date will be 5 days prior to due date mentioned on this Bill. This allows us to ensure that the cheque is cleared before the due date mentioned on this Bill.',
    '3) Any discrepancy in the bill should be reported immediately.',
    '4) This is a computer-generated Bill that need not be signed or require a seal.',
    '5) Members making NEFT or IMPS transfer should WhatsApp the transaction ID to Society Group.${customMessage.isEmpty ? '' : '\n$customMessage'}',
    bankLines.isEmpty
        ? '6) Bank Details : Configure society bank accounts under Banking.'
        : '6) Bank Details :\n${bankLines.join('\n')}',
  ];
}

pw.Page buildBillPdfPage(Society s, Voucher v, {String? asOf}) {
  final d = _BillViewData.from(s, v, asOf: asOf);
  pw.Widget slateHeader(List<pw.Widget> children) => pw.Container(
    color: _billPdfSlate,
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    child: pw.Row(children: children),
  );

  return pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(26),
    build: (_) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Text(
          _pdfSafe(d.societyName),
          style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
        ),
        if (d.societyAddress.isNotEmpty || d.societyReg.isNotEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 2),
            child: pw.Text(
              _pdfSafe(
                [
                  if (d.societyAddress.isNotEmpty) d.societyAddress,
                  if (d.societyReg.isNotEmpty) 'Reg: ${d.societyReg}',
                ].join('  |  '),
              ),
              style: pw.TextStyle(fontSize: 8.5, color: _billPdfMuted),
            ),
          ),
        pw.SizedBox(height: 6),
        pw.Text(
          'Maintenance Bill Cum Receipt',
          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(
          _pdfSafe('For the period of ${d.periodLabel}'),
          style: const pw.TextStyle(fontSize: 9.5),
        ),
        pw.SizedBox(height: 6),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: pw.Text(
                _pdfSafe('${d.ownerDisplay}  (Flat ${d.flatNo})'),
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.Text(
              _pdfSafe(
                'Bill #${d.billNo}  |  Date: ${d.billDate}${d.reversed ? '  |  REVERSED' : ''}',
              ),
              style: const pw.TextStyle(fontSize: 8.5),
            ),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _billPdfBorder, width: 0.7),
          ),
          child: pw.Column(
            children: [
              slateHeader([
                pw.Expanded(
                  child: pw.Text(
                    'Type',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    'Usage',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    'Bill Cycle',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    'Due Date',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ]),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 4,
                ),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        d.unitType,
                        style: const pw.TextStyle(fontSize: 8.5),
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Text(
                        d.usage,
                        style: const pw.TextStyle(fontSize: 8.5),
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Text(
                        d.billCycle,
                        style: const pw.TextStyle(fontSize: 8.5),
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Text(
                        d.dueDate,
                        style: const pw.TextStyle(fontSize: 8.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Text(
          'Summary of Charge',
          style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 3),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // Left column: Charges + Totals + Arrears + Receipt
            pw.Expanded(
              flex: 6,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Container(
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: _billPdfBorder, width: 0.7),
                    ),
                    child: pw.Column(
                      children: [
                        slateHeader([
                          pw.Expanded(
                            child: pw.Text(
                              'Charges Name',
                              style: pw.TextStyle(
                                fontSize: 8.5,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                          pw.Text(
                            'Amount',
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ]),
                        for (final (name, amount) in d.charges)
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3.5,
                            ),
                            decoration: pw.BoxDecoration(
                              border: pw.Border(
                                bottom: pw.BorderSide(
                                  color: PdfColor.fromHex('#e2e8f0'),
                                  width: 0.5,
                                ),
                              ),
                            ),
                            child: pw.Row(
                              children: [
                                pw.Expanded(
                                  child: pw.Text(
                                    _pdfSafe(name),
                                    style: const pw.TextStyle(fontSize: 8.5),
                                  ),
                                ),
                                pw.Text(
                                  _fmtBillNum(amount, dashIfZero: true),
                                  style: const pw.TextStyle(fontSize: 8.5),
                                ),
                              ],
                            ),
                          ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3.5,
                          ),
                          child: pw.Row(
                            children: [
                              pw.Expanded(
                                child: pw.Text(
                                  'Interest',
                                  style: const pw.TextStyle(fontSize: 8.5),
                                ),
                              ),
                              pw.Text(
                                _fmtBillNum(d.interest, dashIfZero: true),
                                style: const pw.TextStyle(fontSize: 8.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 6),
                    child: pw.Column(
                      children: [
                        _pdfTotalLine('Sub Total', _fmtBillNum(d.subTotal)),
                        _pdfTotalLine(
                          'Total Bill Amount',
                          _fmtBillNum(d.totalBillAmount),
                        ),
                        _pdfTotalLine(
                          'Previous Arrears / (Advance)',
                          _fmtBillNum(d.netPrevious, dashIfZero: true),
                        ),
                        pw.Divider(thickness: 0.8),
                        _pdfTotalLine(
                          'Net Payable',
                          _fmtBillNum(d.netPayable),
                          bold: true,
                        ),
                        pw.Divider(thickness: 1.4),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  _pdfTotalLine(
                    'Previous Arrears',
                    _fmtBillNum(d.previousArrears, dashIfZero: true),
                    pad: 6,
                  ),
                  _pdfTotalLine(
                    'Interest Arrears',
                    _fmtBillNum(d.interestArrears, dashIfZero: true),
                    pad: 6,
                  ),
                  _pdfTotalLine(
                    'Advance',
                    _fmtBillNum(d.advance, dashIfZero: true),
                    pad: 6,
                  ),
                  pw.SizedBox(height: 10),
                  pw.Text(
                    'RECEIPT - RECEIVED WITH THANKS',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Container(
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: _billPdfBorder, width: 0.7),
                    ),
                    child: pw.Column(
                      children: [
                        slateHeader([
                          pw.Expanded(
                            flex: 2,
                            child: pw.Text(
                              'Date',
                              style: pw.TextStyle(
                                fontSize: 8.2,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                          pw.Expanded(
                            flex: 3,
                            child: pw.Text(
                              'Bank Name',
                              style: pw.TextStyle(
                                fontSize: 8.2,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                          pw.Text(
                            'Amount',
                            style: pw.TextStyle(
                              fontSize: 8.2,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ]),
                        if (d.receipts.isEmpty)
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(6),
                            child: pw.Text(
                              '-',
                              style: pw.TextStyle(
                                fontSize: 8.2,
                                color: _billPdfMuted,
                              ),
                            ),
                          )
                        else
                          for (final (date, bank, amount) in d.receipts)
                            pw.Padding(
                              padding: const pw.EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3.5,
                              ),
                              child: pw.Row(
                                children: [
                                  pw.Expanded(
                                    flex: 2,
                                    child: pw.Text(
                                      date,
                                      style: const pw.TextStyle(fontSize: 8.2),
                                    ),
                                  ),
                                  pw.Expanded(
                                    flex: 3,
                                    child: pw.Text(
                                      _pdfSafe(bank),
                                      style: const pw.TextStyle(fontSize: 8.2),
                                    ),
                                  ),
                                  pw.Text(
                                    _fmtBillNum(amount),
                                    style: const pw.TextStyle(fontSize: 8.2),
                                  ),
                                ],
                              ),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(width: 14),
            // Right column: Notes & Bank Details
            pw.Expanded(
              flex: 5,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Note',
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 5),
                  for (final note in d.notes)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 6),
                      child: pw.Text(
                        _pdfSafe(note),
                        style: const pw.TextStyle(
                          fontSize: 7.8,
                          lineSpacing: 1.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        pw.Spacer(),
        pw.Text(
          'Amounts in INR  |  Flat ${d.flatNo}${d.area.isEmpty ? '' : '  |  Area ${d.area} sq ft'}',
          style: pw.TextStyle(fontSize: 7.5, color: _billPdfMuted),
        ),
      ],
    ),
  );
}

pw.Widget _pdfTotalLine(
  String label,
  String value, {
  bool bold = false,
  double pad = 0,
}) => pw.Padding(
  padding: pw.EdgeInsets.symmetric(horizontal: pad, vertical: 2),
  child: pw.Row(
    children: [
      pw.Expanded(
        child: pw.Text(
          label,
          textAlign: pw.TextAlign.right,
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ),
      pw.SizedBox(width: 16),
      pw.SizedBox(
        width: 58,
        child: pw.Text(
          value,
          textAlign: pw.TextAlign.right,
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ),
    ],
  ),
);

class MaintenanceBillPreview extends StatelessWidget {
  final Society society;
  final Voucher bill;
  final String? asOf;
  const MaintenanceBillPreview(
    this.society,
    this.bill, {
    this.asOf,
    super.key,
  });

  Widget _slateBar(List<Widget> children) => Container(
    color: _billSlate,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    child: Row(children: children),
  );

  Widget _totalRow(String label, String value, {bool isBold = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 13,
                  color: _billSlateInk,
                  fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 18),
            SizedBox(
              width: 82,
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 13,
                  color: _billSlateInk,
                  fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final d = _BillViewData.from(society, bill, asOf: asOf);
    return panel(
      Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              d.societyName,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _billSlateInk,
              ),
            ),
            if (d.societyAddress.isNotEmpty || d.societyReg.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  [
                    if (d.societyAddress.isNotEmpty) d.societyAddress,
                    if (d.societyReg.isNotEmpty) 'Reg: ${d.societyReg}',
                  ].join('  |  '),
                  style: const TextStyle(fontSize: 12.5, color: muted),
                ),
              ),
            const SizedBox(height: 10),
            const Text(
              'Maintenance Bill Cum Receipt',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _billSlateInk,
              ),
            ),
            Text(
              'For the period of ${d.periodLabel}',
              style: const TextStyle(fontSize: 13, color: _billSlateInk),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  '${d.ownerDisplay}  (Flat ${d.flatNo})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _billSlateInk,
                  ),
                ),
                Text(
                  'Bill #${d.billNo}  •  Date: ${d.billDate}${d.reversed ? '  •  REVERSED' : ''}',
                  style: const TextStyle(fontSize: 12.5, color: muted),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xff9eb3d1)),
              ),
              child: Column(
                children: [
                  _slateBar(const [
                    Expanded(
                      child: Text(
                        'Type',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _billSlateInk,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Usage',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _billSlateInk,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Bill Cycle',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _billSlateInk,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Due Date',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _billSlateInk,
                        ),
                      ),
                    ),
                  ]),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text(d.unitType)),
                        Expanded(child: Text(d.usage)),
                        Expanded(child: Text(d.billCycle)),
                        Expanded(child: Text(d.dueDate)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Summary of Charge',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: _billSlateInk,
              ),
            ),
            const SizedBox(height: 6),
            LayoutBuilder(
              builder: (context, size) {
                final chargesColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xff9eb3d1)),
                      ),
                      child: Column(
                        children: [
                          _slateBar(const [
                            Expanded(
                              child: Text(
                                'Charges Name',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: _billSlateInk,
                                ),
                              ),
                            ),
                            Text(
                              'Amount',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _billSlateInk,
                              ),
                            ),
                          ]),
                          for (final (name, amount) in d.charges)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: Color(0xffe6ecf5)),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(child: Text(name)),
                                  Text(_fmtBillNum(amount, dashIfZero: true)),
                                ],
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            child: Row(
                              children: [
                                const Expanded(child: Text('Interest')),
                                Text(_fmtBillNum(d.interest, dashIfZero: true)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    _totalRow('Sub Total', _fmtBillNum(d.subTotal)),
                    _totalRow(
                      'Total Bill Amount',
                      _fmtBillNum(d.totalBillAmount),
                    ),
                    _totalRow(
                      'Previous Arrears / (Advance)',
                      _fmtBillNum(d.netPrevious, dashIfZero: true),
                    ),
                    const Divider(color: Color(0xff9eb3d1)),
                    _totalRow(
                      'Net Payable',
                      _fmtBillNum(d.netPayable),
                      isBold: true,
                    ),
                    const Divider(color: _billSlateInk, thickness: 1.5),
                    const SizedBox(height: 6),
                    _totalRow(
                      'Previous Arrears',
                      _fmtBillNum(d.previousArrears, dashIfZero: true),
                    ),
                    _totalRow(
                      'Interest Arrears',
                      _fmtBillNum(d.interestArrears, dashIfZero: true),
                    ),
                    _totalRow(
                      'Advance',
                      _fmtBillNum(d.advance, dashIfZero: true),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'RECEIPT - RECEIVED WITH THANKS',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: _billSlateInk,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xff9eb3d1)),
                      ),
                      child: Column(
                        children: [
                          _slateBar(const [
                            Expanded(
                              flex: 2,
                              child: Text(
                                'Date',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: _billSlateInk,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                'Bank Name',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: _billSlateInk,
                                ),
                              ),
                            ),
                            Text(
                              'Amount',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _billSlateInk,
                              ),
                            ),
                          ]),
                          if (d.receipts.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(10),
                              child: Text('-', style: TextStyle(color: muted)),
                            )
                          else
                            for (final (date, bank, amount) in d.receipts)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(flex: 2, child: Text(date)),
                                    Expanded(flex: 3, child: Text(bank)),
                                    Text(_fmtBillNum(amount)),
                                  ],
                                ),
                              ),
                        ],
                      ),
                    ),
                  ],
                );
                final notesColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Note',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: _billSlateInk,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final note in d.notes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          note,
                          style: const TextStyle(
                            fontSize: 12.2,
                            color: _billSlateInk,
                            height: 1.4,
                          ),
                        ),
                      ),
                  ],
                );
                if (size.maxWidth >= 680) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: chargesColumn),
                      const SizedBox(width: 20),
                      Expanded(flex: 5, child: notesColumn),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [chargesColumn, gap, notesColumn],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
