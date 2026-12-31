import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_search_app/services/product_data_import.dart';

const _sampleWorkbook = 'TLC MASTERDATA UPDATED 17-Dec.xlsx';

// Builds a minimal .xlsx: one entry per sheet, given as rows of cell XML (already wrapped in <c> tags)
Uint8List _workbook(Map<String, List<String>> sheets) {
  final archive = Archive();
  void add(String path, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  final sheetEntries = <String>[];
  final relEntries = <String>[];
  var index = 0;
  sheets.forEach((name, rows) {
    index++;
    sheetEntries.add('<sheet name="$name" sheetId="$index" r:id="rId$index"/>');
    relEntries.add(
      '<Relationship Id="rId$index" Target="worksheets/sheet$index.xml" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet"/>',
    );
    final rowXml = StringBuffer();
    for (var r = 0; r < rows.length; r++) {
      rowXml.write('<row r="${r + 1}">${rows[r]}</row>');
    }
    add(
      'xl/worksheets/sheet$index.xml',
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>'
      '$rowXml</sheetData></worksheet>',
    );
  });
  add(
    'xl/workbook.xml',
    '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
    '<sheets>${sheetEntries.join()}</sheets></workbook>',
  );
  add(
    'xl/_rels/workbook.xml.rels',
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '${relEntries.join()}</Relationships>',
  );
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

String _text(String ref, String value) =>
    '<c r="$ref" t="inlineStr"><is><t xml:space="preserve">$value</t></is></c>';

String _num(String ref, String value) => '<c r="$ref"><v>$value</v></c>';

ProductImportRequest _request(Uint8List bytes) => ProductImportRequest(bytes, 'test.xlsx');

// Headers of the three sheets, in the order the spec lists them, one per column
const _standardHeaders = [
  'COLLECTION', 'CAT', 'SUBCAT', 'STATUS', 'PRODUCT NAME', 'PACKAGING', 'SUPPLIER',
  'Length', 'Width', 'Height', 'Weight', 'Net weight', 'Ngày thực hiện', 'NOTE',
];
const _customHeaders = [
  'SHIP TO', 'ORDER NO.', 'SKU', 'PRODUCT NAME', 'COLOR 1', 'COLOR', 'PRODUCT NAME&COLOR',
  'PO NO.', 'Length', 'Width', 'Height', 'Weight', 'CBM', 'SUPPLIER', 'PACKAGING', 'NOTE',
  'PRODUCTION COST',
];
const _productHeaders = [
  'COLLECTION', 'TYPE', 'CAT', 'SUBCAT', 'STATUS', 'ITEM NO.', 'PRODUCT NAME', 'COLOR',
  'COLOR DETAIL', 'BASE/HARDWARE', 'DIMENSIONS(inch)', 'DIMENSIONS(LxWxH)', 'Length', 'Width',
  'Hight', 'COST', 'METAL',
];

String _headerRow(List<String> headers, {int startColumn = 0}) {
  final buffer = StringBuffer();
  for (var i = 0; i < headers.length; i++) {
    buffer.write(_text('${_column(startColumn + i)}1', headers[i]));
  }
  return buffer.toString();
}

String _column(int index) => String.fromCharCode(65 + index);

void main() {
  test('reads the sample workbook: row counts match the file', () {
    final file = File(_sampleWorkbook);
    if (!file.existsSync()) {
      markTestSkipped('$_sampleWorkbook is not in the project root');
      return;
    }
    final result = parseProductWorkbook(_request(file.readAsBytesSync()));

    expect(result.errors, isEmpty);
    expect(result.snapshot, isNotNull);
    expect(result.snapshot!.product.length, 1195);
    expect(result.snapshot!.standard.length, 326);
    expect(result.snapshot!.custom.length, 658);
  });

  test('sample workbook: #N/A cells are blank and the hidden STATUS column is not confused with STATUS (Aude\'s file)', () {
    final file = File(_sampleWorkbook);
    if (!file.existsSync()) {
      markTestSkipped('$_sampleWorkbook is not in the project root');
      return;
    }
    final snapshot = parseProductWorkbook(_request(file.readAsBytesSync())).snapshot!;

    expect(snapshot.product.every((row) => !row.values.any((v) => v.toString().contains('#N/A'))), isTrue);
    // Row 3 of DATA: STATUS is "LIVE", the Aude column holds "A"
    final first = snapshot.product.first;
    expect(first['status'], 'LIVE');
    expect(first['item_no'], 'MR-ODT-AME-BZ');
    expect(first['color_detail'], 'AMETHYST\n\nBASE: BRONZE');
    expect(first['cost'], 2330);
    expect(first['height'], 76);
  });

  test('header row may move and columns may be reordered', () {
    final product = parseProductWorkbook(_request(_workbook({
      'DATA': [
        _text('A1', 'title'),
        _text('A2', 'more'),
        _text('A3', 'more'),
        // Headers now sit in row 4, with the columns in a different order
        _headerRow(['ITEM NO.', 'COLLECTION', 'PRODUCT NAME', 'COLOR DETAIL', 'STATUS', 'Hight', 'COST',
          'TYPE', 'CAT', 'SUBCAT', 'COLOR', 'BASE/HARDWARE', 'DIMENSIONS(inch)', 'DIMENSIONS(LxWxH)',
          'Length', 'Width', 'METAL']),
        '${_text('A5', 'MR-1')}${_text('B5', 'COL')}${_text('C5', 'Table')}${_text('D5', 'Line 1\nLine 2')}'
            '${_text('E5', 'LIVE-NEW')}${_num('F5', '76')}${_num('G5', '1200.5')}',
      ],
      'dims & w STANDARD': [_headerRow(_standardHeaders)],
      'CUSTOM': [_headerRow(_customHeaders)],
    })));
    expect(product.errors, isEmpty);
    final row = product.snapshot!.product.single;
    expect(row['item_no'], 'MR-1');
    expect(row['color_detail'], 'Line 1\nLine 2');
    expect(row['status'], 'LIVE-NEW');
    expect(row['height'], 76);
    expect(row['cost'], 1200.5);
    expect(row['id'], 5);
  });

  test('a missing column is named and nothing is returned', () {
    final headers = [..._productHeaders]..remove('COST');
    final bytes = _workbook({
      'DATA': [_headerRow(headers), _text('A3', 'x')],
      'dims & w STANDARD': [_headerRow(_standardHeaders)],
      'CUSTOM': [_headerRow(_customHeaders)],
    });
    final result = parseProductWorkbook(_request(bytes));

    expect(result.snapshot, isNull);
    expect(result.errors.single, contains('Sheet "DATA": missing column "COST"'));
  });

  test('a missing sheet is named and nothing is returned', () {
    final bytes = _workbook({
      'DATA': [_headerRow(_productHeaders)],
      'CUSTOM': [_headerRow(_customHeaders)],
    });
    final result = parseProductWorkbook(_request(bytes));

    expect(result.snapshot, isNull);
    expect(result.errors.single, contains('Sheet "dims & w STANDARD" was not found'));
  });

  test('sheet names match case-insensitively and ignore surrounding spaces', () {
    final bytes = _workbook({
      '  data ': [_headerRow(_productHeaders), _text('A2', 'x'), _num('F2', '1')],
      'Dims & W standard': [_headerRow(_standardHeaders)],
      'custom': [_headerRow(_customHeaders)],
    });
    final result = parseProductWorkbook(_request(bytes));
    expect(result.errors, isEmpty);
  });

  test('STATUS and STATUS (Aude\'s file) are not mixed up', () {
    // A header row with only the Aude column has no STATUS, so the import must report it
    final headers = [..._productHeaders]..remove('STATUS');
    headers.add("STATUS (Aude's file)");
    final bytes = _workbook({
      'DATA': [_headerRow(headers)],
      'dims & w STANDARD': [_headerRow(_standardHeaders)],
      'CUSTOM': [_headerRow(_customHeaders)],
    });
    final result = parseProductWorkbook(_request(bytes));

    expect(result.snapshot, isNull);
    expect(result.errors.single, contains('"STATUS"'));
  });

  test('error cells are blank, text in numeric columns is kept and warned about', () {
    final bytes = _workbook({
      'DATA': [
        _headerRow(_productHeaders),
        '${_text('A2', 'X1')}<c r="M2" t="e"><v>#N/A</v></c>${_text('N2', '/')}',
      ],
      'dims & w STANDARD': [_headerRow(_standardHeaders)],
      'CUSTOM': [_headerRow(_customHeaders)],
    });
    final result = parseProductWorkbook(_request(bytes));

    expect(result.errors, isEmpty);
    final row = result.snapshot!.product.single;
    expect(row.containsKey('length'), isFalse);
    expect(row['width'], '/');
    expect(result.warnings.single, contains('"Width" has 1 non-numeric value'));
  });

  test('empty rows are skipped and formula cells use their cached value', () {
    final bytes = _workbook({
      'DATA': [
        _headerRow(_productHeaders),
        '',
        '<c r="A3" t="str"><f>B3&amp;"x"</f><v>cached</v></c>',
      ],
      'dims & w STANDARD': [_headerRow(_standardHeaders)],
      'CUSTOM': [_headerRow(_customHeaders)],
    });
    final result = parseProductWorkbook(_request(bytes));

    expect(result.errors, isEmpty);
    expect(result.snapshot!.product.length, 1);
    expect(result.snapshot!.product.single['collection'], 'cached');
  });

  test('a file that is not an xlsx gives a readable error', () {
    final result = parseProductWorkbook(_request(Uint8List.fromList(utf8.encode('not a workbook'))));
    expect(result.snapshot, isNull);
    expect(result.errors.single, contains('not a readable .xlsx'));
  });
}
