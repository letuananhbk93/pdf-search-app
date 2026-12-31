import 'product_import_config.dart';

/// The imported data: one list of row maps per dataset. Field names follow [kStandardSheet] etc.
/// Every row also has an 'id' (the row number in the workbook).
class ProductDataSnapshot {
  const ProductDataSnapshot({
    required this.importedAt,
    required this.sourceName,
    required this.standard,
    required this.custom,
    required this.product,
  });

  final DateTime importedAt;
  final String sourceName;
  final List<Map<String, dynamic>> standard;
  final List<Map<String, dynamic>> custom;
  final List<Map<String, dynamic>> product;

  Map<String, dynamic> toJson() => {
        'version': 1,
        'imported_at': importedAt.toIso8601String(),
        'source_name': sourceName,
        kStandardKey: standard,
        kCustomKey: custom,
        kProductKey: product,
      };

  factory ProductDataSnapshot.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> rows(String key) => [
          for (final row in (json[key] as List<dynamic>? ?? const []))
            Map<String, dynamic>.from(row as Map),
        ];
    return ProductDataSnapshot(
      importedAt: DateTime.tryParse(json['imported_at'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
      sourceName: json['source_name'] as String? ?? '',
      standard: rows(kStandardKey),
      custom: rows(kCustomKey),
      product: rows(kProductKey),
    );
  }
}

/// Result of checking one workbook. [snapshot] is null when [errors] is not empty; nothing is then stored.
class ProductImportResult {
  const ProductImportResult({this.snapshot, this.errors = const [], this.warnings = const []});

  final ProductDataSnapshot? snapshot;
  final List<String> errors;
  final List<String> warnings;
}
