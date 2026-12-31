import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/product_data_models.dart';
import '../providers/product_data_provider.dart';
import '../services/product_cost_lock.dart';
import '../theme/app_glass_dialog.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/product_cost_widgets.dart';
import '../widgets/screen_background.dart';
import 'color_shared.dart';

const double _headerHeight = 48;

class _TableColumn {
  const _TableColumn(this.key, this.label, this.width);

  final String key;
  final String label;

  /// Width at the minimum table size. Wider screens scale the columns up to fill the card.
  final double width;
}

const List<_TableColumn> _columns = [
  _TableColumn('item_no', 'ITEM NO.', 140),
  _TableColumn('product_name', 'PRODUCT NAME', 260),
  _TableColumn('color_detail', 'COLOR DETAIL', 300),
  _TableColumn('status', 'STATUS', 160),
  _TableColumn('cost', 'COST', 130),
];

// Search covers these fields only (COST is never searched)
const List<String> _searchKeys = ['item_no', 'product_name', 'color_detail', 'status'];

// Detail popup, in the order the file lists the columns
const List<(String, String)> _detailFields = [
  ('COLLECTION', 'collection'),
  ('TYPE', 'type'),
  ('CAT', 'cat'),
  ('SUBCAT', 'subcat'),
  ('STATUS', 'status'),
  ('ITEM NO.', 'item_no'),
  ('PRODUCT NAME', 'product_name'),
  ('COLOR', 'color'),
  ('COLOR DETAIL', 'color_detail'),
  ('BASE/HARDWARE', 'base_hardware'),
  ('DIMENSIONS(inch)', 'dimensions_inch'),
  ('DIMENSIONS(LxWxH)', 'dimensions_lxwxh'),
  ('Length', 'length'),
  ('Width', 'width'),
  ('Hight', 'height'),
  ('COST', 'cost'),
  ('METAL', 'metal'),
];

/// PRODUCT DATA: the DATA sheet as a searchable, sortable table. COST stays locked until the password is entered.
class ProductDataScreen extends ConsumerStatefulWidget {
  const ProductDataScreen({super.key});

  @override
  ConsumerState<ProductDataScreen> createState() => _ProductDataScreenState();
}

