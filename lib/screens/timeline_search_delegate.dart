import 'package:flutter/material.dart';

import '../services/timeline_search.dart';
import '../services/timeline_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/timeline_widgets.dart';
import 'timeline_detail_screens.dart';

/// Search over every TIMELINE product row (all years, all POs, all suppliers).
class TimelineSearchDelegate extends SearchDelegate<void> {
  TimelineSearchDelegate()
      : super(searchFieldLabel: 'Order no, product, supplier or PO');

  static const _rowHeight = 48.0;
  static const _columns = [
    (label: 'CUSTOMER', width: 150.0),
    (label: 'PO NUMBER', width: 110.0),
    (label: 'SHIP TO', width: 110.0),
    (label: 'ORDER NO', width: 110.0),
    (label: 'PRODUCT', width: 200.0),
    (label: 'COLOUR', width: 180.0),
    (label: 'PROGRESS', width: 120.0),
  ];

  final TimelineService _service = TimelineService();
  Future<TimelineSearchIndex>? _index;

  /// Loaded once per search session; the index itself is cached until the data changes.
  Future<TimelineSearchIndex> _loadIndex() => _index ??= TimelineSearchIndex.load(_service);

  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      IconButton(
        icon: const Icon(Icons.clear),
        tooltip: 'Clear',
        onPressed: () => query = '',
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      tooltip: 'Back',
      onPressed: () => close(context, null),
    );
  }

  @override
  Widget buildResults(BuildContext context) => _buildSearch(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildSearch(context);

  Widget _buildSearch(BuildContext context) {
    return FutureBuilder<TimelineSearchIndex>(
      future: _loadIndex(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return AppStateMessage(
            message: 'Error: ${snapshot.error}',
            icon: Icons.error_outline_rounded,
            isError: true,
          );
        }
        final index = snapshot.data;
        if (index == null) {
          return const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Loading TIMELINE data...', style: TextStyle(color: AppColors.muted)),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(
                'Data updated: ${formatTimelineDateTime(index.lastUpdated)}',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ),
            Expanded(child: _buildResultList(context, index)),
          ],
        );
      },
    );
  }

  Widget _buildResultList(BuildContext context, TimelineSearchIndex index) {
    if (query.trim().isEmpty) {
      return const AppStateMessage(
        message: 'Enter an order number, product, supplier or PO',
        icon: Icons.search_rounded,
      );
    }
    final results = index.search(query);
    if (results.isEmpty) {
      return AppStateMessage(
        message: 'No results found for "${query.trim()}"',
        icon: Icons.search_off_rounded,
      );
    }
    final tableWidth = _columns.fold<double>(0, (total, column) => total + column.width);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: tableWidth,
        child: Column(
          children: [
            _tableRow(
              [for (final column in _columns) Text(column.label, style: const TextStyle(fontWeight: FontWeight.bold))],
              background: AppColors.brand.withValues(alpha: 0.1),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: results.length,
                itemBuilder: (context, i) {
                  final row = results[i];
                  return InkWell(
                    onTap: () => _showDetail(context, row),
                    hoverColor: AppColors.brand.withValues(alpha: 0.04),
                    child: _tableRow([
                      Text(row.field('CUSTOMER'), overflow: TextOverflow.ellipsis),
                      Text(row.poKey, overflow: TextOverflow.ellipsis),
                      Text(row.field('SHIP TO'), overflow: TextOverflow.ellipsis),
                      Text(row.field('ORDER NO'), overflow: TextOverflow.ellipsis),
                      Text(row.field('PRODUCT'), overflow: TextOverflow.ellipsis),
                      Text(row.field('COLOUR'), overflow: TextOverflow.ellipsis),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${row.pct.round()}%',
                            style: TextStyle(fontWeight: FontWeight.bold, color: timelineProgressColor(row.pct)),
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: (row.pct / 100).clamp(0.0, 1.0),
                            minHeight: 6,
                            color: timelineProgressColor(row.pct),
                            backgroundColor: AppColors.placeholder,
                          ),
                        ],
                      ),
                    ]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One table row: a cell per column, each as wide as its header.
  Widget _tableRow(List<Widget> cells, {Color? background}) {
    return Container(
      height: _rowHeight,
      decoration: BoxDecoration(
        color: background,
        border: const Border(bottom: BorderSide(color: AppColors.tableBorder)),
      ),
      child: Row(
        children: [
          for (var c = 0; c < _columns.length; c++)
            SizedBox(
              width: _columns[c].width,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Align(alignment: Alignment.centerLeft, child: cells[c]),
              ),
            ),
        ],
      ),
    );
  }

  /// Every column of the sheet for one order, with NAVIGATE to its supplier table.
  void _showDetail(BuildContext context, TimelineSearchRow row) {
    final navigator = Navigator.of(context);
    showAppDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${row.poKey} · ${row.supplierName}', style: const TextStyle(color: AppColors.brand)),
        content: SizedBox(
          width: dashboardDialogWidth(dialogContext, 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailLine('PO number', row.poKey),
                _detailLine('Supplier', row.supplierName),
                _detailLine('Progress', '${row.pct.round()}%'),
                for (var c = 0; c < row.headers.length && c < row.cells.length; c++)
                  if (row.cells[c].trim().isNotEmpty) _detailLine(row.headers[c], row.cells[c]),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              close(context, null);
              navigator.push(
                MaterialPageRoute(
                  builder: (_) => TimelineTableScreen(
                    supplierId: row.supplierId,
                    path: ['TIMELINE', '${row.year}', row.poLabel, row.supplierName],
                    highlightProduct: row.productIndex,
                  ),
                ),
              );
            },
            child: const Text('NAVIGATE'),
          ),
        ],
      ),
    );
  }

  Widget _detailLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$label: ', style: const TextStyle(fontWeight: FontWeight.bold)),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}
