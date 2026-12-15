import 'dart:math' as math;

import 'timeline_service.dart';

/// Vowels and letters with accents, mapped to the plain letter. "Ánh" and "anh" then match each other.
const _accentGroups = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};

final _plainLetter = {
  for (final group in _accentGroups.entries)
    for (final letter in group.value.split('')) letter: group.key,
};

final _numberText = RegExp(r'^0*(\d+)(\.0+)?$');

/// Lower case, accents removed, spaces collapsed. A whole number loses its leading zeros and ".0",
/// so "06497", "6497" and 6497.0 all become "6497".
String normalizeSearchText(String text) {
  final plain = text.toLowerCase().split('').map((c) => _plainLetter[c] ?? c).join();
  final collapsed = plain.replaceAll(RegExp(r'\s+'), ' ').trim();
  return _numberText.firstMatch(collapsed)?.group(1) ?? collapsed;
}

/// One product row of one supplier sheet in one PO, as the search sees it.
class TimelineSearchRow {
  TimelineSearchRow({
    required this.year,
    required this.poKey,
    required this.poLabel,
    required this.supplierId,
    required this.supplierName,
    required List<String> cells,
  }) : cells = cells.where((cell) => cell.trim().isNotEmpty).toList() {
    _searchText = [poKey, supplierName, ...this.cells].map(normalizeSearchText).join(' | ');
  }

  final int year;
  final String poKey;
  /// PO label as the cards show it, e.g. "PO1"
  final String poLabel;
  final int supplierId;
  final String supplierName;
  /// Every non-empty cell of the row, as the sheet shows it
  final List<String> cells;

  late final String _searchText;

  bool matches(String normalizedQuery) => _searchText.contains(normalizedQuery);
}

/// Every product row in every year, rebuilt whenever the data changes.
class TimelineSearchIndex {
  const TimelineSearchIndex({required this.lastUpdated, required this.rows});

  /// Server time of the data this index was built from ("Data updated" in the search view)
  final String? lastUpdated;
  final List<TimelineSearchRow> rows;

  static const _batchSize = 6;
  static TimelineSearchIndex? _cached;
  static int _generation = 0;

  /// Drops the cached index. Called after a Drive sync and after an Excel upload.
  static void invalidate() {
    _cached = null;
    _generation++;
  }

  /// Rows whose text contains the query. Matching ignores case, accents, extra spaces and leading zeros.
  List<TimelineSearchRow> search(String query) {
    final needle = normalizeSearchText(query);
    if (needle.isEmpty) return const [];
    return [for (final row in rows) if (row.matches(needle)) row];
  }

  /// Loads all years, POs, suppliers and sheets. The cache is reused while the server's last_updated is unchanged.
  static Future<TimelineSearchIndex> load(TimelineService service) async {
    final years = await service.fetchYears();
    final lastUpdated = years['last_updated'] as String?;
    final cached = _cached;
    if (cached != null && cached.lastUpdated == lastUpdated) return cached;

    final generation = _generation;
    final index = await _build(service, years, lastUpdated);
    // A sync or upload that finished during the load has already invalidated this index, so do not keep it
    if (generation == _generation) _cached = index;
    return index;
  }

  static Future<TimelineSearchIndex> _build(
    TimelineService service,
    Map<String, dynamic> years,
    String? lastUpdated,
  ) async {
    final yearList = List<int>.from(years['years'] as List);
    final poData = await _inBatches([for (final year in yearList) () => service.fetchPos(year)]);
    final pos = [
      for (var i = 0; i < yearList.length; i++)
        for (final po in List<Map<String, dynamic>>.from(poData[i]['pos'] as List))
          (year: yearList[i], poKey: po['po_key'] as String, poLabel: 'PO${po['po_no']}'),
    ];

    final supplierData = await _inBatches([for (final po in pos) () => service.fetchSuppliers(po.poKey)]);
    final suppliers = [
      for (var i = 0; i < pos.length; i++)
        for (final supplier in List<Map<String, dynamic>>.from(supplierData[i]['suppliers'] as List))
          (po: pos[i], id: supplier['supplier_id'] as int, name: supplier['name'] as String),
    ];

    final sheets = await _inBatches([for (final supplier in suppliers) () => service.fetchSupplier(supplier.id)]);
    final rows = [
      for (var i = 0; i < suppliers.length; i++)
        for (final product in List<Map<String, dynamic>>.from(sheets[i]['products'] as List))
          // Note rows (is_comment) are not products
          if (product['is_comment'] != true)
            TimelineSearchRow(
              year: suppliers[i].po.year,
              poKey: suppliers[i].po.poKey,
              poLabel: suppliers[i].po.poLabel,
              supplierId: suppliers[i].id,
              supplierName: suppliers[i].name,
              cells: [for (final cell in product['cells'] as List) '$cell'],
            ),
    ];
    return TimelineSearchIndex(lastUpdated: lastUpdated, rows: rows);
  }

  /// Runs the requests a few at a time, so a large year does not open hundreds of connections at once.
  static Future<List<T>> _inBatches<T>(List<Future<T> Function()> requests) async {
    final results = <T>[];
    for (var start = 0; start < requests.length; start += _batchSize) {
      final end = math.min(start + _batchSize, requests.length);
      results.addAll(await Future.wait([for (var i = start; i < end; i++) requests[i]()]));
    }
    return results;
  }
}
