// ignore_for_file: avoid_print

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/product_data_models.dart';
import '../providers/product_data_provider.dart';
import '../services/api_service.dart';
import '../services/product_data_import.dart';
import '../theme/app_glass_dialog.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/product_cost_widgets.dart';
import 'product_data_screen.dart';

enum _DimsMenuAction { search, update, data }

class DimsScreen extends ConsumerStatefulWidget {
  const DimsScreen({super.key});

  @override
  ConsumerState<DimsScreen> createState() => _DimsScreenState();
}

class _DimsScreenState extends ConsumerState<DimsScreen> with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();
  Map<String, List<dynamic>>? _cachedData;
  bool _isLoading = false;
  String? _errorMessage;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Imported workbook data is used once it exists; the backend is only used before the first import
      final local = await ref.read(productDataProvider.future);
      if (local != null) {
        if (mounted) {
          setState(() {
            _cachedData = {'standard_dims': local.standard, 'custom_dims': local.custom};
            _isLoading = false;
          });
        }
        return;
      }

      print('🔄 Starting to load dims data...');
      final data = await _apiService.fetchAllDims();
      print('✓ Successfully loaded dims data');

      if (mounted) {
        setState(() {
          _cachedData = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('❌ Failed to load dims data: $e');

      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  void _onMenuAction(_DimsMenuAction action) {
    switch (action) {
      case _DimsMenuAction.search:
        showSearch(
          context: context,
          delegate: DimsSearchDelegate(localData: ref.read(productDataProvider).value),
        );
      case _DimsMenuAction.update:
        _updateData();
      case _DimsMenuAction.data:
        Navigator.push(context, MaterialPageRoute(builder: (_) => const ProductDataScreen()));
    }
  }

  // Picks a workbook, checks all three sheets, shows the summary, then replaces the stored data
  Future<void> _updateData() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
      withData: true,
      allowMultiple: false,
    );
    final file = picked?.files.single;
    if (file == null) return;
    final bytes = file.bytes;
    if (bytes == null) {
      await _showImportErrors(['The selected file could not be read.']);
      return;
    }

    final result = await _withBusy(
      'Reading workbook...',
      () => compute(parseProductWorkbook, ProductImportRequest(bytes, file.name)),
    );
    if (!mounted) return;
    final snapshot = result.snapshot;
    if (snapshot == null) {
      await _showImportErrors(result.errors);
      return;
    }

    final confirmed = await _confirmImport(file.name, snapshot, result.warnings);
    if (!confirmed || !mounted) return;

    try {
      await _withBusy('Saving data...', () => ref.read(productDataProvider.notifier).replaceAll(snapshot));
    } catch (e) {
      await _showImportErrors(['Could not save the data: $e']);
      return;
    }
    if (!mounted) return;

    await _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Updated: ${snapshot.standard.length} standard, '
          '${snapshot.custom.length} custom and ${snapshot.product.length} product rows.',
        ),
      ),
    );
  }

  // Runs [task] with a blocking progress popup on top
  Future<T> _withBusy<T>(String message, Future<T> Function() task) async {
    showAppDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _BusyDialog(message: message),
    );
    try {
      return await task();
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }
  }

  Future<bool> _confirmImport(String fileName, ProductDataSnapshot snapshot, List<String> warnings) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => GlassDialogSurface(
        header: GlassDialogHeader(
          title: const Text('Update data', style: GlassDialogHeader.titleStyle),
          caption: fileName,
          onClose: () => Navigator.pop(dialogContext, false),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _summaryLine('dims & w STANDARD', snapshot.standard.length),
            _summaryLine('CUSTOM', snapshot.custom.length),
            _summaryLine('DATA (PRODUCT DATA)', snapshot.product.length),
            const SizedBox(height: 12),
            const Text(
              'This replaces the current PACKAGE DIMS and PRODUCT DATA data.',
              style: TextStyle(fontSize: 14, color: AppColors.ink),
            ),
            if (warnings.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'Warnings',
                style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.headerText),
              ),
              const SizedBox(height: 6),
              for (final warning in warnings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• $warning', style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                ),
            ],
          ],
        ),
        actions: [
          GlassSecondaryButton(label: 'Cancel', onPressed: () => Navigator.pop(dialogContext, false)),
          GlassPrimaryButton(label: 'Update', onPressed: () => Navigator.pop(dialogContext, true)),
        ],
      ),
    );
    return confirmed == true;
  }

  Widget _summaryLine(String sheet, int rows) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Text('$sheet: $rows rows', style: const TextStyle(fontSize: 14, color: AppColors.ink)),
    );
  }

  Future<void> _showImportErrors(List<String> errors) {
    return showGlassDialog<void>(
      context: context,
      builder: (dialogContext) => GlassDialogSurface(
        header: GlassDialogHeader(
          title: const Text('Update failed', style: GlassDialogHeader.titleStyle),
          onClose: () => Navigator.pop(dialogContext),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Nothing was changed. Check the workbook and try again:',
              style: TextStyle(fontSize: 14, color: AppColors.ink),
            ),
            const SizedBox(height: 10),
            for (final error in errors)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(error, style: const TextStyle(fontSize: 14, color: AppColors.error)),
              ),
          ],
        ),
        actions: [
          GlassSecondaryButton(label: 'Close', onPressed: () => Navigator.pop(dialogContext)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const TlcAppBarTitle('PACKAGE DIMS'),
        actions: [
          PopupMenuButton<_DimsMenuAction>(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_rounded),
            onSelected: _onMenuAction,
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: _DimsMenuAction.search,
                child: _MenuRow(icon: Icons.search_rounded, label: 'Search'),
              ),
              PopupMenuItem(
                value: _DimsMenuAction.update,
                child: _MenuRow(icon: Icons.upload_file_rounded, label: 'Update data'),
              ),
              PopupMenuItem(
                value: _DimsMenuAction.data,
                child: _MenuRow(icon: Icons.table_chart_outlined, label: 'DATA'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          TabBar(
            controller: _tabController,
            labelColor: AppColors.ink,
            unselectedLabelColor: AppColors.muted,
            indicatorColor: AppColors.brand,
            tabs: const [
              Tab(text: 'STANDARD'),
              Tab(text: 'CUSTOM'),
            ],
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text('Loading package dimensions...'),
                        SizedBox(height: 8),
                        Text(
                          'This may take a few seconds',
                          style: TextStyle(fontSize: 12, color: AppColors.muted),
                        ),
                      ],
                    ),
                  )
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.error_outline_rounded, size: 64, color: AppColors.error),
                              const SizedBox(height: 16),
                              const Text(
                                'Error loading data',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: AppColors.error),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: _loadData,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildTabContent('standard'),
                          _buildTabContent('custom'),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent(String type) {
    if (_cachedData == null) {
      return const AppStateMessage(message: 'No data loaded');
    }

    final key = type == 'standard' ? 'standard_dims' : 'custom_dims';
    final data = _cachedData![key] ?? [];

    if (data.isEmpty) {
      return const AppStateMessage(message: 'No data available', icon: Icons.inbox_rounded);
    }

    return ListView.builder(
      itemCount: data.length,
      itemBuilder: (context, index) {
        final item = data[index];

        // Build dims string from individual measurements
        String dimsStr = 'N/A';
        if (item['length'] != null || item['width'] != null || item['height'] != null) {
          final l = item['length']?.toString() ?? '-';
          final w = item['width']?.toString() ?? '-';
          final h = item['height']?.toString() ?? '-';
          dimsStr = 'L$l x W$w x H$h';
        }

        return Card(
          clipBehavior: Clip.antiAlias,
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ListTile(
            hoverColor: AppColors.brand.withValues(alpha: 0.04),
            title: Text(
              item['product_name'] ?? 'N/A',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text('Dims: $dimsStr'),
                if (item['supplier'] != null)
                  Text('Supplier: ${item['supplier']}'),
              ],
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () {
              _showDetailDialog(context, item, type);
            },
          ),
        );
      },
    );
  }

  void _showDetailDialog(BuildContext context, Map<String, dynamic> item, String type) {
    showAppDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item['product_name'] ?? 'Details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('ID', item['id']),
              _buildDetailRow('Product Name', item['product_name']),

              // Standard dims fields
              if (type == 'standard') ...[
                _buildDetailRow('Collection', item['collection']),
                _buildDetailRow('Category', item['cat']),
                _buildDetailRow('Sub-Category', item['subcat']),
                _buildDetailRow('Status', item['status']),
                _buildDetailRow('Packaging', item['packaging']),
              ],

              // Custom dims fields
              if (type == 'custom') ...[
                _buildDetailRow('Order No', item['order_no']),
                _buildDetailRow('SKU', item['sku']),
                _buildDetailRow('Color', item['color']),
                _buildDetailRow('PO No', item['po_no']),
                _buildDetailRow('CBM', item['cbm']),
                _buildDetailRow('Packaging', item['packaging']),
                _buildProductionCostRow(item['production_cost']),
              ],

              // Common fields
              _buildDetailRow('Supplier', item['supplier']),
              const Divider(),
              _buildDetailRow('Length', item['length']),
              _buildDetailRow('Width', item['width']),
              _buildDetailRow('Height', item['height']),
              _buildDetailRow('Weight', item['weight']),
              _buildDetailRow('Net Weight', item['net_weight']),

              if (type == 'standard')
                _buildDetailRow('Date', item['ngay_thuc_hien']),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, dynamic value) {
    if (value == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value.toString())),
        ],
      ),
    );
  }

  // Production cost is hidden like COST in PRODUCT DATA: locked until the password is entered
  Widget _buildProductionCostRow(dynamic value) {
    if (value == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const SizedBox(
            width: 120,
            child: Text('Production Cost:', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          Expanded(child: Align(alignment: Alignment.centerLeft, child: CostValue(value: value.toString()))),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.ink),
        const SizedBox(width: 12),
        Text(label),
      ],
    );
  }
}

