import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/asana_models.dart';
import '../providers/asana_provider.dart';
import '../widgets/timeline_widgets.dart';

/// Screen showing incomplete colors (TBC status) for a specific year
class YearIncompleteColorsScreen extends ConsumerStatefulWidget {
  const YearIncompleteColorsScreen({
    super.key,
    required this.year,
    required this.path,
  });

  final int year;
  final List<String> path;

  @override
  ConsumerState<YearIncompleteColorsScreen> createState() => _YearIncompleteColorsScreenState();
}

class _YearIncompleteColorsScreenState extends ConsumerState<YearIncompleteColorsScreen> {
  late DateTime _syncTime;

  @override
  void initState() {
    super.initState();
    _syncTime = DateTime.now();
  }

  @override
  Widget build(BuildContext context) {
    final colorsAsync = ref.watch(yearIncompleteColorsProvider(widget.year));

    return Scaffold(
      appBar: buildTimelineAppBar(),
      body: colorsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => _buildErrorView(error),
        data: (colors) => _buildColorsView(colors),
      ),
    );
  }

  Widget _buildErrorView(Object error) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 60, color: Colors.red),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red, fontSize: 14),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => ref.refresh(yearIncompleteColorsProvider(widget.year)),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildColorsView(List<IncompleteColor> colors) {
    if (colors.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle, size: 60, color: Colors.green.shade600),
            const SizedBox(height: 16),
            Text(
              'No incomplete colors for year ${widget.year}',
              style: const TextStyle(color: Colors.grey, fontSize: 16),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        TimelineBreadcrumb(path: widget.path),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${colors.length} incomplete color(s)',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              Text(
                'Last synced: ${_formatTime(_syncTime)}',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SingleChildScrollView(
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Order No')),
                  DataColumn(label: Text('Ship To')),
                  DataColumn(label: Text('PO')),
                  DataColumn(label: Text('Product')),
                  DataColumn(label: Text('Color')),
                  DataColumn(label: Text('Qty')),
                  DataColumn(label: Text('Size')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('ASANA Task')),
                ],
                rows: colors.map((color) {
                  return DataRow(
                    cells: [
                      DataCell(Text(color.orderNo)),
                      DataCell(Text(color.shipTo ?? '-')),
                      DataCell(Text(color.poNumber)),
                      DataCell(Text(color.product ?? '-')),
                      DataCell(Text(color.color)),
                      DataCell(Text(color.qty ?? '-')),
                      DataCell(Text(color.size ?? '-')),
                      DataCell(_buildStatusChip(color.status)),
                      DataCell(_buildAsanaCell(color.asanaTaskLink, color.asanaTaskName)),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusChip(String status) {
    final isFound = status == 'found_incomplete';
    return Chip(
      label: Text(
        isFound ? 'Found' : 'Not Found',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
      backgroundColor: isFound ? Colors.green : Colors.red,
    );
  }

  Widget _buildAsanaCell(String? link, String? taskName) {
    if (link == null || taskName == null) {
      return const Text('-', style: TextStyle(color: Colors.grey));
    }

    return GestureDetector(
      onTap: () => _launchUrl(link),
      child: Text(
        taskName,
        style: const TextStyle(
          color: Colors.blue,
          decoration: TextDecoration.underline,
          fontSize: 12,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Future<void> _launchUrl(String url) async {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open the ASANA link')),
    );
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}

/// Screen showing incomplete colors (TBC status) for a specific PO
class PoIncompleteColorsScreen extends ConsumerStatefulWidget {
  const PoIncompleteColorsScreen({
    super.key,
    required this.poKey,
    required this.path,
  });

  final String poKey;
  final List<String> path;

  @override
  ConsumerState<PoIncompleteColorsScreen> createState() => _PoIncompleteColorsScreenState();
}

class _PoIncompleteColorsScreenState extends ConsumerState<PoIncompleteColorsScreen> {
  late DateTime _syncTime;

  @override
  void initState() {
    super.initState();
    _syncTime = DateTime.now();
  }

  @override
  Widget build(BuildContext context) {
    final colorsAsync = ref.watch(poIncompleteColorsProvider(widget.poKey));

    return Scaffold(
      appBar: buildTimelineAppBar(),
      body: colorsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => _buildErrorView(error),
        data: (colors) => _buildColorsView(colors),
      ),
    );
  }

  Widget _buildErrorView(Object error) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 60, color: Colors.red),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red, fontSize: 14),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => ref.refresh(poIncompleteColorsProvider(widget.poKey)),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildColorsView(List<IncompleteColor> colors) {
    if (colors.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle, size: 60, color: Colors.green.shade600),
            const SizedBox(height: 16),
            Text(
              'No incomplete colors for PO ${widget.poKey}',
              style: const TextStyle(color: Colors.grey, fontSize: 16),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        TimelineBreadcrumb(path: widget.path),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${colors.length} incomplete color(s)',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              Text(
                'Last synced: ${_formatTime(_syncTime)}',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SingleChildScrollView(
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Order No')),
                  DataColumn(label: Text('Ship To')),
                  DataColumn(label: Text('PO')),
                  DataColumn(label: Text('Product')),
                  DataColumn(label: Text('Color')),
                  DataColumn(label: Text('Qty')),
                  DataColumn(label: Text('Size')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('ASANA Task')),
                ],
                rows: colors.map((color) {
                  return DataRow(
                    cells: [
                      DataCell(Text(color.orderNo)),
                      DataCell(Text(color.shipTo ?? '-')),
                      DataCell(Text(color.poNumber)),
                      DataCell(Text(color.product ?? '-')),
                      DataCell(Text(color.color)),
                      DataCell(Text(color.qty ?? '-')),
                      DataCell(Text(color.size ?? '-')),
                      DataCell(_buildStatusChip(color.status)),
                      DataCell(_buildAsanaCell(color.asanaTaskLink, color.asanaTaskName)),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusChip(String status) {
    final isFound = status == 'found_incomplete';
    return Chip(
      label: Text(
        isFound ? 'Found' : 'Not Found',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
      backgroundColor: isFound ? Colors.green : Colors.red,
    );
  }

  Widget _buildAsanaCell(String? link, String? taskName) {
    if (link == null || taskName == null) {
      return const Text('-', style: TextStyle(color: Colors.grey));
    }

    return GestureDetector(
      onTap: () => _launchUrl(link),
      child: Text(
        taskName,
        style: const TextStyle(
          color: Colors.blue,
          decoration: TextDecoration.underline,
          fontSize: 12,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Future<void> _launchUrl(String url) async {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open the ASANA link')),
    );
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}
