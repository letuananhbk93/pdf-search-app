import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';  // Import Dio service
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import 'color_shared.dart';
import 'color_tables_sidebar.dart';
import 'color_upload_screen.dart';
import 'all_colors_history_screen.dart';

class ColorsScreen extends ConsumerStatefulWidget {
  const ColorsScreen({super.key});

  @override
  ConsumerState<ColorsScreen> createState() => _ColorsScreenState();
}

class _ColorsScreenState extends ConsumerState<ColorsScreen> {
  // Matches PO numbers like "PO12-25" (number, then year); compiled once
  static final RegExp _poPattern = RegExp(r'^PO(\d+)-(\d+)$', caseSensitive: false);

  // Same order as the sidebar tabs
  static final List<String> _tableNames = [for (final tab in kColorTableTabs) tab.tableName];

  // Sidebar: hover on desktop, overlay on touch
  static const double _desktopBreakpoint = 900;
  static const double _hotZoneWidth = 14; // desktop: pointer here opens the sidebar
  static const double _edgeSwipeWidth = 12; // touch: swipe right from here opens it; kept inside the table margin
  static const Duration _slideDuration = Duration(milliseconds: 200);
  static const Duration _hideDelay = Duration(milliseconds: 250);
  static const String _pinnedPrefKey = 'color_sidebar_pinned';

  final ApiService _apiService = ApiService();
  int _selectedTab = 0;
  // Tabs are built on their first visit and then kept alive, so switching back does not rebuild them
  final Set<int> _visitedTabs = {0};
  bool _sidebarOpen = false;
  bool _pinned = false; // desktop only
  bool? _usingMouse; // type of the last pointer seen; null until one is seen
  Timer? _hideTimer;
  final FocusNode _sidebarFocus = FocusNode(debugLabel: 'color-tables-sidebar');
  bool _sortAscending = false; // Default: highest No. first (descending)
  int _sortColumnIndex = 0; // Track which column is being sorted (0 = No., 5 = PO)
  // One request per table, reused on every rebuild (sorting etc.) instead of refetching
  final Map<String, Future<List<dynamic>>> _tableFutures = {};
  // Rows shown per tab: 50 at a time, more as the user scrolls to the end
  static const int _pageSize = 50;
  final Map<String, int> _visibleRowCounts = {};
  final Map<String, int> _tableRowTotals = {};
  final Map<String, ScrollController> _tableScrollControllers = {};
  String? _lastUpdateDate; // Track last update date
  Map<String, dynamic>? _asanaTasks; // ASANA task per custom color row id, null while loading
  String? _asanaError;

  @override
  void initState() {
    super.initState();
    _loadAllTables();
    _fetchLastUpdateDate();
    _loadAsanaTasks();
    _loadPinned();
  }

