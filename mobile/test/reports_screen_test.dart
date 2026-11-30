import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/src/features/home/account_screen.dart';
import 'package:mobile/src/features/reports/reports_screen.dart';

void main() {
  testWidgets('opens on sales report and allows selecting expenses', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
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
                  'waktu': '10:00:00',
                  'menu': 'Latte',
                  'qty': 2,
                  'harga': 20000,
                  'total': 40000,
                  'diskon': 0,
                  'temperature_type': 'HOT',
                  'payment_method': 'CASH',
                },
              ],
              salesSummary: {
                'total_transactions': 1,
                'total_revenue': 40000,
                'hot': 40000,
                'iced': 0,
                'total_cash': 40000,
                'total_qris': 0,
              },
              summarySales: {
                'total_transactions': 1,
                'total_items': 2,
                'total_revenue': 40000,
                'avg_transaction': 40000,
                'avg_daily': 40000,
                'hot_revenue': 40000,
                'iced_revenue': 0,
                'top_10_menus': [],
                'top_10_customers': [],
                'menu_sales': [],
              },
              cashSummary: {
                'total_sales': 40000,
                'total_hpp': 15000,
                'gross_profit': 25000,
                'total_expenses': 5000,
                'net_profit': 20000,
                'total_transactions': 1,
                'total_fee_channel': 0,
                'effective_hpp': 15000,
                'total_balance': 35000,
                'cash': {'penjualan': 40000, 'belanja': 5000, 'saldo_akhir': 35000},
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
    expect(find.text('Total Transaksi'), findsWidgets);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Laporan Pengeluaran'));
    await tester.pumpAndSettle();

    expect(find.text('Total Pengeluaran'), findsOneWidget);
  });
}
