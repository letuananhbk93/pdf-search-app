import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// One worksheet as plain values. [rows] is 0-based and includes hidden rows.
/// Each value is a String, a num, or null (blank or Excel error such as #N/A).
class XlsxSheet {
  const XlsxSheet(this.name, this.rows);

  final String name;
  final List<List<Object?>> rows;
}

const _shared = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

/// Reads every worksheet of an .xlsx file. Formula cells give their saved (calculated) value.
List<XlsxSheet> readXlsxSheets(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);

  String? readPart(String path) {
    final file = archive.findFile(path);
    return file == null ? null : utf8.decode(file.content);
  }

  final workbookXml = readPart('xl/workbook.xml');
  final relsXml = readPart('xl/_rels/workbook.xml.rels');
  if (workbookXml == null || relsXml == null) {
    throw const FormatException('not an .xlsx workbook');
  }

  final strings = _readSharedStrings(readPart('xl/sharedStrings.xml'));

  final targets = <String, String>{};
  for (final rel in XmlDocument.parse(relsXml).findAllElements('Relationship')) {
    targets[rel.getAttribute('Id') ?? ''] = rel.getAttribute('Target') ?? '';
  }

  final sheets = <XlsxSheet>[];
  for (final sheet in XmlDocument.parse(workbookXml).findAllElements('sheet')) {
    final target = targets[sheet.getAttribute('id', namespace: _shared) ?? ''];
    if (target == null) continue;
    final path = target.startsWith('/') ? target.substring(1) : 'xl/$target';
    final sheetXml = readPart(path);
    if (sheetXml == null) continue;
    sheets.add(XlsxSheet(sheet.getAttribute('name') ?? '', _readRows(sheetXml, strings)));
  }
  return sheets;
}

List<String> _readSharedStrings(String? xml) {
  if (xml == null) return const [];
  return [
    for (final si in XmlDocument.parse(xml).findAllElements('si'))
      _richText(si),
  ];
}

// Plain text of a shared string. Phonetic runs (rPh) are left out, as Excel shows them.
String _richText(XmlElement si) {
  final buffer = StringBuffer();
  for (final node in si.childElements) {
    if (node.name.local == 't') buffer.write(node.innerText);
    if (node.name.local == 'r') {
      for (final t in node.childElements.where((e) => e.name.local == 't')) {
        buffer.write(t.innerText);
      }
    }
  }
  return buffer.toString();
}

List<List<Object?>> _readRows(String sheetXml, List<String> strings) {
  final grid = <List<Object?>>[];
  final rows = XmlDocument.parse(sheetXml).findAllElements('row');
  for (final row in rows) {
    final rowNumber = int.tryParse(row.getAttribute('r') ?? '') ?? grid.length + 1;
    while (grid.length < rowNumber) {
      grid.add(<Object?>[]);
    }
    final cells = <Object?>[];
    for (final cell in row.childElements.where((e) => e.name.local == 'c')) {
      final column = _columnIndex(cell.getAttribute('r')) ?? cells.length;
      while (cells.length <= column) {
        cells.add(null);
      }
      cells[column] = _cellValue(cell, strings);
    }
    grid[rowNumber - 1] = cells;
  }
  return grid;
}

// "AB12" -> 27 (0-based column index of the letters)
int? _columnIndex(String? reference) {
  if (reference == null) return null;
  final letters = RegExp(r'^[A-Za-z]+').stringMatch(reference);
  if (letters == null) return null;
  var index = 0;
  for (final code in letters.toUpperCase().codeUnits) {
    index = index * 26 + (code - 64);
  }
  return index - 1;
}

Object? _cellValue(XmlElement cell, List<String> strings) {
  final type = cell.getAttribute('t');
  final valueNode = cell.childElements.where((e) => e.name.local == 'v').firstOrNull;
  if (type == 'inlineStr') {
    final inline = cell.childElements.where((e) => e.name.local == 'is').firstOrNull;
    return inline == null ? null : _richText(inline);
  }
  // Error cells (#N/A, #REF!, ...) count as blank
  if (type == 'e') return null;
  final raw = valueNode?.innerText;
  if (raw == null || raw.isEmpty) return null;
  switch (type) {
    case 's':
      final index = int.tryParse(raw);
      return index == null || index >= strings.length ? null : strings[index];
    case 'str':
      return raw;
    case 'b':
      return raw == '1' ? 'TRUE' : 'FALSE';
    default:
      return num.tryParse(raw)?.toDouble();
  }
}
