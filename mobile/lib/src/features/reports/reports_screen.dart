import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../app/providers.dart';
import '../../data/api/api_client.dart';

enum ReportPeriodMode { day, week, month }

class ReportFilter {
  const ReportFilter({required this.mode, required this.date});

  final ReportPeriodMode mode;
  final DateTime date;

  ({DateTime start, DateTime end}) get range {
    final selected = DateTime(date.year, date.month, date.day);
    if (mode == ReportPeriodMode.month) {
      final start = DateTime(selected.year, selected.month, 1);
      final end = DateTime(selected.year, selected.month + 1, 0);
      return (start: start, end: end);
    }
    if (mode == ReportPeriodMode.week) {
      final start = selected.subtract(Duration(days: selected.weekday - 1));
      final end = start.add(const Duration(days: 6));
      return (start: start, end: end);
    }
    return (start: selected, end: selected);
  }
}

class ReportFilterNotifier extends Notifier<ReportFilter> {
  @override
  ReportFilter build() =>
      ReportFilter(mode: ReportPeriodMode.day, date: DateTime.now());

  void setFilter(ReportFilter filter) => state = filter;
}

final reportFilterProvider =
    NotifierProvider<ReportFilterNotifier, ReportFilter>(
      ReportFilterNotifier.new,
    );

class ReportListFilters {
  const ReportListFilters({
    this.paymentMethod = 'SEMUA',
    this.temperature = 'SEMUA',
    this.expenseType = 'SEMUA',
  });

  final String paymentMethod;
  final String temperature;
  final String expenseType;

  ReportListFilters copyWith({
    String? paymentMethod,
    String? temperature,
    String? expenseType,
  }) {
    return ReportListFilters(
      paymentMethod: paymentMethod ?? this.paymentMethod,
      temperature: temperature ?? this.temperature,
      expenseType: expenseType ?? this.expenseType,
    );
  }
}

class ReportListFiltersNotifier extends Notifier<ReportListFilters> {
  @override
  ReportListFilters build() => const ReportListFilters();

  void setSalesFilters({
    required String paymentMethod,
    required String temperature,
  }) {
    state = state.copyWith(
      paymentMethod: paymentMethod,
      temperature: temperature,
    );
  }

  void setPaymentMethod(String value) {
    state = state.copyWith(paymentMethod: value);
  }

  void setTemperature(String value) {
    state = state.copyWith(temperature: value);
  }

  void setExpenseType(String value) {
    state = state.copyWith(expenseType: value);
  }
}

final reportListFiltersProvider =
    NotifierProvider<ReportListFiltersNotifier, ReportListFilters>(
      ReportListFiltersNotifier.new,
    );

Map<String, Object?> reportPeriodQuery(ReportFilter filter) {
  final range = filter.range;
  final endExclusive = DateTime(
    range.end.year,
    range.end.month,
    range.end.day + 1,
  );
  final formatter = DateFormat('yyyy-MM-dd');
  return {
    'start_date': formatter.format(range.start),
    'end_date': formatter.format(range.end),
    'start_datetime': range.start.toUtc().toIso8601String(),
    'end_datetime': endExclusive.toUtc().toIso8601String(),
  };
}

class ReportData {
  const ReportData({
    required this.salesItems,
    required this.salesSummary,
    required this.summarySales,
    required this.cashSummary,
  });

  final List<Map<String, dynamic>> salesItems;
  final Map<String, dynamic> salesSummary;
  final Map<String, dynamic> summarySales;
  final Map<String, dynamic> cashSummary;
}

final reportDataProvider = FutureProvider<ReportData>((ref) async {
  final api = ref.watch(apiClientProvider);
  final filter = ref.watch(reportFilterProvider);
  final query = reportPeriodQuery(filter);
  final sales = await api.getData('/reports/v3/sales-items', query: query);
  final cash = await api.getData('/v3/summary-cash', query: query);
  final salesSummary = await api.getData(
    '/reports/v3/sales-summary',
    query: query,
  );
  return ReportData(
    salesItems: (sales['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(),
    salesSummary: sales,
    summarySales: salesSummary,
    cashSummary: cash,
  );
});

final expenseReportProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final api = ref.watch(apiClientProvider);
  final filter = ref.watch(reportFilterProvider);
  final response = await api.getData(
    '/v3/expenses',
    query: reportPeriodQuery(filter),
  );
  return (response['items'] as List<dynamic>? ?? const [])
      .whereType<Map<String, dynamic>>()
      .toList();
});

enum ReportSection { sales, expenses, cashSummary, salesSummary }

String _sectionLabel(ReportSection section) => switch (section) {
  ReportSection.sales => 'Laporan Penjualan',
  ReportSection.expenses => 'Laporan Pengeluaran',
  ReportSection.cashSummary => 'Summary Kas',
  ReportSection.salesSummary => 'Summary Penjualan',
};

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportSection _selected = ReportSection.sales;

  void _openSalesReport({
    required String paymentMethod,
    required String temperature,
  }) {
    ref
        .read(reportListFiltersProvider.notifier)
        .setSalesFilters(
          paymentMethod: paymentMethod,
          temperature: temperature,
        );
    setState(() => _selected = ReportSection.sales);
  }

  void _openExpensesReport() {
    ref.read(reportListFiltersProvider.notifier).setExpenseType('SEMUA');
    setState(() => _selected = ReportSection.expenses);
  }

  String _periodLabel(ReportFilter filter) {
    final formatter = DateFormat('d MMM yyyy');
    final range = filter.range;
    if (filter.mode == ReportPeriodMode.day) {
      return formatter.format(range.start);
    }
    return '${formatter.format(range.start)} - ${formatter.format(range.end)}';
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(reportFilterProvider);
    final role = ref.watch(authControllerProvider).session?.role;
    final canManage = role == 'admin' || role == 'super_admin';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Laporan',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final section in ReportSection.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(_sectionLabel(section)),
                          selected: _selected == section,
                          onSelected: (_) {
                            setState(() => _selected = section);
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final periodSelector = SegmentedButton<ReportPeriodMode>(
                    segments: const [
                      ButtonSegment(
                        value: ReportPeriodMode.day,
                        label: Text('Hari'),
                      ),
                      ButtonSegment(
                        value: ReportPeriodMode.week,
                        label: Text('Minggu'),
                      ),
                      ButtonSegment(
                        value: ReportPeriodMode.month,
                        label: Text('Bulan'),
                      ),
                    ],
                    selected: {filter.mode},
                    onSelectionChanged: (selection) {
                      ref
                          .read(reportFilterProvider.notifier)
                          .setFilter(
                            ReportFilter(
                              mode: selection.first,
                              date: filter.date,
                            ),
                          );
                    },
                  );
                  final dateButton = OutlinedButton.icon(
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: filter.date,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (date != null) {
                        ref
                            .read(reportFilterProvider.notifier)
                            .setFilter(
                              ReportFilter(mode: filter.mode, date: date),
                            );
                      }
                    },
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text(
                      _periodLabel(filter),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );

                  if (constraints.maxWidth < 420) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        periodSelector,
                        const SizedBox(height: 8),
                        dateButton,
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: periodSelector),
                      const SizedBox(width: 8),
                      dateButton,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: switch (_selected) {
            ReportSection.sales => _SalesReport(canManage: canManage),
            ReportSection.expenses => _ExpenseReport(canManage: canManage),
            ReportSection.cashSummary => _CashSummaryReport(
              canManage: canManage,
              onOpenSales: _openSalesReport,
              onOpenExpenses: _openExpensesReport,
            ),
            ReportSection.salesSummary => _SalesSummaryReport(
              onOpenSales: _openSalesReport,
            ),
          },
        ),
      ],
    );
  }
}

