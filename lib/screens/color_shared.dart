import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import 'edit_color_screen.dart';

// Shared by the COLOR TABLES screen and its search results

// Ivory and lacquer red table: header tint, hairline row dividers, hover highlight.
// Scoped to this table only, so other screens keep their own DataTable styling.
Widget buildColorDataTable(
  BuildContext context, {
  required List<DataColumn> columns,
  required List<DataRow> rows,
  int? sortColumnIndex,
  bool sortAscending = true,
}) {
  return Theme(
    data: Theme.of(context).copyWith(
      dividerTheme: const DividerThemeData(color: AppColors.rowDivider, thickness: 1, space: 1),
      iconTheme: const IconThemeData(color: AppColors.headerText, size: 18),
    ),
    child: DataTable(
      sortColumnIndex: sortColumnIndex,
      sortAscending: sortAscending,
      headingRowColor: const WidgetStatePropertyAll(AppColors.headerFill),
      headingRowHeight: 48,
      headingTextStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.headerText,
      ),
      dataTextStyle: const TextStyle(fontSize: 14, color: AppColors.ink),
      dataRowMinHeight: 64,
      dataRowMaxHeight: 72,
      dividerThickness: 1,
      columnSpacing: 24,
      horizontalMargin: 20,
      columns: columns,
      rows: rows,
    ),
  );
}

// Rows alternate white and a very light warm tint; hover uses a slightly deeper tint
DataRow buildColorDataRow({required int index, required List<DataCell> cells}) {
  final base = index.isOdd ? AppColors.rowAlt : AppColors.surface;
  return DataRow(
    color: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.hovered) ? AppColors.rowHover : base,
    ),
    cells: cells,
  );
}

// Status text as a small pill chip; the text itself is unchanged
AppStatusTone statusToneFor(String value) {
  switch (value.trim().toLowerCase()) {
    case 'on going':
    case 'ongoing':
    case 'on-going':
      return AppStatusTone.ongoing;
    case 'done':
    case 'completed':
    case 'complete':
      return AppStatusTone.done;
    case 'late':
    case 'problem':
      return AppStatusTone.problem;
    default:
      return AppStatusTone.neutral;
  }
}

Widget buildStatusChip(String value) {
  if (value.trim().isEmpty) return Text(value);
  final tone = statusToneFor(value);
  return DecoratedBox(
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(AppRadius.chip),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Text(
        value,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: tone.foreground),
      ),
    ),
  );
}

// Convert sup_inchart acronyms to full names
String convertSupInchart(String? value) {
  if (value == null || value.isEmpty) return 'N/A';

  // Map of acronyms to full names
  const Map<String, String> acronymMap = {
    'TH': 'THIEN HONG',
    'TV': 'TAM VIET',
    'DT': 'DINH THIEU',
    'MH': 'MAIHOME',
  };

  // Split by comma and space, trim each part
  List<String> parts = value.split(',').map((e) => e.trim()).toList();

  // Convert each acronym to full name
  List<String> fullNames = parts.map((acronym) {
    return acronymMap[acronym.toUpperCase()] ?? acronym;
  }).toList();

  // Join with comma and space
  return fullNames.join(', ');
}

// Detail popup for a color row
void showColorDetailDialog(BuildContext context, Map<String, dynamic> item) {
  // Determine which database/table this item is from
  String? database = item['database'] ?? item['table_name'];
  bool isLogoColor = database == 'logo_color';

  // Logo records: main_color -> logo_color shape (no status/supplier/product_name)
  if (isLogoColor) {
    showAppDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: SelectableText((item['main_color'] ?? item['name'] ?? 'Details').toString()),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              buildColorDetailRow('STT', item['stt']),
              buildColorDetailRow('Main Color (TLC COLOR)', item['main_color'] ?? item['name']),
              buildColorDetailRow('Logo Color (LOGO COLOR)', item['logo_color']),
              buildColorDetailRow('Database', database),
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
    return;
  }

  // Handle different field names for Effect Statistics table
  String displayName = item['name'] ??
                      item['color_name'] ??
                      item['swatch_name'] ??
                      'Details';

  // Custom color and supplier items are recognised by their database name or their fields
  bool isCustomColor = (database?.toLowerCase().contains('custom') ?? false) ||
                      item['ref_color'] != null ||
                      item['code_items'] != null ||
                      item['date_signed_off'] != null ||
                      item['pro'] != null ||
                      item['po'] != null;

  // Check if this is a supplier table entry (has order_no field)
  bool isSupplierTable = item['order_no'] != null;

  showAppDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: SelectableText(displayName),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            buildColorDetailRow('ID', item['id']),

            // Supplier tables specific fields (thien_hong, tam_viet, dinh_thieu, mai_home)
            if (isSupplierTable) ...[
              buildColorDetailRow('Name', item['name']),
              buildColorDetailRow('Ref Color', item['ref_color']),
              buildColorDetailRow('ORDER NO.', item['order_no']),
              buildColorDetailRow('Date Signed Off', item['date_signed_off']),
              buildColorDetailRow('Status', item['status']),
              buildColorDetailRow('Pro', item['pro']),
              buildColorDetailRow('PO', item['po']),
              buildColorDetailRow('Product Name', item['product_name']),
              buildColorDetailRow('Notes', item['notes']),
            ] else if (isCustomColor) ...[
              buildColorDetailRow('Name', item['name']),
              buildColorDetailRow('Ref Color', item['ref_color']),
              buildColorDetailRow('Code Items', item['code_items']),
              buildColorDetailRow('Date Signed Off', item['date_signed_off']),
              buildColorDetailRow('Status', item['status']),
              buildColorDetailRow('PRO', item['pro']),
              buildColorDetailRow('PO', item['po']),
              buildColorDetailRow('Product Name', item['product_name']),
              buildColorDetailRow('Supplier', item['supplier']),
              buildColorDetailRow('Notes', item['notes']),
            ] else ...[
              // Other tables (Lacquer, Metal, Wood, Effect)
              buildColorDetailRow('Collection', item['collection']),
              buildColorDetailRow('Ref Tone Code', item['ref_tone_code']),
              buildColorDetailRow('Name', item['name']),
              buildColorDetailRow('Color Name', item['color_name']),
              buildColorDetailRow('Swatch Name', item['swatch_name']),
              buildColorDetailRow('Status', item['status']),
              buildColorDetailRow('Process', item['process']),
              buildColorDetailRow('Qty', item['qty']),
              buildColorDetailRow('Approved Day', item['approved_day']),
              buildColorDetailRow('Sup-inchart', convertSupInchart(item['sup_inchart'])),
              buildColorDetailRow('Notes', item['notes']),
            ],

            buildColorDetailRow('Database', database),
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

// One label/value line in the detail popup (value can be copied)
Widget buildColorDetailRow(String label, dynamic value) {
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
        Expanded(child: SelectableText(value.toString())),
      ],
    ),
  );
}

// Opens the edit screen; returns true when the item was saved
Future<bool> openColorEditScreen(BuildContext context, Map<String, dynamic> colorItem, String tableName) async {
  final result = await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => EditColorScreen(
        colorItem: colorItem,
        tableName: tableName,
      ),
    ),
  );
  return result == true;
}
