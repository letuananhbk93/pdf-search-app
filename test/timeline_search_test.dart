import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_search_app/services/timeline_search.dart';

void main() {
  // Same shape as the real PO1-27 / TAM VIET row whose ORDER NO cell is '6497'
  final index = TimelineSearchIndex(
    lastUpdated: '2026-12-14T14:53:15Z',
    rows: [
      TimelineSearchRow(
        year: 2027,
        poKey: 'PO1-27',
        poLabel: 'PO1',
        supplierId: 1660,
        supplierName: 'TAM VIET',
        headers: ['NO', 'CUSTOMER', 'SHIP TO', 'ORDER NO', 'PRODUCT', 'COLOUR', 'QTY'],
        cells: ['12', 'Anh Thiep', 'THAI', '6497', 'Bàn ăn', 'Ánh đen', '40'],
        pct: 42,
        productIndex: 3,
      ),
    ],
  );

  group('TIMELINE search', () {
    test('finds order 6497 stored in the ORDER NO column of PO1-27', () {
      final rows = index.search('6497');
      expect(rows, hasLength(1));
      expect(rows.single.poKey, 'PO1-27');
      expect(rows.single.supplierName, 'TAM VIET');
    });

    test('ignores spaces, leading zeros and case', () {
      expect(index.search('  6497 '), hasLength(1));
      expect(index.search('06497'), hasLength(1));
    });

    test('finds the PO label and the supplier name', () {
      expect(index.search('PO1-27'), hasLength(1));
      expect(index.search('tam viet'), hasLength(1));
    });

    test('matches accent-insensitively', () {
      expect(index.search('anh den'), hasLength(1));
      expect(index.search('ÁNH'), hasLength(1));
    });

    test('returns nothing for an order that is not in the data, or for an empty query', () {
      expect(index.search('9999'), isEmpty);
      expect(index.search('   '), isEmpty);
    });

    test('reads a cell by its column header', () {
      final row = index.search('6497').single;
      expect(row.field('ORDER NO'), '6497');
      expect(row.field('customer'), 'Anh Thiep');
      expect(row.field('NOT A COLUMN'), '');
      expect(row.productIndex, 3);
    });

    test('normalizes numbers stored as text or as decimals the same way', () {
      expect(normalizeSearchText('6497.0'), '6497');
      expect(normalizeSearchText(' 006497 '), '6497');
      expect(normalizeSearchText('Ánh  Đen'), 'anh den');
    });
  });
}