// -------------------------------------------------------------
// 1. LAPORAN PENJUALAN
// -------------------------------------------------------------
class _SalesReport extends ConsumerStatefulWidget {
  const _SalesReport({required this.canManage});

  final bool canManage;

  @override
  ConsumerState<_SalesReport> createState() => _SalesReportState();
}

class _SalesReportState extends ConsumerState<_SalesReport> {
  void _showAllSales() {
    ref
        .read(reportListFiltersProvider.notifier)
        .setSalesFilters(paymentMethod: 'SEMUA', temperature: 'SEMUA');
  }

  void _showPaymentMethod(String method) {
    ref
        .read(reportListFiltersProvider.notifier)
        .setSalesFilters(paymentMethod: method, temperature: 'SEMUA');
  }

  void _showTemperature(String temperature) {
    ref
        .read(reportListFiltersProvider.notifier)
        .setSalesFilters(paymentMethod: 'SEMUA', temperature: temperature);
  }

  @override
  Widget build(BuildContext context) {
    final listFilters = ref.watch(reportListFiltersProvider);
    return ref
        .watch(reportDataProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _ReportError(
            message: apiErrorMessage(error),
            onRetry: () => ref.invalidate(reportDataProvider),
          ),
          data: (data) {
            final summary = data.salesSummary;
            var items = data.salesItems;

            if (listFilters.paymentMethod != 'SEMUA') {
              items = items
                  .where(
                    (i) =>
                        (i['payment_method'] as String? ?? '').toUpperCase() ==
                        listFilters.paymentMethod,
                  )
                  .toList();
            }
            if (listFilters.temperature != 'SEMUA') {
              items = items
                  .where(
                    (i) =>
                        (i['temperature_type'] as String? ?? '')
                            .toUpperCase() ==
                        listFilters.temperature,
                  )
                  .toList();
            }

            return RefreshIndicator(
              onRefresh: () => ref.refresh(reportDataProvider.future),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _MetricGrid(
                    children: [
                      _MetricCard(
                        label: 'Total Transaksi',
                        value: _number(
                          summary['total_transactions'],
                        ).toStringAsFixed(0),
                        icon: Icons.receipt_long_outlined,
                        onTap: _showAllSales,
                      ),
                      _MetricCard(
                        label: 'Total Pendapatan',
                        value: _rupiah(_number(summary['total_revenue'])),
                        icon: Icons.payments_outlined,
                        onTap: _showAllSales,
                      ),
                      _MetricCard(
                        label: 'Rata-rata/Hari',
                        value: _rupiah(
                          _number(summary['total_revenue']) /
                              (_number(summary['total_transactions']) > 0
                                  ? 1
                                  : 1),
                        ),
                        icon: Icons.calendar_month_outlined,
                        onTap: _showAllSales,
                      ),
                      _MetricCard(
                        label: 'Penjualan Hot',
                        value: _rupiah(_number(summary['hot'])),
                        icon: Icons.local_fire_department_outlined,
                        onTap: () => _showTemperature('HOT'),
                      ),
                      _MetricCard(
                        label: 'Penjualan Iced',
                        value: _rupiah(_number(summary['iced'])),
                        icon: Icons.ac_unit,
                        onTap: () => _showTemperature('ICED'),
                      ),
                      _MetricCard(
                        label: 'Total Cash',
                        value: _rupiah(
                          _number(summary['total_cash'] ?? summary['cash']),
                        ),
                        icon: Icons.money,
                        onTap: () => _showPaymentMethod('CASH'),
                      ),
                      _MetricCard(
                        label: 'Total QRIS',
                        value: _rupiah(
                          _number(summary['total_qris'] ?? summary['qris']),
                        ),
                        icon: Icons.qr_code,
                        onTap: () => _showPaymentMethod('QRIS'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      DropdownButton<String>(
                        value: listFilters.paymentMethod,
                        items: const [
                          DropdownMenuItem(
                            value: 'SEMUA',
                            child: Text('Metode: Semua'),
                          ),
                          DropdownMenuItem(
                            value: 'CASH',
                            child: Text('Metode: Cash'),
                          ),
                          DropdownMenuItem(
                            value: 'QRIS',
                            child: Text('Metode: QRIS'),
                          ),
                        ],
                        onChanged: (val) => ref
                            .read(reportListFiltersProvider.notifier)
                            .setPaymentMethod(val ?? 'SEMUA'),
                      ),
                      DropdownButton<String>(
                        value: listFilters.temperature,
                        items: const [
                          DropdownMenuItem(
                            value: 'SEMUA',
                            child: Text('Suhu: Semua'),
                          ),
                          DropdownMenuItem(
                            value: 'HOT',
                            child: Text('Suhu: Hot'),
                          ),
                          DropdownMenuItem(
                            value: 'ICED',
                            child: Text('Suhu: Iced'),
                          ),
                        ],
                        onChanged: (val) => ref
                            .read(reportListFiltersProvider.notifier)
                            .setTemperature(val ?? 'SEMUA'),
                      ),
                      if (widget.canManage)
                        OutlinedButton.icon(
                          onPressed: () => _confirmResetSales(context, ref),
                          icon: const Icon(
                            Icons.restart_alt,
                            color: Colors.red,
                          ),
                          label: const Text(
                            'Reset Penjualan',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: items.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              'Belum ada transaksi pada periode ini.',
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest
                                      .withValues(alpha: 0.4),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(12),
                                  ),
                                ),
                                child: const Row(
                                  children: [
                                    Expanded(
                                      flex: 4,
                                      child: Text(
                                        'Transaksi / Menu',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 1,
                                      child: Text(
                                        'Qty',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        'Total',
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 44,
                                      child: Text(
                                        'Aksi',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: items.length,
                                separatorBuilder: (_, __) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, idx) {
                                  final item = items[idx];
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 10,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 4,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      item['invoice']
                                                              as String? ??
                                                          '-',
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 14,
                                                      ),
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 5,
                                                          vertical: 1.5,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          (item['temperature_type'] ==
                                                                      'HOT'
                                                                  ? Colors
                                                                        .orange
                                                                  : Colors.blue)
                                                              .withValues(
                                                                alpha: 0.15,
                                                              ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            4,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      item['temperature_type'] ==
                                                              'HOT'
                                                          ? 'Hot'
                                                          : 'Iced',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            item['temperature_type'] ==
                                                                'HOT'
                                                            ? Colors.deepOrange
                                                            : Colors
                                                                  .blue
                                                                  .shade700,
                                                      ),
                                                    ),
                                                  ),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 5,
                                                          vertical: 1.5,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          (item['payment_method'] ==
                                                                      'QRIS'
                                                                  ? Colors.teal
                                                                  : Colors
                                                                        .green)
                                                              .withValues(
                                                                alpha: 0.15,
                                                              ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            4,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      item['payment_method'] ==
                                                              'QRIS'
                                                          ? 'QRIS'
                                                          : 'Cash',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            item['payment_method'] ==
                                                                'QRIS'
                                                            ? Colors
                                                                  .teal
                                                                  .shade700
                                                            : Colors
                                                                  .green
                                                                  .shade800,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                item['menu'] as String? ?? '-',
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                _dateTimeLabel(
                                                  item['waktu'],
                                                  item['tanggal'],
                                                ),
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.grey.shade600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          flex: 1,
                                          child: Text(
                                            _number(
                                              item['qty'],
                                            ).toStringAsFixed(0),
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 3,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                _rupiah(_number(item['total'])),
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
                                                  color: Theme.of(
                                                    context,
                                                  ).colorScheme.primary,
                                                ),
                                              ),
                                              if (_number(item['diskon']) > 0)
                                                Text(
                                                  'Disc -${_rupiah(_number(item['diskon']))}',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.red.shade700,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        SizedBox(
                                          width: 44,
                                          child: PopupMenuButton<String>(
                                            iconSize: 20,
                                            padding: EdgeInsets.zero,
                                            onSelected: (action) {
                                              if (action == 'delete' &&
                                                  widget.canManage) {
                                                _confirmDeleteSale(
                                                  context,
                                                  ref,
                                                  item['order_id'] as String,
                                                );
                                              } else if (action == 'edit' &&
                                                  widget.canManage) {
                                                _showEditSaleDialog(
                                                  context,
                                                  ref,
                                                  item,
                                                );
                                              } else if (action == 'print') {
                                                _printReceipt(
                                                  context,
                                                  ref,
                                                  item,
                                                );
                                              } else if (action == 'whatsapp') {
                                                _sendWhatsApp(context, item);
                                              }
                                            },
                                            itemBuilder: (_) => [
                                              if (widget.canManage) ...const [
                                                PopupMenuItem(
                                                  value: 'edit',
                                                  child: Text('Edit'),
                                                ),
                                                PopupMenuItem(
                                                  value: 'delete',
                                                  child: Text('Hapus'),
                                                ),
                                              ],
                                              const PopupMenuItem(
                                                value: 'print',
                                                child: Text('Cetak Ulang'),
                                              ),
                                              const PopupMenuItem(
                                                value: 'whatsapp',
                                                child: Text('Kirim Ke WA'),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            );
          },
        );
  }
}

// -------------------------------------------------------------
// 2. LAPORAN PENGELUARAN
// -------------------------------------------------------------
class _ExpenseReport extends ConsumerStatefulWidget {
  const _ExpenseReport({required this.canManage});

  final bool canManage;

  @override
  ConsumerState<_ExpenseReport> createState() => _ExpenseReportState();
}

class _ExpenseReportState extends ConsumerState<_ExpenseReport> {
  @override
  Widget build(BuildContext context) {
    final listFilters = ref.watch(reportListFiltersProvider);
    return ref
        .watch(expenseReportProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _ReportError(
            message: apiErrorMessage(error),
            onRetry: () => ref.invalidate(expenseReportProvider),
          ),
          data: (items) {
            var filteredItems = items;
            if (listFilters.expenseType != 'SEMUA') {
              filteredItems = filteredItems
                  .where(
                    (i) =>
                        (i['expense_type'] as String? ?? '').toUpperCase() ==
                        listFilters.expenseType,
                  )
                  .toList();
            }

            final total = filteredItems.fold<double>(
              0,
              (sum, item) => sum + _number(item['amount']),
            );

            return RefreshIndicator(
              onRefresh: () => ref.refresh(expenseReportProvider.future),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isCompact = constraints.maxWidth < 480;
                      final typeFilter = DropdownButton<String>(
                        value: listFilters.expenseType,
                        isExpanded: isCompact,
                        items: const [
                          DropdownMenuItem(
                            value: 'SEMUA',
                            child: Text('Tipe: Semua'),
                          ),
                          DropdownMenuItem(
                            value: 'UMUM',
                            child: Text('Tipe: Umum/lainnya'),
                          ),
                          DropdownMenuItem(
                            value: 'BAHAN_BAKU',
                            child: Text('Tipe: Bahan Baku'),
                          ),
                        ],
                        onChanged: (val) => ref
                            .read(reportListFiltersProvider.notifier)
                            .setExpenseType(val ?? 'SEMUA'),
                      );
                      final addExpenseButton = FilledButton.icon(
                        onPressed: () => _showAddExpense(context, ref),
                        icon: const Icon(Icons.add),
                        label: const Text('Tambah Pengeluaran'),
                      );
                      if (isCompact) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            typeFilter,
                            if (widget.canManage)
                              SizedBox(
                                width: constraints.maxWidth,
                                child: addExpenseButton,
                              ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          typeFilter,
                          const Spacer(),
                          if (widget.canManage) addExpenseButton,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _MetricCard(
                    label: 'Total Pengeluaran',
                    value: _rupiah(total),
                    icon: Icons.payments_outlined,
                    onTap: () => ref
                        .read(reportListFiltersProvider.notifier)
                        .setExpenseType('SEMUA'),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: filteredItems.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('Belum ada data pengeluaran.'),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest
                                      .withValues(alpha: 0.4),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(12),
                                  ),
                                ),
                                child: const Row(
                                  children: [
                                    Expanded(
                                      flex: 4,
                                      child: Text(
                                        'Pengeluaran',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        'Jumlah',
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 44,
                                      child: Text(
                                        'Aksi',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: filteredItems.length,
                                separatorBuilder: (_, __) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, idx) {
                                  final item = filteredItems[idx];
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 10,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 4,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                item['name'] as String? ??
                                                    item['keterangan']
                                                        as String? ??
                                                    'Pengeluaran',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 2),
                                              Wrap(
                                                spacing: 4,
                                                runSpacing: 2,
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 5,
                                                          vertical: 1.5,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          (item['expense_type'] ==
                                                                      'BAHAN_BAKU'
                                                                  ? Colors
                                                                        .indigo
                                                                  : Colors
                                                                        .orange)
                                                              .withValues(
                                                                alpha: 0.15,
                                                              ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            4,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      item['expense_type'] ==
                                                              'BAHAN_BAKU'
                                                          ? 'Bahan Baku'
                                                          : 'Umum',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            item['expense_type'] ==
                                                                'BAHAN_BAKU'
                                                            ? Colors
                                                                  .indigo
                                                                  .shade700
                                                            : Colors
                                                                  .orange
                                                                  .shade800,
                                                      ),
                                                    ),
                                                  ),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 5,
                                                          vertical: 1.5,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          (item['fund'] ==
                                                                      'QRIS'
                                                                  ? Colors.teal
                                                                  : Colors
                                                                        .green)
                                                              .withValues(
                                                                alpha: 0.15,
                                                              ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            4,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      item['fund'] == 'QRIS'
                                                          ? 'QRIS'
                                                          : 'Cash',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            item['fund'] ==
                                                                'QRIS'
                                                            ? Colors
                                                                  .teal
                                                                  .shade700
                                                            : Colors
                                                                  .green
                                                                  .shade800,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${_formatDate(item['expense_date'] ?? item['tanggal'])} · Petugas: ${item['creator_name'] ?? item['username'] ?? 'Kasir'}',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.grey.shade600,
                                                ),
                                              ),
                                              if ((item['notes'] as String? ??
                                                      '')
                                                  .isNotEmpty)
                                                Text(
                                                  item['notes'] as String,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontStyle: FontStyle.italic,
                                                    color: Colors.grey.shade700,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            _rupiah(_number(item['amount'])),
                                            textAlign: TextAlign.right,
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                              color: Colors.red.shade700,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 44,
                                          child: widget.canManage
                                              ? PopupMenuButton<String>(
                                                  iconSize: 20,
                                                  padding: EdgeInsets.zero,
                                                  itemBuilder: (_) => const [
                                                    PopupMenuItem(
                                                      value: 'edit',
                                                      child: Text('Edit'),
                                                    ),
                                                    PopupMenuItem(
                                                      value: 'delete',
                                                      child: Text('Hapus'),
                                                    ),
                                                  ],
                                                  onSelected: (action) {
                                                    if (action == 'delete') {
                                                      _confirmDeleteExpense(
                                                        context,
                                                        ref,
                                                        item['id'] as String,
                                                      );
                                                    } else if (action ==
                                                        'edit') {
                                                      _showEditExpense(
                                                        context,
                                                        ref,
                                                        item,
                                                      );
                                                    }
                                                  },
                                                )
                                              : const SizedBox.shrink(),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                  ),
                  if (widget.canManage) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: () => _confirmResetExpenses(context, ref),
                        icon: const Icon(Icons.restart_alt, color: Colors.red),
                        label: const Text(
                          'Reset Pengeluaran',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
  }
}

// -------------------------------------------------------------
// 3. SUMMARY KAS
// -------------------------------------------------------------
class _CashSummaryReport extends ConsumerStatefulWidget {
  const _CashSummaryReport({
    required this.canManage,
    required this.onOpenSales,
    required this.onOpenExpenses,
  });

  final bool canManage;
  final void Function({
    required String paymentMethod,
    required String temperature,
  })
  onOpenSales;
  final VoidCallback onOpenExpenses;

  @override
  ConsumerState<_CashSummaryReport> createState() => _CashSummaryReportState();
}

class _CashSummaryReportState extends ConsumerState<_CashSummaryReport> {
  final _fundBreakdownKey = GlobalKey();

  void _showFundBreakdown() {
    final context = _fundBreakdownKey.currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 300),
      alignment: 0.1,
    );
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(reportDataProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _ReportError(
          message: apiErrorMessage(error),
          onRetry: () => ref.invalidate(reportDataProvider),
        ),
        data: (data) {
          final summary = data.cashSummary;
          final cash = summary['cash'] as Map<String, dynamic>? ?? const {};
          final qris = summary['qris'] as Map<String, dynamic>? ?? const {};
          return RefreshIndicator(
            onRefresh: () => ref.refresh(reportDataProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _MetricGrid(
                  children: [
                    _MetricCard(
                      label: 'Total Penjualan',
                      value: _rupiah(_number(summary['total_sales'])),
                      icon: Icons.payments_outlined,
                      onTap: () => widget.onOpenSales(
                        paymentMethod: 'SEMUA',
                        temperature: 'SEMUA',
                      ),
                    ),
                    _MetricCard(
                      label: 'Total HPP',
                      value: _rupiah(_number(summary['total_hpp'])),
                      icon: Icons.inventory_2_outlined,
                      onTap: () => widget.onOpenSales(
                        paymentMethod: 'SEMUA',
                        temperature: 'SEMUA',
                      ),
                    ),
                    _MetricCard(
                      label: 'Laba Kotor',
                      value: _rupiah(_number(summary['gross_profit'])),
                      icon: Icons.trending_up,
                      onTap: () => widget.onOpenSales(
                        paymentMethod: 'SEMUA',
                        temperature: 'SEMUA',
                      ),
                    ),
                    _MetricCard(
                      label: 'Total Pengeluaran',
                      value: _rupiah(_number(summary['total_expenses'])),
                      icon: Icons.receipt_long_outlined,
                      onTap: widget.onOpenExpenses,
                    ),
                    _MetricCard(
                      label: 'Laba Bersih',
                      value: _rupiah(_number(summary['net_profit'])),
                      icon: Icons.account_balance_wallet_outlined,
                      onTap: () => widget.onOpenSales(
                        paymentMethod: 'SEMUA',
                        temperature: 'SEMUA',
                      ),
                    ),
                    _MetricCard(
                      label: 'Total Transaksi',
                      value: _number(
                        summary['total_transactions'],
                      ).toStringAsFixed(0),
                      icon: Icons.receipt_long,
                      onTap: () => widget.onOpenSales(
                        paymentMethod: 'SEMUA',
                        temperature: 'SEMUA',
                      ),
                    ),
                    _MetricCard(
                      label: 'Total Fee Channel',
                      value: _rupiah(_number(summary['total_fee_channel'])),
                      icon: Icons.percent,
                      onTap: () => widget.onOpenSales(
                        paymentMethod: 'SEMUA',
                        temperature: 'SEMUA',
                      ),
                    ),
                    _MetricCard(
                      label: 'HPP Efektif',
                      value: _rupiah(_number(summary['effective_hpp'])),
                      icon: Icons.precision_manufacturing_outlined,
                      onTap: () => widget.onOpenSales(
                        paymentMethod: 'SEMUA',
                        temperature: 'SEMUA',
                      ),
                    ),
                    _MetricCard(
                      label: 'Total Saldo Keseluruhan',
                      value: _rupiah(_number(summary['total_balance'])),
                      icon: Icons.savings_outlined,
                      onTap: _showFundBreakdown,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kas Per Metode Pembayaran',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Total Cash: ${_rupiah(_number(cash['total'] ?? cash['penjualan']))}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'Total QRIS: ${_rupiah(_number(qris['total'] ?? qris['penjualan']))}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  key: _fundBreakdownKey,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kas Net Per Sumber Dana',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        _SummaryFundRow(label: 'Cash', fund: cash),
                        const Divider(),
                        _SummaryFundRow(label: 'QRIS', fund: qris),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    if (widget.canManage) ...[
                      OutlinedButton.icon(
                        onPressed: () => _showTransferFund(context, ref),
                        icon: const Icon(Icons.swap_horiz),
                        label: const Text('Pindah Dana'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _showAddFund(context, ref),
                        icon: const Icon(Icons.add_card),
                        label: const Text('Tambah Dana'),
                      ),
                    ],
                    OutlinedButton.icon(
                      onPressed: () =>
                          _downloadCashSummary(context, ref, 'pdf'),
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text('Download PDF'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          _downloadCashSummary(context, ref, 'csv'),
                      icon: const Icon(Icons.table_rows),
                      label: const Text('Download CSV'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
}

// -------------------------------------------------------------
// 4. SUMMARY PENJUALAN
// -------------------------------------------------------------
class _SalesSummaryReport extends ConsumerWidget {
  const _SalesSummaryReport({required this.onOpenSales});

  final void Function({
    required String paymentMethod,
    required String temperature,
  })
  onOpenSales;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(reportDataProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _ReportError(
            message: apiErrorMessage(error),
            onRetry: () => ref.invalidate(reportDataProvider),
          ),
          data: (data) {
            final summary = data.summarySales;
            final topMenus =
                (summary['top_10_menus'] as List<dynamic>? ??
                        summary['top_menus'] as List<dynamic>? ??
                        const [])
                    .whereType<Map<String, dynamic>>()
                    .toList();
            final topCustomers =
                (summary['top_10_customers'] as List<dynamic>? ??
                        summary['top_customers'] as List<dynamic>? ??
                        const [])
                    .whereType<Map<String, dynamic>>()
                    .toList();
            final menuSales =
                (summary['menu_sales'] as List<dynamic>? ??
                        summary['top_menus'] as List<dynamic>? ??
                        const [])
                    .whereType<Map<String, dynamic>>()
                    .map(
                      (item) => {
                        ...item,
                        'revenue': item['revenue'] ?? item['sales'] ?? 0,
                      },
                    )
                    .toList();

            final hot = summary['hot'] as Map<String, dynamic>? ?? const {};
            final iced = summary['iced'] as Map<String, dynamic>? ?? const {};
            final totalRevenue = _number(
              summary['total_revenue'] ?? summary['total_sales'],
            );
            final hotTotal = _number(summary['hot_revenue'] ?? hot['total']);
            final icedTotal = _number(summary['iced_revenue'] ?? iced['total']);
            final totalHotIced = hotTotal + icedTotal;
            final hotPercent = totalHotIced > 0
                ? (hotTotal / totalHotIced * 100)
                : 50.0;
            final icedPercent = totalHotIced > 0
                ? (icedTotal / totalHotIced * 100)
                : 50.0;

            return RefreshIndicator(
              onRefresh: () => ref.refresh(reportDataProvider.future),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _MetricGrid(
                    children: [
                      _MetricCard(
                        label: 'Total Transaksi',
                        value: _number(
                          summary['total_transactions'],
                        ).toStringAsFixed(0),
                        icon: Icons.receipt_long_outlined,
                        onTap: () => onOpenSales(
                          paymentMethod: 'SEMUA',
                          temperature: 'SEMUA',
                        ),
                      ),
                      _MetricCard(
                        label: 'Total Item',
                        value: _number(
                          summary['total_items'],
                        ).toStringAsFixed(0),
                        icon: Icons.coffee_outlined,
                        onTap: () => onOpenSales(
                          paymentMethod: 'SEMUA',
                          temperature: 'SEMUA',
                        ),
                      ),
                      _MetricCard(
                        label: 'Total Pendapatan',
                        value: _rupiah(totalRevenue),
                        icon: Icons.payments_outlined,
                        onTap: () => onOpenSales(
                          paymentMethod: 'SEMUA',
                          temperature: 'SEMUA',
                        ),
                      ),
                      _MetricCard(
                        label: 'Rata-rata Transaksi',
                        value: _rupiah(
                          _number(
                            summary['avg_transaction'] ??
                                summary['average_transaction'],
                          ),
                        ),
                        icon: Icons.analytics_outlined,
                        onTap: () => onOpenSales(
                          paymentMethod: 'SEMUA',
                          temperature: 'SEMUA',
                        ),
                      ),
                      _MetricCard(
                        label: 'Rata-rata/Hari',
                        value: _rupiah(
                          _number(
                            summary['avg_daily'] ?? summary['average_per_day'],
                          ),
                        ),
                        icon: Icons.calendar_today_outlined,
                        onTap: () => onOpenSales(
                          paymentMethod: 'SEMUA',
                          temperature: 'SEMUA',
                        ),
                      ),
                      _MetricCard(
                        label: 'Penjualan Hot',
                        value: _rupiah(hotTotal),
                        icon: Icons.local_fire_department_outlined,
                        onTap: () => onOpenSales(
                          paymentMethod: 'SEMUA',
                          temperature: 'HOT',
                        ),
                      ),
                      _MetricCard(
                        label: 'Penjualan Iced',
                        value: _rupiah(icedTotal),
                        icon: Icons.ac_unit,
                        onTap: () => onOpenSales(
                          paymentMethod: 'SEMUA',
                          temperature: 'ICED',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Perbandingan Hot vs Iced',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: hotPercent.round().clamp(1, 99),
                                  child: Container(
                                    height: 28,
                                    color: Colors.orange.shade700,
                                    alignment: Alignment.center,
                                    child: Text(
                                      'Hot ${hotPercent.toStringAsFixed(0)}%',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: icedPercent.round().clamp(1, 99),
                                  child: Container(
                                    height: 28,
                                    color: Colors.blue.shade600,
                                    alignment: Alignment.center,
                                    child: Text(
                                      'Iced ${icedPercent.toStringAsFixed(0)}%',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Grafik Penjualan Menu (Rp)',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          if (menuSales.isEmpty)
                            const Text('Belum ada data penjualan menu.')
                          else
                            Column(
                              children: [
                                for (final m in menuSales.take(8)) ...[
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 100,
                                          child: Text(
                                            m['name'] as String? ?? 'Menu',
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: LinearProgressIndicator(
                                            value:
                                                (_number(m['revenue']) /
                                                        (_number(totalRevenue) >
                                                                0
                                                            ? _number(
                                                                totalRevenue,
                                                              )
                                                            : 1))
                                                    .clamp(0.0, 1.0),
                                            minHeight: 14,
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.primary,
                                            backgroundColor: Theme.of(context)
                                                .colorScheme
                                                .surfaceContainerHighest,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          _rupiah(_number(m['revenue'])),
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 650;
                      final menuCard = Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Top 10 Menu',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              if (topMenus.isEmpty)
                                const Text('Belum ada data.')
                              else
                                for (var i = 0; i < topMenus.length; i++)
                                  ListTile(
                                    dense: true,
                                    leading: CircleAvatar(
                                      radius: 12,
                                      child: Text(
                                        '${i + 1}',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    title: Text(
                                      topMenus[i]['name'] as String? ?? 'Menu',
                                    ),
                                    trailing: Text(
                                      '${_number(topMenus[i]['qty'] ?? topMenus[i]['quantity']).toStringAsFixed(0)} item',
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      );

                      final customerCard = Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Top 10 Pelanggan',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              if (topCustomers.isEmpty)
                                const Text('Belum ada data.')
                              else
                                for (var i = 0; i < topCustomers.length; i++)
                                  ListTile(
                                    dense: true,
                                    leading: CircleAvatar(
                                      radius: 12,
                                      child: Text(
                                        '${i + 1}',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    title: Text(
                                      topCustomers[i]['name'] as String? ??
                                          'Pelanggan',
                                    ),
                                    trailing: Text(
                                      _rupiah(
                                        _number(
                                          topCustomers[i]['total_spend'] ??
                                              topCustomers[i]['total'],
                                        ),
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      );

                      if (isWide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: menuCard),
                            const SizedBox(width: 12),
                            Expanded(child: customerCard),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          menuCard,
                          const SizedBox(height: 12),
                          customerCard,
                        ],
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
  }
}

// -------------------------------------------------------------
// HELPER WIDGETS & DIALOGS
// -------------------------------------------------------------

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth >= 900
            ? 4
            : (constraints.maxWidth >= 600 ? 3 : 2);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: 2.3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: children.length,
          itemBuilder: (_, index) => children[index],
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0.5,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: Icon(
                  icon,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryFundRow extends StatelessWidget {
  const _SummaryFundRow({required this.label, required this.fund});

  final String label;
  final Map<String, dynamic> fund;

  @override
  Widget build(BuildContext context) {
    final sales = 'Penjualan: ${_rupiah(_number(fund['penjualan']))}';
    final expenses = 'Belanja: ${_rupiah(_number(fund['belanja']))}';
    final balance = 'Saldo: ${_rupiah(_number(fund['saldo_akhir']))}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          Text(sales),
          Text(expenses),
          Text(balance, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _ReportError extends StatelessWidget {
  const _ReportError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40, color: Colors.red),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

double _number(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0.0;
  return 0.0;
}

String _rupiah(double value) =>
    NumberFormat.currency(symbol: 'Rp ', decimalDigits: 0).format(value);

String _formatDate(dynamic date) {
  if (date == null) return '-';
  try {
    final parsed = (date is DateTime ? date : DateTime.parse(date.toString()))
        .toLocal();
    return DateFormat('d MMM yyyy').format(parsed);
  } catch (_) {
    return date.toString();
  }
}

String _dateTimeLabel(dynamic dateTime, dynamic fallbackDate) {
  if (dateTime == null) return _formatDate(fallbackDate);
  try {
    final parsed = DateTime.parse(dateTime.toString()).toLocal();
    return DateFormat('dd/MM/yyyy HH:mm').format(parsed);
  } catch (_) {
    return '${fallbackDate ?? '-'} ${dateTime.toString()}';
  }
}

// Dialogs & Actions
Future<void> _showAddExpense(BuildContext context, WidgetRef ref) async {
  final nameCtrl = TextEditingController();
  final amountCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  String expenseType = 'UMUM';
  String fund = 'CASH';

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('Tambah Pengeluaran'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Pengeluaran',
                ),
              ),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Jumlah (Rp)'),
              ),
              DropdownButtonFormField<String>(
                value: expenseType,
                decoration: const InputDecoration(
                  labelText: 'Tipe Pengeluaran',
                ),
                items: const [
                  DropdownMenuItem(value: 'UMUM', child: Text('Umum/lainnya')),
                  DropdownMenuItem(
                    value: 'BAHAN_BAKU',
                    child: Text('Bahan Baku'),
                  ),
                ],
                onChanged: (val) =>
                    setDialogState(() => expenseType = val ?? 'UMUM'),
              ),
              DropdownButtonFormField<String>(
                value: fund,
                decoration: const InputDecoration(labelText: 'Sumber Dana'),
                items: const [
                  DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                  DropdownMenuItem(value: 'QRIS', child: Text('QRIS')),
                ],
                onChanged: (val) => setDialogState(() => fund = val ?? 'CASH'),
              ),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Keterangan'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );

  if (ok == true && context.mounted) {
    try {
      final api = ref.read(apiClientProvider);
      await api.postData(
        '/v3/expenses',
        body: {
          'name': nameCtrl.text.trim(),
          'amount': double.tryParse(amountCtrl.text) ?? 0,
          'expense_type': expenseType,
          'fund': fund,
          'notes': notesCtrl.text.trim(),
          'idempotency_key': const Uuid().v4(),
        },
      );
      ref.invalidate(expenseReportProvider);
      ref.invalidate(reportDataProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengeluaran berhasil disimpan')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    }
  }
}

Future<void> _showEditExpense(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> item,
) async {
  final nameCtrl = TextEditingController(text: item['name'] as String? ?? '');
  final amountCtrl = TextEditingController(
    text: _number(item['amount']).toStringAsFixed(0),
  );
  final notesCtrl = TextEditingController(text: item['notes'] as String? ?? '');
  String expenseType = item['expense_type'] as String? ?? 'UMUM';
  String fund = item['fund'] as String? ?? 'CASH';

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('Edit Pengeluaran'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Pengeluaran',
                ),
              ),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Jumlah (Rp)'),
              ),
              DropdownButtonFormField<String>(
                value: expenseType,
                decoration: const InputDecoration(
                  labelText: 'Tipe Pengeluaran',
                ),
                items: const [
                  DropdownMenuItem(value: 'UMUM', child: Text('Umum/lainnya')),
                  DropdownMenuItem(
                    value: 'BAHAN_BAKU',
                    child: Text('Bahan Baku'),
                  ),
                ],
                onChanged: (val) =>
                    setDialogState(() => expenseType = val ?? 'UMUM'),
              ),
              DropdownButtonFormField<String>(
                value: fund,
                decoration: const InputDecoration(labelText: 'Sumber Dana'),
                items: const [
                  DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                  DropdownMenuItem(value: 'QRIS', child: Text('QRIS')),
                ],
                onChanged: (val) => setDialogState(() => fund = val ?? 'CASH'),
              ),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Keterangan'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );

  if (ok == true && context.mounted) {
    try {
      final api = ref.read(apiClientProvider);
      await api.patchData(
        '/v3/expenses/${item['id']}',
        body: {
          'name': nameCtrl.text.trim(),
          'amount': double.tryParse(amountCtrl.text) ?? 0,
          'expense_type': expenseType,
          'fund': fund,
          'notes': notesCtrl.text.trim(),
        },
      );
      ref.invalidate(expenseReportProvider);
      ref.invalidate(reportDataProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengeluaran berhasil diubah')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal mengubah: $e')));
      }
    }
  }
}

Future<void> _confirmDeleteExpense(
  BuildContext context,
  WidgetRef ref,
  String id,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Hapus Pengeluaran?'),
      content: const Text('Data pengeluaran akan dihapus (soft-delete).'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  if (ok == true && context.mounted) {
    await ref.read(apiClientProvider).deleteData('/expenses/$id');
    ref.invalidate(expenseReportProvider);
    ref.invalidate(reportDataProvider);
  }
}

Future<void> _confirmResetExpenses(BuildContext context, WidgetRef ref) async {
  final pinCtrl = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Reset Pengeluaran Periode Ini?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Seluruh pengeluaran pada filter periode aktif akan dihapus. Butuh PIN Admin:',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: pinCtrl,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(labelText: 'PIN Admin 6 Digit'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          child: const Text('Reset'),
        ),
      ],
    ),
  );
  if (ok == true && context.mounted) {
    try {
      final filter = ref.read(reportFilterProvider);
      await ref
          .read(apiClientProvider)
          .postData(
            '/v3/expenses/reset',
            body: {
              ...reportPeriodQuery(filter),
              'admin_pin': pinCtrl.text,
              'idempotency_key': const Uuid().v4(),
            },
          );
      ref.invalidate(expenseReportProvider);
      ref.invalidate(reportDataProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengeluaran berhasil di-reset')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Reset gagal: $e')));
      }
    }
  }
}

Future<void> _confirmDeleteSale(
  BuildContext context,
  WidgetRef ref,
  String orderId,
) async {
  final pinCtrl = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Hapus Transaksi?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Transaksi akan dihapus (soft-delete) dan stok/laporan akan dikoreksi otomatis.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: pinCtrl,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(labelText: 'PIN Admin 6 Digit'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  if (ok == true && context.mounted) {
    try {
      await ref
          .read(apiClientProvider)
          .postData(
            '/orders/$orderId/delete',
            body: {'admin_pin': pinCtrl.text},
          );
      ref.invalidate(reportDataProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus transaksi: $error')),
        );
      }
    }
  }
}

Future<void> _showEditSaleDialog(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> item,
) async {
  final customerCtrl = TextEditingController(
    text: item['customer_name'] as String? ?? '',
  );
  final discountCtrl = TextEditingController(
    text: _number(item['diskon']).toStringAsFixed(0),
  );
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('Edit Transaksi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: customerCtrl,
              decoration: const InputDecoration(labelText: 'Nama Pelanggan'),
            ),
            TextField(
              controller: discountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Diskon Transaksi (Rp)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );

  if (ok == true && context.mounted) {
    try {
      final orderId = item['order_id'] as String;
      await ref
          .read(apiClientProvider)
          .postData(
            '/orders/$orderId/edit',
            body: {
              'customer_name': customerCtrl.text.trim(),
              'discount': double.tryParse(discountCtrl.text) ?? 0,
            },
          );
      ref.invalidate(reportDataProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transaksi berhasil diubah')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Edit transaksi gagal: $e')));
      }
    }
  }
}

Future<void> _confirmResetSales(BuildContext context, WidgetRef ref) async {
  final pinCtrl = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Reset Penjualan Periode Ini?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Seluruh transaksi pada periode aktif akan dihapus (soft-delete). Butuh PIN Admin:',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: pinCtrl,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(labelText: 'PIN Admin 6 Digit'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          child: const Text('Reset'),
        ),
      ],
    ),
  );

  if (ok == true && context.mounted) {
    try {
      final filter = ref.read(reportFilterProvider);
      await ref
          .read(apiClientProvider)
          .postData(
            '/orders/reset-sales',
            body: {...reportPeriodQuery(filter), 'admin_pin': pinCtrl.text},
          );
      ref.invalidate(reportDataProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Penjualan berhasil di-reset')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Reset gagal: $e')));
      }
    }
  }
}

Future<void> _printReceipt(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> item,
) async {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('Mencetak struk untuk invoice: ${item['invoice']}...'),
      duration: const Duration(seconds: 2),
    ),
  );
}

void _sendWhatsApp(BuildContext context, Map<String, dynamic> item) {
  final invoice = item['invoice'] ?? '-';
  final menu = item['menu'] ?? '-';
  final total = _rupiah(_number(item['total']));
  final message =
      'Halo! Berikut adalah struk transaksi Jou Coffee.\nInvoice: $invoice\nMenu: $menu\nTotal: $total\nTerima kasih telah berkunjung!';
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Kirim ke WhatsApp'),
      content: SelectableText(
        'Teks yang akan dibagikan ke WhatsApp:\n\n$message',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Tutup'),
        ),
      ],
    ),
  );
}

Future<void> _showTransferFund(BuildContext context, WidgetRef ref) async {
  final amountCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  String fromFund = 'CASH';
  String toFund = 'QRIS';

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('Pindah Dana'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: fromFund,
              decoration: const InputDecoration(labelText: 'Dari Sumber Dana'),
              items: const [
                DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                DropdownMenuItem(value: 'QRIS', child: Text('QRIS')),
              ],
              onChanged: (v) => setDialogState(() {
                fromFund = v ?? 'CASH';
                toFund = fromFund == 'CASH' ? 'QRIS' : 'CASH';
              }),
            ),
            DropdownButtonFormField<String>(
              value: toFund,
              decoration: const InputDecoration(labelText: 'Ke Sumber Dana'),
              items: const [
                DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                DropdownMenuItem(value: 'QRIS', child: Text('QRIS')),
              ],
              onChanged: (v) => setDialogState(() {
                toFund = v ?? 'QRIS';
                fromFund = toFund == 'QRIS' ? 'CASH' : 'QRIS';
              }),
            ),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Jumlah (Rp)'),
            ),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(labelText: 'Keterangan'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Proses Pindah Dana'),
          ),
        ],
      ),
    ),
  );

  if (ok == true && context.mounted) {
    try {
      await ref
          .read(apiClientProvider)
          .postData(
            '/v3/fund-transfers',
            body: {
              'from_fund': fromFund,
              'to_fund': toFund,
              'amount': double.tryParse(amountCtrl.text) ?? 0,
              'notes': notesCtrl.text.trim(),
              'idempotency_key': const Uuid().v4(),
            },
          );
      ref.invalidate(reportDataProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pindah dana berhasil diproses')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal pindah dana: $e')));
      }
    }
  }
}

Future<void> _showAddFund(BuildContext context, WidgetRef ref) async {
  final amountCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  String fund = 'CASH';

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('Tambah Dana'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: fund,
              decoration: const InputDecoration(labelText: 'Sumber Dana'),
              items: const [
                DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                DropdownMenuItem(value: 'QRIS', child: Text('QRIS')),
              ],
              onChanged: (v) => setDialogState(() => fund = v ?? 'CASH'),
            ),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Jumlah (Rp)'),
            ),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(labelText: 'Keterangan'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Proses Tambah Dana'),
          ),
        ],
      ),
    ),
  );

  if (ok == true && context.mounted) {
    try {
      await ref
          .read(apiClientProvider)
          .postData(
            '/v3/fund-additions',
            body: {
              'fund': fund,
              'amount': double.tryParse(amountCtrl.text) ?? 0,
              'notes': notesCtrl.text.trim(),
              'idempotency_key': const Uuid().v4(),
            },
          );
      ref.invalidate(reportDataProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tambah dana berhasil diproses')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal tambah dana: $e')));
      }
    }
  }
}

Future<void> _downloadCashSummary(
  BuildContext context,
  WidgetRef ref,
  String format,
) async {
  try {
    final filter = ref.read(reportFilterProvider);
    final response = await ref
        .read(apiClientProvider)
        .getData(
          '/v3/summary-cash/export',
          query: {...reportPeriodQuery(filter), 'format': format},
        );
    if (context.mounted) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Export ${format.toUpperCase()} Berhasil'),
          content: SelectableText(
            response['content'] as String? ?? 'Data berhasil diekspor.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Download gagal: $e')));
    }
  }
}
