import 'dart:typed_data';

import '../models/product_data_models.dart';
import '../models/product_import_config.dart';
import 'xlsx_reader.dart';

/// Input for [parseProductWorkbook]. A class (not a closure) so it can go through `compute`.
class ProductImportRequest {
  const ProductImportRequest(this.bytes, this.sourceName);

  final Uint8List bytes;
  final String sourceName;
}

/// Checks the whole workbook and turns the three sheets into one snapshot.
/// Runs in full before anything is stored: if any sheet or column is missing, nothing is returned as a snapshot.
ProductImportResult parseProductWorkbook(ProductImportRequest request) {
  final List<XlsxSheet> sheets;
  try {
    sheets = readXlsxSheets(request.bytes);
  } catch (_) {
    return const ProductImportResult(errors: ['The file is not a readable .xlsx workbook.']);
  }

  final bySheetName = {for (final sheet in sheets) normalizeText(sheet.name): sheet};
  final errors = <String>[];
  final warnings = _ConversionWarnings();
  final tables = <String, List<Map<String, dynamic>>>{};

  kProductSheets.forEach((datasetKey, spec) {
    final sheet = bySheetName[normalizeText(spec.name)];
    if (sheet == null) {
      errors.add('Sheet "${spec.name}" was not found in the workbook.');
      return;
    }
    final rows = _readSheet(spec, sheet, errors, warnings);
    if (rows != null) tables[datasetKey] = rows;
  });

  if (errors.isNotEmpty) {
    return ProductImportResult(errors: errors);
  }

  return ProductImportResult(
    snapshot: ProductDataSnapshot(
      importedAt: DateTime.now(),
      sourceName: request.sourceName,
      standard: tables[kStandardKey]!,
      custom: tables[kCustomKey]!,
      product: tables[kProductKey]!,
    ),
    warnings: warnings.messages,
  );
}

/// Header text as compared by the import: trimmed, line breaks and repeated spaces collapsed, upper case.
String normalizeText(String value) => value.replaceAll(_whitespace, ' ').trim().toUpperCase();

final RegExp _whitespace = RegExp(r'\s+', unicode: true);
final RegExp _excelError = RegExp(r'^#(N/A|REF!|DIV/0!|VALUE!|NAME\?|NUM!|NULL!)$', caseSensitive: false);

class _HeaderMatch {
  const _HeaderMatch(this.row, this.columns, this.ambiguous);

  /// Index of the header row, or -1 when no row matched any header.
  final int row;

  /// Field key to 0-based column index.
  final Map<String, int> columns;

  /// Field keys that appear in more than one column of the header row.
  final List<String> ambiguous;
}

List<Map<String, dynamic>>? _readSheet(
  ProductSheet spec,
  XlsxSheet sheet,
  List<String> errors,
  _ConversionWarnings warnings,
) {
  final header = _findHeader(spec, sheet);
  final missing = [
    for (final field in spec.fields)
      if (!header.columns.containsKey(field.key)) '"${field.header}"',
  ];
  if (missing.isNotEmpty) {
    errors.add(
      'Sheet "${spec.name}": missing column ${missing.join(', ')} '
      '(header row searched in rows 1-$kHeaderScanRows).',
    );
    return null;
  }
  if (header.ambiguous.isNotEmpty) {
    final names = [
      for (final key in header.ambiguous)
        '"${spec.fields.firstWhere((f) => f.key == key).header}"',
    ];
    errors.add('Sheet "${spec.name}": column ${names.join(', ')} appears more than once in the header row.');
    return null;
  }

  final rows = <Map<String, dynamic>>[];
  for (var r = header.row + 1; r < sheet.rows.length; r++) {
    final cells = sheet.rows[r];
    final record = <String, dynamic>{};
    for (final field in spec.fields) {
      final column = header.columns[field.key]!;
      final raw = column < cells.length ? cells[column] : null;
      final value = _convert(field, raw, spec.name, warnings);
      if (value != null) record[field.key] = value;
    }
    // A row with no value in any mapped column is skipped
    if (record.isEmpty) continue;
    record['id'] = r + 1;
    rows.add(record);
  }
  return rows;
}

// Picks the row that matches the most expected headers. Ties go to the first such row.
_HeaderMatch _findHeader(ProductSheet spec, XlsxSheet sheet) {
  var bestRow = -1;
  var bestColumns = <String, int>{};
  var bestAmbiguous = <String>[];
  final lastRow = sheet.rows.length < kHeaderScanRows ? sheet.rows.length : kHeaderScanRows;

  for (var r = 0; r < lastRow; r++) {
    final columns = <String, int>{};
    final ambiguous = <String>[];
    final cells = sheet.rows[r];
    for (var c = 0; c < cells.length; c++) {
      final text = cells[c];
      if (text is! String) continue;
      final name = normalizeText(text);
      if (name.isEmpty) continue;
      for (final field in spec.fields) {
        if (!field.names.any((alias) => normalizeText(alias) == name)) continue;
        if (columns.containsKey(field.key)) {
          ambiguous.add(field.key);
        } else {
          columns[field.key] = c;
        }
      }
    }
    if (columns.length > bestColumns.length) {
      bestRow = r;
      bestColumns = columns;
      bestAmbiguous = ambiguous;
    }
  }
  return _HeaderMatch(bestRow, bestColumns, bestAmbiguous);
}

Object? _convert(ProductField field, Object? raw, String sheetName, _ConversionWarnings warnings) {
  if (raw == null) return null;
  switch (field.kind) {
    case ProductFieldKind.text:
      return _cleanText(raw is num ? _numberText(raw) : raw.toString());
    case ProductFieldKind.number:
      if (raw is num) return _tidy(raw.toDouble());
      final text = _cleanText(raw.toString());
      if (text == null) return null;
      final parsed = num.tryParse(text);
      if (parsed != null) return _tidy(parsed.toDouble());
      // Text such as "/" is kept as it is, so nothing is lost. The summary reports it.
      warnings.add(sheetName, field.header, text);
      return text;
    case ProductFieldKind.date:
      if (raw is num) return _isoDate(raw.toDouble());
      return _cleanText(raw.toString());
  }
}

// Trims the ends only, so line breaks inside the text stay (as \n). Excel errors and blanks become null.
String? _cleanText(String value) {
  final text = value.replaceAll('\r\n', '\n').trim();
  if (text.isEmpty || _excelError.hasMatch(text)) return null;
  return text;
}

// Whole numbers are stored as int so they show without ".0"
num _tidy(double value) {
  if (value == value.roundToDouble() && value.abs() < 1e15) return value.toInt();
  return value;
}

String _numberText(num value) => _tidy(value.toDouble()).toString();

// Excel serial day number (1900 date system) -> yyyy-MM-dd
String _isoDate(double serial) {
  final date = DateTime.utc(1899, 12, 30).add(Duration(days: serial.floor()));
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

class _ConversionWarnings {
  final Map<String, int> _counts = {};
  final Map<String, String> _samples = {};
  final List<String> _order = [];

  void add(String sheet, String header, String sample) {
    final key = '$sheet|$header';
    if (!_counts.containsKey(key)) {
      _order.add(key);
      _samples[key] = sample;
    }
    _counts[key] = (_counts[key] ?? 0) + 1;
  }

  List<String> get messages => [for (final key in _order) _message(key)];

  String _message(String key) {
    final parts = key.split('|');
    final count = _counts[key]!;
    final plural = count == 1 ? '' : 's';
    return '${parts[0]}: "${parts[1]}" has $count non-numeric value$plural '
        '(for example "${_samples[key]}"). Kept as text.';
  }
}