  Future<void> _loadPinned() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _pinned = prefs.getBool(_pinnedPrefKey) ?? false);
  }

  Future<void> _loadAsanaTasks() async {
    try {
      final tasks = await _apiService.fetchCustomColorAsanaTasks();
      if (!mounted) return;
      setState(() {
        _asanaTasks = tasks;
        _asanaError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _asanaError = e.toString());
    }
  }

  // Start (or restart) the request for one table
  void _loadTable(String tableName) {
    _tableFutures[tableName] = _apiService.fetchColorTable(tableName);
  }

  // Scroll controller per tab, so each tab remembers its own scroll position
  ScrollController _scrollControllerFor(String tableName) {
    return _tableScrollControllers.putIfAbsent(tableName, () {
      final controller = ScrollController();
      controller.addListener(() => _onTableScroll(tableName));
      return controller;
    });
  }

  // Add the next page when the user is near the bottom of the tab
  void _onTableScroll(String tableName) {
    final controller = _tableScrollControllers[tableName];
    if (controller == null || !controller.hasClients) return;
    final visible = _visibleRowCounts[tableName] ?? _pageSize;
    final total = _tableRowTotals[tableName] ?? 0;
    if (controller.position.extentAfter < 200 && visible < total) {
      setState(() => _visibleRowCounts[tableName] = visible + _pageSize);
    }
  }

  // Back to the first page (and the top) whenever the sort changes
  void _resetPaging() {
    _visibleRowCounts.clear();
    for (final controller in _tableScrollControllers.values) {
      if (controller.hasClients) controller.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _sidebarFocus.dispose();
    for (final controller in _tableScrollControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _loadAllTables() {
    for (final tableName in _tableNames) {
      _loadTable(tableName);
    }
  }

  // Fetch last update date from API
  Future<void> _fetchLastUpdateDate() async {
    try {
      // You'll need to add this method to your ApiService
      final updateInfo = await _apiService.getLastUpdateInfo('colors');
      if (!mounted) return;
      setState(() {
        _lastUpdateDate = updateInfo['last_update'] ?? 'Unknown';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _lastUpdateDate = 'Unknown';
      });
    }
  }

  // Sidebar state -------------------------------------------------------------

  // Mouse layout when the last pointer was a mouse/trackpad; before any pointer, the width decides
  bool _isMouseLayout(BuildContext context) {
    return _usingMouse ?? MediaQuery.sizeOf(context).width >= _desktopBreakpoint;
  }

  void _onPointer(PointerEvent event) {
    final mouse = event.kind != PointerDeviceKind.touch;
    if (mouse != _usingMouse) setState(() => _usingMouse = mouse);
  }

  void _openSidebar() {
    _hideTimer?.cancel();
    setState(() => _sidebarOpen = true);
    // Focus after the sidebar is built, so keys (arrows, Enter, Esc) reach it
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sidebarFocus.requestFocus();
    });
  }

  void _closeSidebar() {
    _hideTimer?.cancel();
    _sidebarFocus.unfocus();
    setState(() => _sidebarOpen = false);
  }

  void _toggleSidebar() => _sidebarOpen ? _closeSidebar() : _openSidebar();

  // Desktop hover: entering the hot zone or the sidebar opens it, leaving both closes it after a short delay
  void _onSidebarPointerEnter() {
    if (!_isMouseLayout(context)) return;
    _hideTimer?.cancel();
    if (!_sidebarOpen) _openSidebar();
  }

  void _onSidebarPointerExit() {
    if (!_isMouseLayout(context) || _pinned) return;
    _hideTimer?.cancel();
    _hideTimer = Timer(_hideDelay, () {
      if (mounted) setState(() => _sidebarOpen = false);
    });
  }

  Future<void> _setPinned(bool pinned) async {
    setState(() {
      _pinned = pinned;
      if (pinned) {
        _hideTimer?.cancel();
        _sidebarOpen = true;
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pinnedPrefKey, pinned);
  }

  void _selectTab(int index) {
    setState(() {
      _selectedTab = index;
      _visitedTabs.add(index);
      // Touch: the overlay closes after a pick. Desktop: it stays until the pointer leaves or Esc is pressed
      if (!_isMouseLayout(context)) _sidebarOpen = false;
    });
    if (!_isMouseLayout(context)) _sidebarFocus.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final mouseLayout = _isMouseLayout(context);
    final pinned = mouseLayout && _pinned;
    final sidebarVisible = pinned || _sidebarOpen;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final sidebarWidth = mouseLayout ? kColorSidebarWidth : kColorSidebarWidth.clamp(0, screenWidth * 0.85).toDouble();

    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(
        title: TlcAppBarTitle(kColorTableTabs[_selectedTab].label, letterSpacing: 0.6),
        shape: const Border(bottom: BorderSide(color: AppColors.tableBorder)),
        actions: [
          IconButton(
            icon: const Icon(Icons.view_sidebar_rounded),
            tooltip: 'Tables',
            onPressed: pinned ? null : _toggleSidebar,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            tooltip: 'More actions',

            onSelected: (String choice) {
              switch (choice) {
                case 'history':
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AllColorsHistoryScreen(),
                    ),
                  );
                  break;
                case 'upload':
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ColorUploadScreen(),
                    ),
                  ).then((_) {
                    // Reload data and update date after returning from upload
                    setState(_loadAllTables);
                    _fetchLastUpdateDate(); // Refresh the update date
                  });
                  break;
                case 'refresh':
                  setState(_loadAllTables);
                  _fetchLastUpdateDate(); // Also refresh the update date
                  break;
                case 'search':
                  showSearch(
                    context: context,
                    delegate: ColorSearchDelegate(
                      onChanged: (tableName) => setState(() => _loadTable(tableName)),
                    ),
                  );
                  break;
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'history',
                child: Row(
                  children: [
                    Icon(Icons.history, color: AppColors.muted),
                    SizedBox(width: 12),
                    Text('View All History'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'upload',
                child: Row(
                  children: [
                    Icon(Icons.upload_file, color: AppColors.muted),
                    SizedBox(width: 12),
                    Text('Upload Excel'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'refresh',
                child: Row(
                  children: [
                    Icon(Icons.refresh, color: AppColors.muted),
                    SizedBox(width: 12),
                    Text('Refresh'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'search',
                child: Row(
                  children: [
                    Icon(Icons.search, color: AppColors.muted),
                    SizedBox(width: 12),
                    Text('Search'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Listener(
        onPointerDown: _onPointer,
        onPointerHover: _onPointer,
        child: Stack(
          children: [
            // Content: pinned on desktop, it moves right to make room for the sidebar
            AnimatedPadding(
              padding: EdgeInsets.only(left: pinned ? kColorSidebarWidth : 0),
              duration: _slideDuration,
              curve: Curves.easeOutCubic,
              child: IndexedStack(
                index: _selectedTab,
                children: [
                  for (var i = 0; i < _tableNames.length; i++)
                    _visitedTabs.contains(i) ? _buildTab(_tableNames[i]) : const SizedBox.shrink(),
                ],
              ),
            ),

            // Desktop: thin hot zone on the left edge with a small handle; hover opens the sidebar
            if (mouseLayout && !pinned)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: _hotZoneWidth,
                child: MouseRegion(
                  opaque: false,
                  onEnter: (_) => _onSidebarPointerEnter(),
                  onExit: (_) => _onSidebarPointerExit(),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: IgnorePointer(
                      child: Container(
                        width: 4,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.brand.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Touch: light scrim behind the overlay sidebar; tapping it closes the sidebar
            if (!mouseLayout)
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: _sidebarOpen ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: IgnorePointer(
                    ignoring: !_sidebarOpen,
                    child: GestureDetector(
                      onTap: _closeSidebar,
                      child: const ColoredBox(color: Color(0x40000000)),
                    ),
                  ),
                ),
              ),

            // Touch: swipe right from the left edge opens the sidebar (a button also does)
            if (!mouseLayout && !sidebarVisible)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: _edgeSwipeWidth,
                child: GestureDetector(
                  onHorizontalDragEnd: (details) {
                    if ((details.primaryVelocity ?? 0) > 300) _openSidebar();
                  },
                ),
              ),

            // The sidebar: slides in from the left; it overlays the content and never resizes the table
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: sidebarWidth,
              child: AnimatedSlide(
                offset: sidebarVisible ? Offset.zero : const Offset(-1, 0),
                duration: _slideDuration,
                curve: Curves.easeOutCubic,
                child: IgnorePointer(
                  ignoring: !sidebarVisible,
                  child: ExcludeFocus(
                    excluding: !sidebarVisible,
                    child: GestureDetector(
                      // Touch: swiping the sidebar left closes it
                      onHorizontalDragEnd: mouseLayout
                          ? null
                          : (details) {
                              if ((details.primaryVelocity ?? 0) < -300) _closeSidebar();
                            },
                      child: ColorTablesSidebar(
                        isOpen: sidebarVisible,
                        selectedIndex: _selectedTab,
                        focusNode: _sidebarFocus,
                        onSelect: _selectTab,
                        onEscape: () {
                          if (!pinned) _closeSidebar();
                        },
                        updatedText: _lastUpdateDate == null ? null : 'Updated: $_lastUpdateDate',
                        pinned: mouseLayout ? _pinned : null,
                        onPinToggle: () => _setPinned(!_pinned),
                        onPointerEnter: _onSidebarPointerEnter,
                        onPointerExit: _onSidebarPointerExit,
                      ),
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

  Widget _buildTab(String tableName) {
    return FutureBuilder<List<dynamic>>(
      future: _tableFutures[tableName],
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text('Loading $tableName...'),
              ],
            ),
          );
        }
        if (snapshot.hasError) {
          return Center(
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
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.error),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => setState(() => _loadTable(tableName)),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final data = snapshot.data ?? [];

        if (data.isEmpty) {
          return const AppStateMessage(
            message: 'No data available',
            icon: Icons.inbox_rounded,
          );
        }

        // Filter out items where name field is null
        // For Effect Statistics table, check 'color_name', otherwise check 'name'
        final filteredData = data.where((item) {
          if (tableName == 'effect_color_swatch_statistics') {
            return item['color_name'] != null;
          } else {
            return item['name'] != null;
          }
        }).toList();

        if (filteredData.isEmpty) {
          return const AppStateMessage(
            message: 'No data available',
            icon: Icons.inbox_rounded,
          );
        }

        // Create a sorted list with indices
        List<MapEntry<int, Map<String, dynamic>>> indexedData = [];
        for (int i = 0; i < filteredData.length; i++) {
          indexedData.add(MapEntry(i + 1, filteredData[i]));
        }

        // Sort based on current sort column and order
        if (_sortColumnIndex == 0) {
          // Sort by No. (original order)
          if (!_sortAscending) {
            indexedData = indexedData.reversed.toList();
          }
        } else if (_sortColumnIndex == 5) {
          // Sort by PO column by year first, then by number
          indexedData.sort((a, b) {
            // Extract PO values
            final aItem = a.value;
            final bItem = b.value;

            bool aIsCustomOrSupplier = aItem['ref_color'] != null ||
                                      aItem['code_items'] != null ||
                                      aItem['date_signed_off'] != null ||
                                      aItem['pro'] != null ||
                                      aItem['po'] != null;

            bool bIsCustomOrSupplier = bItem['ref_color'] != null ||
                                      bItem['code_items'] != null ||
                                      bItem['date_signed_off'] != null ||
                                      bItem['pro'] != null ||
                                      bItem['po'] != null;

            String aPoValue = aIsCustomOrSupplier ? (aItem['po']?.toString() ?? '') : '';
            String bPoValue = bIsCustomOrSupplier ? (bItem['po']?.toString() ?? '') : '';

            // Handle empty PO values - always put them at the bottom
            bool aIsEmpty = aPoValue.isEmpty;
            bool bIsEmpty = bPoValue.isEmpty;

            if (aIsEmpty && bIsEmpty) {
              return 0; // Both empty, keep original order
            } else if (aIsEmpty) {
              return 1; // A is empty, put it after B
            } else if (bIsEmpty) {
              return -1; // B is empty, put it after A
            }

            // Parse PO pattern "POx-yy"
            final aMatch = _poPattern.firstMatch(aPoValue);
            final bMatch = _poPattern.firstMatch(bPoValue);

            int result = 0;

            if (aMatch != null && bMatch != null) {
              // Both match the POx-yy pattern
              int aNumber = int.parse(aMatch.group(1)!);
              int aYear = int.parse(aMatch.group(2)!);
              int bNumber = int.parse(bMatch.group(1)!);
              int bYear = int.parse(bMatch.group(2)!);

              // Sort by year first (descending), then by number (ascending)
              if (aYear != bYear) {
                result = bYear.compareTo(aYear); // Descending year order
              } else {
                result = aNumber.compareTo(bNumber); // Ascending number order
              }
            } else {
              // Fallback to alphabetical comparison
              result = aPoValue.toLowerCase().compareTo(bPoValue.toLowerCase());
            }

            return _sortAscending ? result : -result;
          });
        }

        // Only build the first page of rows; more are added as the user scrolls down
        _tableRowTotals[tableName] = indexedData.length;
        final visibleEntries = indexedData.take(_visibleRowCounts[tableName] ?? _pageSize).toList();

        // Table sits in a white card with a thin border and a very light shadow
        return Padding(
          padding: colorTableMargin(context),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.tableBorder),
              boxShadow: AppTheme.softShadow,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: SingleChildScrollView(
                scrollDirection: Axis.vertical,
                controller: _scrollControllerFor(tableName),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: buildColorDataTable(
                    context,
                    sortColumnIndex: _sortColumnIndex,
                    sortAscending: _sortAscending,
                    columns: [
                      DataColumn(
                        label: const Text('No.'),
                        onSort: (columnIndex, ascending) {
                          setState(() {
                            _sortColumnIndex = 0; // No. column index
                            _sortAscending = ascending;
                            _resetPaging();
                          });
                        },
                      ),
                      const DataColumn(label: Text('Color Item')),
                      const DataColumn(label: Text('Status')),
                      const DataColumn(label: Text('Supplier')),
                      DataColumn(
                        label: const Text('PO'),
                        onSort: (columnIndex, ascending) {
                          setState(() {
                            _sortColumnIndex = 5; // PO column index
                            _sortAscending = ascending;
                            _resetPaging();
                          });
                        },
                      ),
                      const DataColumn(label: Text('Notes')),
                      const DataColumn(label: Text('ASANA Task')),
                      const DataColumn(label: Text('Actions')),
                    ],
                    rows: visibleEntries.asMap().entries.map((rowEntry) {
                      // Zebra striping: alternate rows get a light warm tint
                      final entry = rowEntry.value;
                      final no = entry.key;
                      final item = entry.value;

                      // Handle different field names for Effect Statistics table
                      String displayName = item['name'] ??
                                          item['color_name'] ??
                                          item['swatch_name'] ??
                                          'N/A';

                      // Determine if this is custom_color or supplier tables
                      bool isCustomColor = item['ref_color'] != null ||
                                          item['code_items'] != null ||
                                          item['date_signed_off'] != null ||
                                          item['pro'] != null ||
                                          item['po'] != null;

                      // Check if this is a supplier table (thien_hong, tam_viet, dinh_thieu, mai_home)
                      bool isSupplierTable = tableName == 'thien_hong' ||
                                             tableName == 'tam_viet' ||
                                             tableName == 'dinh_thieu' ||
                                             tableName == 'mai_home';

                      // For custom_color and supplier tables, status is 'status', for others it's also 'status'
                      // For supplier tables, we display 'status' directly
                      String statusValue = isSupplierTable ? (item['status'] ?? '') :
                                           isCustomColor ? (item['pro'] ?? '') :
                                           (item['status'] ?? '');

                      // For supplier tables, supplier field doesn't exist (or could be derived from table name)
                      // For custom_color use 'supplier', for others use sup_inchart
                      String supplierValue = isSupplierTable ? _getSupplierName(tableName) :
                                            isCustomColor ? (item['supplier'] ?? '') :
                                            convertSupInchart(item['sup_inchart']);

                      // Extract PO value for tables that have it
                      String poValue = (isCustomColor || isSupplierTable) ? (item['po']?.toString() ?? '') : '';

                      String notes = item['notes']?.toString() ?? '';

                      return buildColorDataRow(
                        index: rowEntry.key,
                        cells: [
                          DataCell(
                            colorTextCell(
                              Text(
                                no.toString(),
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.rowNumber,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                            onTap: () => showColorDetailDialog(context, item),
                          ),
                          DataCell(
                            colorTextCell(
                              ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: colorNameMaxWidth(context)),
                                child: Text(
                                  displayName,
                                  softWrap: true,
                                  style: colorNameStyle,
                                ),
                              ),
                            ),
                            onTap: () => showColorDetailDialog(context, item),
                          ),
                          DataCell(colorTextCell(buildStatusChip(statusValue)), onTap: () => showColorDetailDialog(context, item)),
                          DataCell(
                            colorTextCell(
                              Text(
                                supplierValue,
                                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.ink),
                              ),
                            ),
                            onTap: () => showColorDetailDialog(context, item),
                          ),
                          DataCell(
                            colorTextCell(
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 120),
                                child: Text(
                                  poValue,
                                  softWrap: true,
                                ),
                              ),
                            ),
                            onTap: () => showColorDetailDialog(context, item),
                          ),
                          DataCell(
                            colorTextCell(
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 300),
                                child: Text(
                                  notes,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 14.5, color: AppColors.textSecondary),
                                ),
                              ),
                            ),
                            onTap: () => showColorDetailDialog(context, item),
                          ),
                          DataCell(_buildAsanaCell(item)),
                          DataCell(
                            IconButton(
                              icon: const Icon(Icons.edit, color: AppColors.link),
                              hoverColor: AppColors.headerFill,
                              onPressed: () => _navigateToEditScreen(context, item, tableName),
                              tooltip: 'Edit',
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAsanaCell(Map<String, dynamic> item) {
    if (_asanaError != null) {
      return const Text('Unavailable', style: TextStyle(color: AppColors.muted));
    }
    if (_asanaTasks == null) {
      return const Text('...', style: TextStyle(color: AppColors.muted));
    }
    final task = _asanaTasks!['${item['id']}'] as Map<String, dynamic>?;
    if (task == null) {
      return const Text('-', style: TextStyle(color: AppColors.muted));
    }
    final link = task['task_link'] as String?;
    if (task['status'] == 'found_incomplete' && link != null) {
      return _AsanaTaskLink(
        label: task['task_name'] as String? ?? 'Open ASANA task',
        onTap: () => _openAsanaLink(link),
      );
    }
    if (task['status'] == 'all_complete') {
      return const Text('Completed', style: TextStyle(color: AppColors.muted));
    }
    return const Text('Not found', style: TextStyle(color: AppColors.error));
  }

  Future<void> _openAsanaLink(String url) async {
    final opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the ASANA link')),
      );
    }
  }

  // Get supplier name from table name
  String _getSupplierName(String tableName) {
    switch (tableName) {
      case 'thien_hong':
        return 'THIEN HONG';
      case 'tam_viet':
        return 'TAM VIET';
      case 'dinh_thieu':
        return 'DINH THIEU';
      case 'mai_home':
        return 'MAIHOME';
      default:
        return '';
    }
  }

  // Navigate to edit screen
  void _navigateToEditScreen(BuildContext context, Map<String, dynamic> colorItem, String tableName) async {
    // If changes were made, reload that table
    if (await openColorEditScreen(context, colorItem, tableName)) {
      setState(() => _loadTable(tableName));
      if (tableName == 'custom_color') _loadAsanaTasks();
    }
  }
}

// ASANA task link: red, underlined only while hovered (web)
class _AsanaTaskLink extends StatefulWidget {
  const _AsanaTaskLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_AsanaTaskLink> createState() => _AsanaTaskLinkState();
}

class _AsanaTaskLinkState extends State<_AsanaTaskLink> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: InkWell(
        onTap: widget.onTap,
        child: Text(
          widget.label,
          style: TextStyle(
            color: AppColors.link,
            decoration: _hovering ? TextDecoration.underline : TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

// Search delegate for searching across all color databases
class ColorSearchDelegate extends SearchDelegate {
  ColorSearchDelegate({this.onChanged});

  final ApiService _apiService = ApiService();
  // Called with the table name after an item is edited from the results
  final void Function(String tableName)? onChanged;
  // Results per query, so showing the same search again does not send another request
  final Map<String, Future<List<dynamic>>> _searchCache = {};

  // Runs only when the user submits (Enter), so one search sends one request
  Future<List<dynamic>> _searchFor(String searchText) {
    return _searchCache.putIfAbsent(searchText, () async {
      try {
        return await _apiService.searchColors(searchText);
      } catch (e) {
        _searchCache.remove(searchText);
        rethrow;
      }
    });
  }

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
      return const AppStateMessage(
        message: 'Enter a search term',
        icon: Icons.search_rounded,
      );
    }

    return FutureBuilder<List<dynamic>>(
      future: _searchFor(query),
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
          final results = snapshot.data!;

          if (results.isEmpty) {
            return AppStateMessage(
              message: 'No results found for "$query"',
              icon: Icons.search_off_rounded,
            );
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  'Search Results (${results.length} items)',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: colorTableMargin(context),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: AppColors.tableBorder),
                      boxShadow: AppTheme.softShadow,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.vertical,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: buildColorDataTable(
                            context,
                            columns: const [
                              DataColumn(label: Text('No.')),
                              DataColumn(label: Text('Color Item')),
                              DataColumn(label: Text('Status')),
                              DataColumn(label: Text('Supplier')),
                              DataColumn(label: Text('Notes')),
                              DataColumn(label: Text('Actions')),
                            ],
                            rows: results.asMap().entries.map((entry) {
                              final index = entry.key + 1;
                              final item = entry.value;

                              // Determine which database this item is from
                              String? database = item['database'] ?? item['table_name'];
                              bool isLogoColor = database == 'logo_color';
                              bool isCustomColor = database?.toLowerCase().contains('custom') ?? false;

                              // Logo records have main_color -> logo_color shape
                              String displayName = isLogoColor
                                  ? (item['main_color'] ?? item['name'] ?? 'N/A').toString()
                                  : (item['name'] ??
                                      item['color_name'] ??
                                      item['swatch_name'] ??
                                      'N/A').toString();

                              String statusValue = isLogoColor
                                  ? (item['logo_color'] ?? '').toString()
                                  : (isCustomColor ? (item['pro'] ?? '') : (item['status'] ?? '')).toString();
                              String supplierValue = isLogoColor
                                  ? 'LOGO / LAMP'
                                  : (isCustomColor ? (item['supplier'] ?? '') : convertSupInchart(item['sup_inchart'])).toString();
                              String notes = isLogoColor ? '' : (item['notes']?.toString() ?? '');

                              // Determine the table name for edit navigation
                              String tableName = database ?? 'lacquer_fin';

                              return buildColorDataRow(
                                index: entry.key,
                                cells: [
                                  DataCell(
                                    colorTextCell(
                                      Text(
                                        index.toString(),
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.rowNumber,
                                          fontFeatures: [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                    ),
                                    onTap: () => showColorDetailDialog(context, item),
                                  ),
                                  DataCell(
                                    colorTextCell(
                                      ConstrainedBox(
                                        constraints: BoxConstraints(maxWidth: colorNameMaxWidth(context)),
                                        child: Text(
                                          displayName,
                                          softWrap: true,
                                          style: colorNameStyle,
                                        ),
                                      ),
                                    ),
                                    onTap: () => showColorDetailDialog(context, item),
                                  ),
                                  DataCell(colorTextCell(buildStatusChip(statusValue)), onTap: () => showColorDetailDialog(context, item)),
                                  DataCell(
                                    colorTextCell(
                                      Text(
                                        supplierValue,
                                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.ink),
                                      ),
                                    ),
                                    onTap: () => showColorDetailDialog(context, item),
                                  ),
                                  DataCell(
                                    colorTextCell(
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(maxWidth: 300),
                                        child: Text(
                                          notes,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 14.5, color: AppColors.textSecondary),
                                        ),
                                      ),
                                    ),
                                    onTap: () => showColorDetailDialog(context, item),
                                  ),
                                  DataCell(
                                    IconButton(
                                      icon: Icon(
                                        isLogoColor ? Icons.branding_watermark : Icons.edit,
                                        color: isLogoColor ? AppColors.muted : AppColors.link,
                                      ),
                                      hoverColor: AppColors.headerFill,
                                      onPressed: isLogoColor
                                          ? null
                                          : () => _navigateToEditScreen(context, item, tableName),
                                      tooltip: isLogoColor ? 'Logo mapping (read-only)' : 'Edit',
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        return const AppStateMessage(
          message: 'No data available',
          icon: Icons.inbox_rounded,
        );
      },
    );
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    // While typing, no request is sent; the user presses Enter to search
    if (query.isEmpty) {
      return buildResults(context);
    }
    return const AppStateMessage(
      message: 'Press Enter to search',
      icon: Icons.keyboard_return_rounded,
    );
  }

  // Navigate to edit screen (for search delegate)
  void _navigateToEditScreen(BuildContext context, Map<String, dynamic> colorItem, String tableName) async {
    // If changes were made, let the main screen reload this table
    if (await openColorEditScreen(context, colorItem, tableName)) {
      onChanged?.call(tableName);
    }
  }
}
