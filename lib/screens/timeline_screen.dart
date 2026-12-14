import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/timeline_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_side_nav.dart';
import '../widgets/app_widgets.dart';
import '../widgets/timeline_widgets.dart';
import 'projects_screen.dart' show ProcessSearchDelegate;
import 'timeline_detail_screens.dart';

/// TIMELINE. Year sidebar (same pattern as COLOR TABLES) with the selected year's PO cards in the content,
/// Reload from Google Drive, and the manual upload fallback.
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {

  final TimelineService _service = TimelineService();
  late Future<Map<String, dynamic>> _future = _service.fetchYears();
  Map<String, dynamic>? _status;
  Timer? _poller;
  /// Year whose PO cards are shown. Null until the user picks one, which means the latest year.
  int? _selectedYear;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }

  void _loadYears() => setState(() => _future = _service.fetchYears());

  Future<void> _refreshStatus() async {
    final Map<String, dynamic> status;
    try {
      status = await _service.fetchStatus();
    } on TimelineException {
      return; // The next poll tick tries again.
    }
    if (!mounted) return;

    final wasRunning = _status?['running'] == true;
    setState(() => _status = status);
    if (status['running'] == true) {
      _poller ??= Timer.periodic(const Duration(seconds: 3), (_) => _refreshStatus());
      return;
    }
    _poller?.cancel();
    _poller = null;
    if (wasRunning) {
      _loadYears();
      _showSyncErrors(status);
    }
  }

  Future<void> _reload() async {
    try {
      await _service.startReload();
    } on TimelineException catch (e) {
      _showMessage(e.message);
      return;
    }
    await _refreshStatus();
  }

  Future<void> _uploadFile() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
      withData: true,
      allowMultiple: false,
    );
    final file = picked?.files.single;
    if (file == null) return;

    final Map<String, dynamic> preview;
    try {
      preview = await _service.previewUpload(file);
    } on TimelineException catch (e) {
      _showMessage(e.message);
      return;
    }
    if (!mounted) return;

    final save = await showAppDialog<bool>(
      context: context,
      builder: (_) => _UploadPreviewDialog(preview: preview),
    );
    if (save != true || !mounted) return;

    try {
      await _service.saveUpload(file, allowOlder: preview['older_than_stored'] == true);
    } on TimelineException catch (e) {
      _showMessage(e.message);
      return;
    }
    _showMessage('Saved ${preview['po_key']}');
    _loadYears();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showSyncErrors(Map<String, dynamic> status) {
    final errors = List<Map<String, dynamic>>.from(status['errors'] as List);
    if (errors.isEmpty) return;
    showAppDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('${errors.length} file(s) could not be updated'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final error in errors)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text('${error['file'] ?? 'Sync'}: ${error['error']}'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final running = _status?['running'] == true;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final years = data == null ? const <int>[] : List<int>.from(data['years'] as List);
        final selected = _currentYear(years);
        return AppSideNavLayout(
          title: 'TIMELINE',
          pinStorageKey: 'timeline_sidebar_pinned',
          items: [
            for (final year in years)
              AppSideNavItem(
                id: '$year',
                label: '$year',
                icon: Icons.calendar_month_rounded,
                badge: year == DateTime.now().year ? 'Now' : null,
                badgeAccent: true,
              ),
          ],
          selectedId: selected == null ? null : '$selected',
          onSelect: (id) => setState(() => _selectedYear = int.parse(id)),
          appBarBuilder: (context, onToggleSidebar) => AppBar(
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Flexible(child: TlcAppBarTitle('TIMELINE')),
                if (selected != null) ...[
                  const SizedBox(width: 10),
                  Text(
                    '$selected',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.brand),
                  ),
                ],
              ],
            ),
            shape: const Border(bottom: BorderSide(color: AppColors.tableBorder)),
            actions: [
              IconButton(
                icon: const Icon(Icons.view_sidebar_rounded),
                tooltip: 'Years',
                onPressed: onToggleSidebar,
              ),
              IconButton(
                icon: const Icon(Icons.search_rounded),
                tooltip: 'Search',
                onPressed: () => showSearch(context: context, delegate: ProcessSearchDelegate()),
              ),
              IconButton(
                icon: const Icon(Icons.upload_file_rounded),
                tooltip: 'Upload Excel (fallback)',
                onPressed: running ? null : _uploadFile,
              ),
              TextButton.icon(
                icon: const Icon(Icons.sync_rounded),
                label: const Text('Reload'),
                onPressed: running ? null : _reload,
              ),
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (running) _buildProgress(),
              Expanded(child: _buildContent(snapshot, selected)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProgress() {
    final total = (_status?['total'] as num?)?.toInt() ?? 0;
    final done = (_status?['done'] as num?)?.toInt() ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${_status?['message'] ?? 'Syncing...'}'),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: total > 0 ? done / total : null),
        ],
      ),
    );
  }

  /// The year whose PO cards are shown: the picked year, or the latest year until the user picks one.
  int? _currentYear(List<int> years) {
    if (years.isEmpty) return null;
    return years.contains(_selectedYear) ? _selectedYear : years.reduce((a, b) => a > b ? a : b);
  }

  Widget _buildContent(AsyncSnapshot<Map<String, dynamic>> snapshot, int? selected) {
    if (snapshot.hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 60, color: AppColors.error),
            const SizedBox(height: 16),
            Text('${snapshot.error}', style: const TextStyle(color: AppColors.error), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _loadYears, child: const Text('Retry')),
          ],
        ),
      );
    }
    if (snapshot.data == null) return const Center(child: CircularProgressIndicator());
    if (selected == null) {
      return const AppStateMessage(
        message: 'No timeline data yet. Press Reload to load it from Google Drive.',
        icon: Icons.timeline_rounded,
      );
    }
    return TimelinePoPanel(
      key: ValueKey(selected),
      year: selected,
      path: ['TIMELINE', '$selected'],
    );
  }
}