class _BusyDialog extends StatelessWidget {
  const _BusyDialog({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.dense),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: 16),
              Text(message),
            ],
          ),
        ),
      ),
    );
  }
}

// Search delegate for searching dims. Uses the imported data when there is one, otherwise the backend.
class DimsSearchDelegate extends SearchDelegate {
  DimsSearchDelegate({this.localData});

  final ProductDataSnapshot? localData;
  final ApiService _apiService = ApiService();

  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      IconButton(
        icon: const Icon(Icons.clear),
        onPressed: () {
          query = '';
        },
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () => close(context, null),
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    if (query.isEmpty) {
      return const AppStateMessage(message: 'Enter a search term', icon: Icons.search_rounded);
    }

    final local = localData;
    if (local != null) {
      return _buildResultList(context, _searchLocal(local, query));
    }

    return FutureBuilder<List<dynamic>>(
      future: _apiService.searchDims(query),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return AppStateMessage(
            message: 'Error: ${snapshot.error}',
            icon: Icons.error_outline_rounded,
            isError: true,
          );
        }

        if (snapshot.hasData) {
          return _buildResultList(context, snapshot.data!);
        }

        return const AppStateMessage(message: 'No data available', icon: Icons.inbox_rounded);
      },
    );
  }

  // Matches any field except the hidden production cost and the row id
  List<dynamic> _searchLocal(ProductDataSnapshot data, String text) {
    final needle = text.trim().toLowerCase();
    bool matches(Map<String, dynamic> item) {
      return item.entries.any((entry) =>
          entry.key != 'production_cost' &&
          entry.key != 'id' &&
          entry.value != null &&
          entry.value.toString().toLowerCase().contains(needle));
    }

    return [
      for (final item in data.standard)
        if (matches(item)) {...item, 'type': 'standard'},
      for (final item in data.custom)
        if (matches(item)) {...item, 'type': 'custom'},
    ];
  }

  Widget _buildResultList(BuildContext context, List<dynamic> results) {
    if (results.isEmpty) {
      return AppStateMessage(
        message: 'No results found for "$query"',
        icon: Icons.search_off_rounded,
      );
    }

    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (context, index) {
        final item = results[index];

        // Identify type based on fields present
        // Standard has: collection, cat, subcat, status, ngay_thuc_hien
        // Custom has: order_no, sku, color, po_no, cbm
        String type;
        if (item['type'] != null) {
          type = item['type'];
        } else if (item['collection'] != null || item['cat'] != null ||
                   item['subcat'] != null || item['status'] != null) {
          type = 'standard';
        } else if (item['order_no'] != null || item['sku'] != null ||
                   item['color'] != null || item['po_no'] != null || item['cbm'] != null) {
          type = 'custom';
        } else {
          type = 'unknown';
        }

        // Build dims string from individual measurements
        String dimsStr = 'N/A';
        if (item['length'] != null || item['width'] != null || item['height'] != null) {
          final l = item['length']?.toString() ?? '-';
          final w = item['width']?.toString() ?? '-';
          final h = item['height']?.toString() ?? '-';
          dimsStr = 'L$l x W$w x H$h';
        }

        return Card(
          clipBehavior: Clip.antiAlias,
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ListTile(
            hoverColor: AppColors.brand.withValues(alpha: 0.04),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    item['product_name'] ?? 'N/A',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: type == 'standard' ? Colors.blue : Colors.orange,
                    borderRadius: BorderRadius.circular(AppRadius.dense),
                  ),
                  child: Text(
                    type.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text('Dims: $dimsStr'),
                if (item['supplier'] != null)
                  Text('Supplier: ${item['supplier']}'),
                // Show additional info based on type
                if (type == 'standard' && item['collection'] != null)
                  Text('Collection: ${item['collection']}'),
                if (type == 'custom' && item['sku'] != null)
                  Text('SKU: ${item['sku']}'),
              ],
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () {
              _showDetailDialogSearch(context, item);
            },
          ),
        );
      },
    );
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    return buildResults(context);
  }

  void _showDetailDialogSearch(BuildContext context, Map<String, dynamic> item) {
    // Identify type based on fields present
    String type;
    if (item['type'] != null) {
      type = item['type'];
    } else if (item['collection'] != null || item['cat'] != null ||
               item['subcat'] != null || item['status'] != null) {
      type = 'standard';
    } else if (item['order_no'] != null || item['sku'] != null ||
               item['color'] != null || item['po_no'] != null || item['cbm'] != null) {
      type = 'custom';
    } else {
      type = 'unknown';
    }

    showAppDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item['product_name'] ?? 'Details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('ID', item['id']),
              _buildDetailRow('Product Name', item['product_name']),
              _buildDetailRow('Type', type),

              // Standard dims fields
              if (type == 'standard') ...[
                _buildDetailRow('Collection', item['collection']),
                _buildDetailRow('Category', item['cat']),
                _buildDetailRow('Sub-Category', item['subcat']),
                _buildDetailRow('Status', item['status']),
                _buildDetailRow('Packaging', item['packaging']),
              ],

              // Custom dims fields
              if (type == 'custom') ...[
                _buildDetailRow('Order No', item['order_no']),
                _buildDetailRow('SKU', item['sku']),
                _buildDetailRow('Color', item['color']),
                _buildDetailRow('PO No', item['po_no']),
                _buildDetailRow('CBM', item['cbm']),
                _buildDetailRow('Packaging', item['packaging']),
              ],

              // Common fields
              _buildDetailRow('Supplier', item['supplier']),
              const Divider(),
              _buildDetailRow('Length', item['length']),
              _buildDetailRow('Width', item['width']),
              _buildDetailRow('Height', item['height']),
              _buildDetailRow('Weight', item['weight']),
              _buildDetailRow('Net Weight', item['net_weight']),

              if (type == 'standard')
                _buildDetailRow('Date', item['ngay_thuc_hien']),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, dynamic value) {
    if (value == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value.toString())),
        ],
      ),
    );
  }
}