class _ProductDataScreenState extends ConsumerState<ProductDataScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _dayTimer;
  bool _searching = false;
  String? _sortKey;
  bool _ascending = true;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
    // Relocks COST once the Ho Chi Minh date changes, even while the screen stays open
    _dayTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => ref.read(costUnlockProvider.notifier).expireIfNewDay(),
    );
  }

  @override
  void dispose() {
    _dayTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) _searchController.clear();
    });
  }

  void _sortBy(String key) {
    setState(() {
      if (_sortKey == key) {
        _ascending = !_ascending;
      } else {
        _sortKey = key;
        _ascending = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(productDataProvider);
    final unlocked = isCostUnlockedNow(ref.watch(costUnlockProvider));

    return Scaffold(
      appBar: AppBar(
        title: const TlcAppBarTitle('PRODUCT DATA'),
        actions: [
          if (unlocked)
            TextButton.icon(
              onPressed: () => ref.read(costUnlockProvider.notifier).lock(),
              icon: const Icon(Icons.lock_outline_rounded, size: 18),
              label: const Text('Lock'),
            ),
          IconButton(
            tooltip: _searching ? 'Close search' : 'Search',
            icon: Icon(_searching ? Icons.search_off_rounded : Icons.search_rounded),
            onPressed: _toggleSearch,
          ),
        ],
      ),
      body: ScreenBackground(
        slot: null,
        child: dataAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => AppStateMessage(
            message: 'Could not open the product data: $error',
            icon: Icons.error_outline_rounded,
            isError: true,
          ),
          data: (snapshot) => _buildContent(snapshot, unlocked),
        ),
      ),
    );
  }

  Widget _buildContent(ProductDataSnapshot? snapshot, bool unlocked) {
    if (snapshot == null || snapshot.product.isEmpty) {
      return const AppStateMessage(
        message: 'No product data yet. Use Update data in PACKAGE DIMS to import the workbook.',
        icon: Icons.inventory_2_outlined,
      );
    }

    final query = _searching ? _searchController.text.trim().toLowerCase() : '';
    var rows = query.isEmpty
        ? snapshot.product
        : snapshot.product.where((row) => _matches(row, query)).toList();

    // COST cannot be sorted while it is locked (it would reveal the order of the hidden values)
    final sortKey = _sortKey == 'cost' && !unlocked ? null : _sortKey;
    if (sortKey != null) {
      rows = List.of(rows)..sort((a, b) => _compareRows(a, b, sortKey, _ascending));
    }

    return Column(
      children: [
        if (_searching)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AppSearchField(
              controller: _searchController,
              hintText: 'Search ITEM NO., product, colour detail, status',
            ),
          ),
        if (query.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${rows.length} of ${snapshot.product.length} products',
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ),
          ),
        Expanded(
          child: rows.isEmpty
              ? AppStateMessage(
                  message: 'No products match "${_searchController.text.trim()}".',
                  icon: Icons.search_off_rounded,
                )
              : _buildTable(rows, unlocked, sortKey),
        ),
      ],
    );
  }

  bool _matches(Map<String, dynamic> row, String query) {
    for (final key in _searchKeys) {
      final value = row[key];
      if (value != null && value.toString().toLowerCase().contains(query)) return true;
    }
    return false;
  }

  // Missing values always sort last, whichever direction is chosen
  int _compareRows(Map<String, dynamic> a, Map<String, dynamic> b, String key, bool ascending) {
    final x = a[key];
    final y = b[key];
    if (x == null || y == null) {
      if (x == y) return 0;
      return x == null ? 1 : -1;
    }
    final result = x is num && y is num
        ? x.compareTo(y)
        : x.toString().toLowerCase().compareTo(y.toString().toLowerCase());
    return ascending ? result : -result;
  }

  Widget _buildTable(List<Map<String, dynamic>> rows, bool unlocked, String? sortKey) {
    return Container(
      margin: colorTableMargin(context),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.contentSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.tableBorder),
        boxShadow: AppTheme.softShadow,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Fill a wide screen; on a narrow screen keep the full width and scroll sideways (no overflow)
          final minWidth = _columns.fold<double>(0, (sum, column) => sum + column.width);
          final scale = constraints.maxWidth > minWidth ? constraints.maxWidth / minWidth : 1.0;
          final widths = [for (final column in _columns) column.width * scale];
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: minWidth * scale,
              child: Column(
                children: [
                  _buildHeader(widths, unlocked, sortKey),
                  Expanded(
                    // Lazy: only the rows on screen are built
                    child: ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (context, index) => _buildRow(rows[index], index, widths, unlocked),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(List<double> widths, bool unlocked, String? sortKey) {
    return Container(
      height: _headerHeight,
      decoration: const BoxDecoration(
        color: AppColors.headerFill,
        border: Border(bottom: BorderSide(color: AppColors.headerRule, width: 2)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _columns.length; i++)
            _buildHeaderCell(_columns[i], widths[i], unlocked, sortKey),
        ],
      ),
    );
  }

  Widget _buildHeaderCell(_TableColumn column, double width, bool unlocked, String? sortKey) {
    final locked = column.key == 'cost' && !unlocked;
    final active = sortKey == column.key;
    final cell = InkWell(
      onTap: locked ? null : () => _sortBy(column.key),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Flexible(
              child: Text(
                column.label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: AppColors.headerText,
                ),
              ),
            ),
            if (active) ...[
              const SizedBox(width: 4),
              Icon(
                _ascending ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                size: 14,
                color: AppColors.headerText,
              ),
            ],
            if (locked) ...[
              const SizedBox(width: 4),
              const Icon(Icons.lock_outline_rounded, size: 14, color: AppColors.muted),
            ],
          ],
        ),
      ),
    );
    return SizedBox(
      width: width,
      child: locked ? Tooltip(message: 'Unlock COST to sort', child: cell) : cell,
    );
  }

  Widget _buildRow(Map<String, dynamic> row, int index, List<double> widths, bool unlocked) {
    final base = index.isEven ? AppColors.surface : AppColors.rowAlt;
    return InkWell(
      hoverColor: AppColors.rowHover,
      onTap: () => _showDetail(row),
      child: Container(
        decoration: BoxDecoration(
          color: base,
          border: const Border(bottom: BorderSide(color: AppColors.rowDivider)),
        ),
        child: Row(
          children: [
            _textCell(row['item_no'], widths[0], const TextStyle(fontSize: 14.5, color: AppColors.ink)),
            _textCell(row['product_name'], widths[1], colorNameStyle),
            _textCell(row['color_detail'], widths[2], const TextStyle(fontSize: 14.5, color: AppColors.ink)),
            SizedBox(
              width: widths[3],
              child: colorTextCell(
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: row['status'] == null
                      ? const Text('-')
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: buildStatusChip(row['status'].toString()),
                        ),
                ),
              ),
            ),
            SizedBox(
              width: widths[4],
              child: colorTextCell(
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: CostValue(
                      value: _format(row['cost']),
                      style: const TextStyle(fontSize: 14.5, color: AppColors.ink),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _textCell(Object? value, double width, TextStyle style) {
    return SizedBox(
      width: width,
      child: colorTextCell(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(_format(value) ?? '-', style: style),
        ),
      ),
    );
  }

  void _showDetail(Map<String, dynamic> row) {
    showGlassDialog(
      context: context,
      builder: (dialogContext) => GlassDialogSurface(
        header: GlassDialogHeader(
          title: SelectableText(
            _format(row['product_name']) ?? 'Details',
            style: GlassDialogHeader.titleStyle,
          ),
          caption: _format(row['item_no']),
          onClose: () => Navigator.pop(dialogContext),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (label, key) in _detailFields) _buildDetailRow(label, key, row[key]),
          ],
        ),
        actions: [
          GlassSecondaryButton(label: 'Close', onPressed: () => Navigator.pop(dialogContext)),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String key, Object? value) {
    final text = _format(value) ?? '-';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128,
            child: Text(
              '$label:',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.muted),
            ),
          ),
          Expanded(
            child: key == 'cost'
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: CostValue(value: _format(value), style: const TextStyle(fontSize: 14, color: AppColors.ink)),
                  )
                : SelectableText(text, style: const TextStyle(fontSize: 14, color: AppColors.ink)),
          ),
        ],
      ),
    );
  }
}

// Display text for a stored value. Doubles are rounded to drop float noise; null means "no value".
String? _format(Object? value) {
  if (value == null) return null;
  if (value is double) return double.parse(value.toStringAsPrecision(12)).toString();
  return value.toString();
}
