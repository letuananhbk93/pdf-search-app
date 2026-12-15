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
    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (context, i) {
        final row = results[i];
        return ListTile(
          title: Text('${row.poKey} · ${row.supplierName}', style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(row.cells.join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis),
          onTap: () {
            final navigator = Navigator.of(context);
            close(context, null);
            navigator.push(
              MaterialPageRoute(
                builder: (_) => TimelineTableScreen(
                  supplierId: row.supplierId,
                  path: ['TIMELINE', '${row.year}', row.poLabel, row.supplierName],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
