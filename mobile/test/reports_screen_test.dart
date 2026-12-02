import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mobile/src/app/providers.dart';
import 'package:mobile/src/app/session_controller.dart';
import 'package:mobile/src/features/home/account_screen.dart';
import 'package:mobile/src/features/reports/reports_screen.dart';

class _AdminAuthController extends AuthController {
  @override
  AuthState build() => AuthState(
    ready: true,
    session: const AppSession(
      accessToken: '',
      refreshToken: '',
      userId: 'admin-1',
      username: 'admin',
      name: 'Admin',
      role: 'admin',
      deviceId: '',
    ),
  );
}

void main() {
  test('report period query uses local calendar-day boundaries', () {
    final filter = ReportFilter(
      mode: ReportPeriodMode.day,
      date: DateTime(2026, 12, 1),
    );
    final query = reportPeriodQuery(filter);

    expect(query['start_date'], '2026-12-01');
    expect(query['end_date'], '2026-12-01');
    expect(
      DateTime.parse(query['start_datetime']! as String).toLocal(),
      DateTime(2026, 12, 1),
    );
    expect(
      DateTime.parse(query['end_datetime']! as String).toLocal(),
      DateTime(2026, 12, 2),
    );
  });

  testWidgets('report metric cards open and filter related detail lists', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_AdminAuthController.new),
          accountDataProvider.overrideWith(
            (ref) async => const AccountData(shift: null),
          ),
          reportDataProvider.overrideWith(
            (ref) async => const ReportData(
              salesItems: [
                {
                  'order_id': 'ord-1',
                  'invoice': 'INV-001',
                  'tanggal': '2026-11-30',
                  'waktu': '2026-11-30T20:00:00+00:00',
                  'menu': 'Latte',
                  'qty': 2,
                  'harga': 20000,
                  'total': 40000,
                  'diskon': 0,
                  'temperature_type': 'HOT',
                  'payment_method': 'CASH',
                },
                {
                  'order_id': 'ord-2',
                  'invoice': 'INV-002',
                  'tanggal': '2026-11-29',
                  'waktu': '2026-11-29T20:00:00+00:00',
                  'menu': 'Es Kopi',
                  'qty': 1,
                  'harga': 25000,
                  'total': 25000,
                  'diskon': 0,
                  'temperature_type': 'ICED',
                  'payment_method': 'QRIS',
                },
              ],
              salesSummary: {
                'total_transactions': 2,
                'total_revenue': 65000,
                'hot': 40000,
                'iced': 25000,
                'cash': 40000,
                'qris': 25000,
              },
              summarySales: {
                'total_transactions': 2,
                'total_items': 3,
                'total_sales': 65000,
                'average_transaction': 32500,
                'average_per_day': 65000,
                'hot': {'total': 40000, 'items': 2},
                'iced': {'total': 25000, 'items': 1},
                'top_menus': [
                  {'name': 'Latte', 'sales': 40000, 'quantity': 2},
                  {'name': 'Es Kopi', 'sales': 25000, 'quantity': 1},
                ],
                'top_customers': [
                  {'name': 'Pelanggan Uji', 'total': 65000},
                ],
              },
              cashSummary: {
                'total_sales': 65000,
                'total_hpp': 15000,
                'gross_profit': 25000,
                'total_expenses': 5000,
                'net_profit': 20000,
                'total_transactions': 2,
                'total_fee_channel': 0,
                'effective_hpp': 15000,
                'total_balance': 35000,
                'cash': {
                  'penjualan': 40000,
                  'belanja': 5000,
                  'saldo_akhir': 35000,
                },
                'qris': {'penjualan': 0, 'belanja': 0, 'saldo_akhir': 0},
              },
            ),
          ),
          expenseReportProvider.overrideWith(
            (ref) async => const [
              {
                'id': 'exp-1',
                'name': 'Beli Susu',
                'expense_type': 'BAHAN_BAKU',
                'fund': 'CASH',
                'amount': 25000,
                'notes': 'Susu segar',
                'expense_date': '2026-11-30T10:00:00',
              },
            ],
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: ReportsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Laporan'), findsOneWidget);
    expect(
      find.text(
        DateFormat(
          'dd/MM/yyyy HH:mm',
        ).format(DateTime.parse('2026-11-30T20:00:00+00:00').toLocal()),
      ),
      findsOneWidget,
    );
    expect(find.text('Total Transaksi'), findsWidgets);
    expect(find.text('Rp 40,000'), findsWidgets);
    expect(find.text('Rp 25,000'), findsWidgets);
    expect(find.text('Reset Penjualan'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Penjualan Hot'));
    await tester.tap(find.text('Penjualan Hot'));
    await tester.pumpAndSettle();
    expect(find.text('INV-001'), findsOneWidget);
    expect(find.text('INV-002'), findsNothing);

    await tester.ensureVisible(find.text('Total QRIS'));
    await tester.tap(find.text('Total QRIS'));
    await tester.pumpAndSettle();
    expect(find.text('INV-001'), findsNothing);
    expect(find.text('INV-002'), findsOneWidget);

    tester.view.physicalSize = const Size(800, 900);
    await tester.pumpAndSettle();
    final cashSummaryTab = find.widgetWithText(ChoiceChip, 'Summary Kas');
    await tester.ensureVisible(cashSummaryTab);
    await tester.pumpAndSettle();
    await tester.tap(cashSummaryTab);
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(393, 850);
    await tester.pumpAndSettle();
    expect(find.text('Kas Net Per Sumber Dana'), findsOneWidget);
    expect(find.text('Rp 15,000'), findsWidgets);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(393, 850);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Total Pengeluaran'));
    await tester.tap(find.text('Total Pengeluaran'));
    await tester.pumpAndSettle();
    expect(find.text('Beli Susu'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(800, 900);
    await tester.pumpAndSettle();
    final salesSummaryTab = find.widgetWithText(
      ChoiceChip,
      'Summary Penjualan',
    );
    await tester.ensureVisible(salesSummaryTab);
    await tester.pumpAndSettle();
    await tester.tap(salesSummaryTab);
    await tester.pumpAndSettle();
    expect(find.text('Hot 62%'), findsOneWidget);
    expect(find.text('Latte'), findsWidgets);
    expect(find.text('Es Kopi'), findsWidgets);
    expect(find.text('Pelanggan Uji'), findsOneWidget);
    expect(find.text('Rp 65,000'), findsWidgets);
    expect(find.text('Rp 32,500'), findsOneWidget);

    tester.view.physicalSize = const Size(393, 850);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Penjualan Iced'));
    await tester.tap(find.text('Penjualan Iced'));
    await tester.pumpAndSettle();
    expect(find.text('INV-001'), findsNothing);
    expect(find.text('INV-002'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
