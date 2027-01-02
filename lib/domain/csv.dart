import 'operations.dart';
import 'society.dart';

const maxOwnerExtras = 5;

const ownerCsvHeaders = [
  'Name',
  'Flat',
  'Start date',
  'Phone',
  'Email',
  'Address',
  'Occupation',
  'Joined owner 1',
  'Joined owner 2',
  'Joined owner 3',
  'Joined owner 4',
  'Joined owner 5',
  'Nominee 1',
  'Nominee 2',
  'Nominee 3',
  'Nominee 4',
  'Nominee 5',
];

String escapeCsvCell(String value) {
  if (value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r')) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

String encodeCsv(List<List<String>> rows) =>
    rows.map((row) => row.map(escapeCsvCell).join(',')).join('\r\n');

List<List<String>> parseCsv(String input) {
  final text = input.startsWith('\uFEFF') ? input.substring(1) : input;
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;

  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
      continue;
    }
    if (ch == '"') {
      require(cell.isEmpty, 'Unexpected quote inside unquoted CSV field');
      inQuotes = true;
    } else if (ch == ',') {
      row.add(cell.toString().trim());
      cell.clear();
    } else if (ch == '\r' || ch == '\n') {
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString().trim());
      cell.clear();
      if (row.any((value) => value.isNotEmpty)) rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }
  require(!inQuotes, 'Unclosed quote in CSV input');
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString().trim());
    if (row.any((value) => value.isNotEmpty)) rows.add(row);
  }
  return rows;
}

String exportOwnersCsv(List<Entry> owners) {
  final rows = <List<String>>[
    ownerCsvHeaders,
    for (final entry in owners)
      [for (final header in ownerCsvHeaders) entry.fields[header] ?? ''],
  ];
  return encodeCsv(rows);
}

String ownerTemplateCsv({String? sampleFlat}) {
  final rows = <List<String>>[
    ownerCsvHeaders,
    [
      'Sample Owner',
      sampleFlat ?? 'A101',
      '2026-04-01',
      '9876543210',
      'owner@example.com',
      'Flat ${sampleFlat ?? 'A101'}',
      'Business',
      'Joined One',
      'Joined Two',
      '',
      '',
      '',
      'Nominee One',
      '',
      '',
      '',
      '',
    ],
  ];
  return encodeCsv(rows);
}

String _normalizeHeader(String header) =>
    header.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

String? _canonicalOwnerHeader(String raw) {
  final key = _normalizeHeader(raw);
  switch (key) {
    case 'name':
    case 'ownername':
    case 'fullname':
      return 'Name';
    case 'flat':
    case 'flatno':
    case 'flatnumber':
    case 'unit':
      return 'Flat';
    case 'startdate':
    case 'effectivefrom':
    case 'date':
      return 'Start date';
    case 'phone':
    case 'phoneno':
    case 'phonenumber':
    case 'mobile':
    case 'mobileno':
      return 'Phone';
    case 'email':
    case 'emailid':
    case 'emailaddress':
      return 'Email';
    case 'address':
      return 'Address';
    case 'occupation':
      return 'Occupation';
    case 'joinedowners':
    case 'jointowners':
      return 'Joined owners';
    case 'nominees':
      return 'Nominees';
  }
  final joinedMatch = RegExp(r'^(?:joined|joint)owner(\d+)$').firstMatch(key);
  if (joinedMatch != null) {
    return 'Joined owner ${joinedMatch.group(1)}';
  }
  final nomineeMatch = RegExp(r'^nominee(\d+)$').firstMatch(key);
  if (nomineeMatch != null) {
    return 'Nominee ${nomineeMatch.group(1)}';
  }
  return null;
}

List<Fields> parseOwnersCsv(String csv) {
  final rows = parseCsv(csv);
  require(rows.length >= 2, 'Paste CSV with a header row and at least one owner');
  final headers = rows.first.map(_canonicalOwnerHeader).toList();
  require(
    headers.contains('Name') &&
        headers.contains('Flat') &&
        headers.contains('Start date'),
    'CSV header must include Name, Flat, and Start date',
  );
  final seen = <String>{};
  for (final header in headers) {
    if (header == null) continue;
    require(seen.add(header), 'Duplicate CSV column: $header');
  }
  final result = <Fields>[];
  for (var i = 1; i < rows.length; i++) {
    final row = rows[i];
    final fields = <String, String>{};
    final joined = <String>[];
    final nominees = <String>[];
    for (var col = 0; col < headers.length && col < row.length; col++) {
      final key = headers[col];
      final value = row[col].trim();
      if (key == null || value.isEmpty) continue;
      if (key == 'Joined owners') {
        joined.addAll(
          value
              .split(RegExp(r'[;|]'))
              .map((v) => v.trim())
              .where((v) => v.isNotEmpty),
        );
      } else if (key == 'Nominees') {
        nominees.addAll(
          value
              .split(RegExp(r'[;|]'))
              .map((v) => v.trim())
              .where((v) => v.isNotEmpty),
        );
      } else if (key.startsWith('Joined owner ')) {
        final index = int.tryParse(key.substring('Joined owner '.length)) ?? 0;
        require(
          index >= 1 && index <= maxOwnerExtras,
          'Row ${i + 1}: Maximum $maxOwnerExtras joined owners allowed',
        );
        joined.add(value);
      } else if (key.startsWith('Nominee ')) {
        final index = int.tryParse(key.substring('Nominee '.length)) ?? 0;
        require(
          index >= 1 && index <= maxOwnerExtras,
          'Row ${i + 1}: Maximum $maxOwnerExtras nominees allowed',
        );
        nominees.add(value);
      } else {
        fields[key] = value;
      }
    }
    require(
      joined.length <= maxOwnerExtras,
      'Row ${i + 1}: Maximum $maxOwnerExtras joined owners allowed',
    );
    require(
      nominees.length <= maxOwnerExtras,
      'Row ${i + 1}: Maximum $maxOwnerExtras nominees allowed',
    );
    for (var j = 0; j < joined.length; j++) {
      fields['Joined owner ${j + 1}'] = joined[j];
    }
    for (var n = 0; n < nominees.length; n++) {
      fields['Nominee ${n + 1}'] = nominees[n];
    }
    result.add(fields);
  }
  return result;
}
