import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/src/app/state_providers.dart';
import 'package:mobile/src/data/local/app_database.dart';
import 'package:mobile/src/data/pos_repository.dart';
import 'package:mobile/src/features/pos/pos_screen.dart';

void main() {
  testWidgets('cart updates order type and payment selections immediately', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const catalog = PosCatalog(
      categories: [
        MenuCategory('coffee', 'Coffee', [
          MenuProduct(
            id: 'latte',
            name: 'Latte',
            price: 22000,
            available: true,
            variants: [],
          ),
        ]),
      ],
      modifierGroups: [],
      channels: [SalesChannel('online', 'Online', 0)],
      tables: [DiningTable('table-1', '1')],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          posCatalogProvider.overrideWith((ref) async => catalog),
          pendingOrdersProvider.overrideWith(
            (ref) => Stream<List<PendingOrder>>.value(const []),
          ),
          connectivityStatusProvider.overrideWith(
            (ref) => Stream<bool>.value(true),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: PosScreen())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Tambah'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Tambah'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Online'));
    await tester.pumpAndSettle();
    expect(find.text('Channel'), findsOneWidget);
    expect(find.text('ID pesanan platform'), findsOneWidget);
    expect(find.text('Meja'), findsNothing);

    await tester.tap(find.text('Take Away'));
    await tester.pumpAndSettle();
    expect(find.text('Channel'), findsNothing);
    expect(find.text('ID pesanan platform'), findsNothing);

    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Nama Pelanggan',
      ),
      'Pelanggan Uji',
    );

    await tester.tap(find.text('QRIS statis'));
    await tester.pumpAndSettle();
    final segments = tester
        .widgetList<SegmentedButton<String>>(
          find.byType(SegmentedButton<String>),
        )
        .toList();
    expect(segments.first.selected, {'TAKE_AWAY'});
    expect(segments.last.selected, {'QRIS_STATIS'});

    await tester.tap(find.byIcon(Icons.payments_outlined));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Tunai'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Batal'),
      ),
    );
    await tester.pumpAndSettle();

    final updatedSegments = tester
        .widgetList<SegmentedButton<String>>(
          find.byType(SegmentedButton<String>),
        )
        .toList();
    expect(updatedSegments.last.selected, {'TUNAI'});
  });
}
