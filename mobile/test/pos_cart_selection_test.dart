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
            temperatureType: 'PILIHAN',
          ),
          MenuProduct(
            id: 'espresso',
            name: 'Espresso',
            price: 18000,
            available: true,
            variants: [],
            temperatureType: 'HOT_ONLY',
          ),
          MenuProduct(
            id: 'cold-brew',
            name: 'Cold Brew',
            price: 24000,
            available: true,
            variants: [],
            temperatureType: 'ICED_ONLY',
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

    expect(find.text('Hot / Iced'), findsOneWidget);
    expect(find.text('Hot Only'), findsOneWidget);
    expect(find.text('Iced Only'), findsOneWidget);
    expect(find.byIcon(Icons.coffee), findsNothing);
    expect(
      tester.widget<Text>(find.text('Hot Only')).style?.color,
      Colors.red.shade700,
    );
    expect(
      tester.widget<Text>(find.text('Iced Only')).style?.color,
      Colors.blue.shade700,
    );

    final latteCard = find.ancestor(
      of: find.text('Latte'),
      matching: find.byType(Card),
    );
    await tester.tap(
      find.descendant(of: latteCard, matching: find.byType(FilledButton)),
    );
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

    await tester.tap(find.text('Delivery'));
    await tester.pumpAndSettle();
    expect(find.text('Channel'), findsOneWidget);
    expect(find.text('ID pesanan platform'), findsOneWidget);
    expect(find.text('Nomor Meja'), findsNothing);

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

    await tester.tap(find.text('Dine In'));
    await tester.pumpAndSettle();
    expect(find.text('Nomor Meja'), findsOneWidget);
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Nomor Meja',
      ),
      'A-01',
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    tester.view.viewInsets = const FakeViewPadding();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take Away'));
    await tester.pumpAndSettle();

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
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Uang diterima',
      ),
      '30000',
    );
    await tester.pumpAndSettle();
    expect(find.text('Kembalian Rp 8.000'), findsOneWidget);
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