class _UploadPreviewDialog extends StatelessWidget {
  const _UploadPreviewDialog({required this.preview});

  final Map<String, dynamic> preview;

  @override
  Widget build(BuildContext context) {
    final suppliers = List<Map<String, dynamic>>.from(preview['suppliers'] as List);
    final ignored = List<String>.from(preview['ignored_sheets'] as List);
    final stored = preview['stored'] as Map<String, dynamic>?;
    final older = preview['older_than_stored'] == true;
    final pct = (preview['overall_pct'] as num).toDouble();

    return AlertDialog(
      title: Text('PO${preview['po_no']} (${preview['year']}) preview'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('File: ${preview['file_name']}'),
              const SizedBox(height: 6),
              Text('Suppliers: ${preview['supplier_count']}    Products: ${preview['product_count']}'),
              const SizedBox(height: 6),
              Text('Overall: ${pct.round()}%', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: (pct / 100).clamp(0.0, 1.0),
                color: timelineProgressColor(pct),
                backgroundColor: AppColors.placeholder,
              ),
              const SizedBox(height: 12),
              for (final supplier in suppliers)
                Text('${supplier['name']}: ${supplier['products']} products, '
                    '${supplier['stages']} stages (${(supplier['pct'] as num).round()}%)'),
              if (ignored.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Ignored sheets: ${ignored.join(', ')}', style: const TextStyle(color: AppColors.muted)),
              ],
              if (stored != null) ...[
                const SizedBox(height: 8),
                Text('Currently stored: ${stored['file_name']}'),
              ],
              if (older) ...[
                const SizedBox(height: 8),
                Text(
                  'This file is older than the stored one (${stored?['file_date'] ?? 'unknown date'}). '
                  'Saving will overwrite newer data.',
                  style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.bold),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(older ? 'Overwrite anyway' : 'Save'),
        ),
      ],
    );
  }
}
