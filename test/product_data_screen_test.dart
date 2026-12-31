import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_search_app/models/product_data_models.dart';
import 'package:pdf_search_app/providers/product_data_provider.dart';
import 'package:pdf_search_app/screens/product_data_screen.dart';
import 'package:pdf_search_app/services/product_cost_lock.dart';

class _FakeProductData extends ProductDataNotifier {
  _FakeProductData(this.snapshot);

  final ProductDataSnapshot snapshot;

  @override
  Future<ProductDataSnapshot?> build() async => snapshot;
}

ProductDataSnapshot _snapshot() {
  final product = [
    {'id': 3, 'item_no': 'SECRET-1', 'product_name': 'Secret table', 'status': 'LIVE', 'cost': 4242},
    for (var i = 1; i < 1200; i++)
      {'id': i + 3, 'item_no': 'ITEM-$i', 'product_name': 'Product $i', 'status': 'LIVE-NEW', 'cost': 1000 + i},
  ];
  return ProductDataSnapshot(
    importedAt: DateTime(2027, 1, 1),
    sourceName: 'test.xlsx',
    standard: const [],
    custom: const [],
    product: product,
  );
}

Future<void> _pumpScreen(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [productDataProvider.overrideWith(() => _FakeProductData(_snapshot()))],
      child: const MaterialApp(home: ProductDataScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('COST stays hidden until the correct password is entered', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pumpScreen(tester);

    expect(find.text('PRODUCT DATA'), findsOneWidget);
    expect(find.text('SECRET-1'), findsOneWidget);
    // The cost is not in the tree while locked, and the row shows dots instead
    expect(find.text('4242'), findsNothing);
    expect(find.text('••••'), findsWidgets);

    // Tapping a locked COST opens the password dialog (and not the row popup)
    await tester.tap(find.text('••••').first);
    await tester.pumpAndSettle();
    expect(find.text('Unlock COST'), findsOneWidget);
    expect(find.text('Product 1'), findsOneWidget); // table still behind the dialog, row popup not open
    expect(find.text('Close'), findsNothing);

    // A wrong password keeps COST locked
    await tester.enterText(find.byType(TextField), 'TLCVIETNAM31122026');
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Incorrect password. COST stays locked.'), findsOneWidget);
    expect(find.text('4242'), findsNothing);

    // The correct password unlocks COST in the table
    await tester.enterText(find.byType(TextField), costPasswordFor(DateTime.now()));
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('4242'), findsOneWidget);
    expect(find.text('Lock'), findsOneWidget);

    // Lock button hides it again
    await tester.tap(find.text('Lock'));
    await tester.pumpAndSettle();
    expect(find.text('4242'), findsNothing);
    expect(find.text('Lock'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('search only filters ITEM NO., product, colour detail and status', (tester) async {
    await _pumpScreen(tester);

    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'item-1199');
    await tester.pumpAndSettle();

    expect(find.text('ITEM-1199'), findsOneWidget);
    expect(find.text('ITEM-1'), findsNothing);
    expect(find.textContaining('1 of 1200 products'), findsOneWidget);

    // Nothing matches: empty state
    await tester.enterText(find.byType(TextField), 'no such product');
    await tester.pumpAndSettle();
    expect(find.textContaining('No products match'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
