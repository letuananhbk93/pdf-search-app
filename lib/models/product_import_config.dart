// One place for the workbook layout the PACKAGE DIMS / PRODUCT DATA import expects.
// Columns are found by header name (never by letter), so moving columns or rows does not break the import.

/// How a cell value is stored in the app.
enum ProductFieldKind { text, number, date }

/// One column the app reads. [key] is the map key the screens use; [header] is the name in the file.
class ProductField {
  const ProductField(this.key, this.header, {this.aliases = const [], this.kind = ProductFieldKind.text});

  final String key;
  final String header;

  /// Other accepted spellings. Matched after the same normalisation as [header].
  final List<String> aliases;
  final ProductFieldKind kind;

  List<String> get names => [header, ...aliases];
}

/// One sheet of the workbook and the columns read from it.
class ProductSheet {
  const ProductSheet(this.name, this.fields);

  /// Sheet name as shown in Excel. Matched case-insensitively and trimmed.
  final String name;
  final List<ProductField> fields;
}

/// The header row is searched within the first rows of each sheet.
const int kHeaderScanRows = 20;

/// Keys of the three datasets inside the stored snapshot.
const String kStandardKey = 'standard';
const String kCustomKey = 'custom';
const String kProductKey = 'product';

const ProductSheet kStandardSheet = ProductSheet('dims & w STANDARD', [
  ProductField('collection', 'COLLECTION'),
  ProductField('cat', 'CAT'),
  ProductField('subcat', 'SUBCAT'),
  ProductField('status', 'STATUS'),
  ProductField('product_name', 'PRODUCT NAME'),
  ProductField('packaging', 'PACKAGING'),
  ProductField('supplier', 'SUPPLIER'),
  ProductField('length', 'Length', kind: ProductFieldKind.number),
  ProductField('width', 'Width', kind: ProductFieldKind.number),
  ProductField('height', 'Height', aliases: ['Hight'], kind: ProductFieldKind.number),
  ProductField('weight', 'Weight', kind: ProductFieldKind.number),
  ProductField('net_weight', 'Net weight', kind: ProductFieldKind.number),
  ProductField('ngay_thuc_hien', 'Ngày thực hiện', kind: ProductFieldKind.date),
  ProductField('note', 'NOTE'),
]);

const ProductSheet kCustomSheet = ProductSheet('CUSTOM', [
  ProductField('ship_to', 'SHIP TO'),
  ProductField('order_no', 'ORDER NO.'),
  ProductField('sku', 'SKU'),
  ProductField('product_name', 'PRODUCT NAME'),
  ProductField('color_1', 'COLOR 1'),
  ProductField('color', 'COLOR'),
  ProductField('product_name_color', 'PRODUCT NAME&COLOR'),
  ProductField('po_no', 'PO NO.'),
  ProductField('length', 'Length', kind: ProductFieldKind.number),
  ProductField('width', 'Width', kind: ProductFieldKind.number),
  ProductField('height', 'Height', aliases: ['Hight'], kind: ProductFieldKind.number),
  ProductField('weight', 'Weight', kind: ProductFieldKind.number),
  ProductField('cbm', 'CBM', kind: ProductFieldKind.number),
  ProductField('supplier', 'SUPPLIER'),
  ProductField('packaging', 'PACKAGING'),
  ProductField('note', 'NOTE'),
  ProductField('production_cost', 'PRODUCTION COST', kind: ProductFieldKind.number),
]);

const ProductSheet kProductSheet = ProductSheet('DATA', [
  ProductField('collection', 'COLLECTION'),
  ProductField('type', 'TYPE'),
  ProductField('cat', 'CAT'),
  ProductField('subcat', 'SUBCAT'),
  ProductField('status', 'STATUS'),
  ProductField('item_no', 'ITEM NO.'),
  ProductField('product_name', 'PRODUCT NAME'),
  ProductField('color', 'COLOR'),
  ProductField('color_detail', 'COLOR DETAIL'),
  ProductField('base_hardware', 'BASE/HARDWARE'),
  ProductField('dimensions_inch', 'DIMENSIONS(inch)'),
  ProductField('dimensions_lxwxh', 'DIMENSIONS(LxWxH)'),
  ProductField('length', 'Length', kind: ProductFieldKind.number),
  ProductField('width', 'Width', kind: ProductFieldKind.number),
  ProductField('height', 'Hight', aliases: ['Height'], kind: ProductFieldKind.number),
  ProductField('cost', 'COST', kind: ProductFieldKind.number),
  ProductField('metal', 'METAL'),
]);

/// The three sheets one workbook update reads, keyed by dataset.
const Map<String, ProductSheet> kProductSheets = {
  kStandardKey: kStandardSheet,
  kCustomKey: kCustomSheet,
  kProductKey: kProductSheet,
};
