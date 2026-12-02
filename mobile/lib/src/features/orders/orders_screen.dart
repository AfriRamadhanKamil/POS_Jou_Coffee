import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../app/providers.dart';
import '../../data/api/api_client.dart';
import '../../data/pos_repository.dart';
import '../../data/receipt_printer.dart';
import '../../data/receipt_template.dart';
import '../reports/reports_screen.dart' show reportDataProvider;

final pendingQrOrdersProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final response = await ref
      .watch(apiClientProvider)
      .getData('/orders/pending-approval');
  return (response['items'] as List<dynamic>? ?? const [])
      .whereType<Map<String, dynamic>>()
      .toList();
});

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  String _filter = 'Inbox QR';

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(pendingQrOrdersProvider);
    final items = orders.asData?.value ?? const <Map<String, dynamic>>[];
    const filters = ['Semua', 'Inbox QR', 'Online', 'Ditahan', 'Riwayat'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text('Pesanan', style: Theme.of(context).textTheme.titleLarge),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            children: [
              for (final filter in filters)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      filter == 'Inbox QR' && items.isNotEmpty
                          ? '$filter (${items.length})'
                          : filter,
                    ),
                    selected: _filter == filter,
                    onSelected: (_) => setState(() => _filter = filter),
                    showCheckmark: true,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.refresh(pendingQrOrdersProvider.future),
            child: orders.when(
              loading: () => ListView(
                children: const [
                  SizedBox(height: 180),
                  Center(child: CircularProgressIndicator()),
                ],
              ),
              error: (error, stackTrace) => ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 90),
                  const Icon(Icons.cloud_off_outlined, size: 44),
                  const SizedBox(height: 12),
                  const Center(
                    child: Text('Inbox pesanan QR belum dapat dimuat.'),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      apiErrorMessage(error),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: OutlinedButton(
                      onPressed: () => ref.invalidate(pendingQrOrdersProvider),
                      child: const Text('Coba lagi'),
                    ),
                  ),
                ],
              ),
              data: (items) {
                if (_filter != 'Inbox QR') {
                  return ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      const SizedBox(height: 90),
                      const Icon(Icons.receipt_long_outlined, size: 48),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          _filter == 'Semua'
                              ? 'Daftar semua pesanan belum tersedia.'
                              : 'Belum ada data untuk filter $_filter.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Center(
                        child: Text(
                          'Saat ini Inbox QR menampilkan pesanan yang menunggu persetujuan.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  );
                }
                if (items.isEmpty) {
                  return ListView(
                    padding: const EdgeInsets.all(24),
                    children: const [
                      SizedBox(height: 90),
                      Icon(Icons.inbox_outlined, size: 48),
                      SizedBox(height: 12),
                      Center(
                        child: Text(
                          'Belum ada pesanan QR menunggu persetujuan.',
                        ),
                      ),
                      SizedBox(height: 6),
                      Center(
                        child: Text('Tarik layar ke bawah untuk memuat ulang.'),
                      ),
                    ],
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 10),
                  itemBuilder: (context, index) => _PendingOrderCard(
                    order: items[index],
                    onChanged: () => ref.invalidate(pendingQrOrdersProvider),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _PendingOrderCard extends ConsumerStatefulWidget {
  const _PendingOrderCard({required this.order, required this.onChanged});

  final Map<String, dynamic> order;
  final VoidCallback onChanged;

  @override
  ConsumerState<_PendingOrderCard> createState() => _PendingOrderCardState();
}

class _PendingOrderCardState extends ConsumerState<_PendingOrderCard> {
  bool _busy = false;
  bool _paid = false;
  String? _paidMethod;
  String? _paymentIdempotencyKey;
  _PaymentDetails? _paymentAttempt;

  Future<void> _payAndPrint() async {
    if (_busy) return;
    final alreadyPaid = _paid || widget.order['payment_status'] == 'PAID';
    final total = (widget.order['total'] as num?)?.toDouble() ?? 0;
    final payment = alreadyPaid
        ? null
        : await showDialog<_PaymentDetails>(
            context: context,
            builder: (context) => _QrPaymentDialog(total: total),
          );
    if (!alreadyPaid && payment == null) return;

    setState(() => _busy = true);
    try {
      final api = ref.read(apiClientProvider);
      if (payment != null) {
        final sameAttempt =
            _paymentAttempt?.method == payment.method &&
            _paymentAttempt?.amount == payment.amount;
        if (!sameAttempt) {
          _paymentAttempt = payment;
          _paymentIdempotencyKey = const Uuid().v4();
        }
        await api.postData(
          '/orders/${widget.order['id']}/payments',
          body: {
            'payment_method': payment.method,
            'amount': payment.amount,
            'idempotency_key': _paymentIdempotencyKey,
          },
        );
        _paid = true;
        _paidMethod = payment.method;
        _paymentAttempt = null;
        _paymentIdempotencyKey = null;
        widget.onChanged();
      }

      final orderItems = (widget.order['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(_receiptLine)
          .toList();
      final paymentMethod =
          payment?.method ??
          _paidMethod ??
          widget.order['payment_method'] as String? ??
          'TUNAI';
      final orderType = switch (widget.order['order_type']) {
        'DINE_IN' => 'Dine In',
        'TAKE_AWAY' => 'Take Away',
        'DELIVERY' => 'Delivery',
        _ => 'Pesanan QR',
      };
      final templateLoad =
          await ReceiptTemplateRepository(
            api: api,
            database: ref.read(appDatabaseProvider),
          ).load(
            ref.read(authControllerProvider).session?.outletId ??
                defaultReceiptOutletId,
          );
      if (!mounted) return;
      if (templateLoad.warning != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Peringatan template struk: ${templateLoad.warning}'),
          ),
        );
      }
      final printed = await ReceiptPrinter().printOrder(
        context,
        orderNumber: widget.order['order_no'] as String? ?? 'QR',
        items: orderItems,
        total: total,
        template: templateLoad.template,
        customerName: widget.order['customer_name'] as String?,
        customerPhone: widget.order['customer_phone'] as String?,
        orderType: orderType,
        paymentMethod: paymentMethod == 'QRIS_STATIS' ? 'QRIS Kasir' : 'Tunai',
      );
      if (!printed) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Pembayaran tercatat. Cetak struk untuk menyelesaikan pesanan.',
              ),
            ),
          );
        }
        widget.onChanged();
        return;
      }

      await api.postData('/orders/${widget.order['id']}/approve');
      ref.invalidate(reportDataProvider);
      widget.onChanged();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pembayaran dicatat dan struk dicetak.'),
          ),
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Aksi gagal: ${apiErrorMessage(error)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject() async {
    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tolak pesanan'),
        content: TextField(
          controller: reasonController,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Alasan penolakan',
            hintText: 'Contoh: menu sedang habis',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final value = reasonController.text.trim();
              if (value.isNotEmpty) Navigator.pop(context, value);
            },
            child: const Text('Tolak pesanan'),
          ),
        ],
      ),
    );
    reasonController.dispose();
    if (reason == null || !mounted) return;
    await _runAction(
      () => ref
          .read(apiClientProvider)
          .postData(
            '/orders/${widget.order['id']}/reject',
            body: {'reason': reason},
          ),
      success: 'Pesanan ditolak.',
    );
  }

  Future<void> _runAction(
    Future<Map<String, dynamic>> Function() action, {
    required String success,
  }) async {
    setState(() => _busy = true);
    try {
      await action();
      widget.onChanged();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(success)));
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Aksi gagal: ${apiErrorMessage(error)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final isPaid = _paid || order['payment_status'] == 'PAID';
    final items = order['items'] as List<dynamic>? ?? const [];
    final total = (order['total'] as num?)?.toDouble() ?? 0;
    final createdAt = DateTime.tryParse(order['created_at'] as String? ?? '');
    final orderType = switch (order['order_type']) {
      'DINE_IN' => 'Dine In',
      'TAKE_AWAY' => 'Take Away',
      'DELIVERY' => 'Delivery',
      _ => 'Pesanan QR',
    };
    final customerPhone = order['customer_phone'] as String?;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Pelanggan · ${order['customer_name'] ?? 'Pelanggan'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Chip(
                  label: Text(isPaid ? 'Sudah dibayar' : 'Belum dibayar'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            Text(
              '${order['order_no'] ?? 'Pesanan QR'} · $orderType'
              '${createdAt == null ? '' : ' · ${DateFormat('HH:mm').format(createdAt.toLocal())}'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (customerPhone != null && customerPhone.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Nomor HP · $customerPhone',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const Divider(height: 24),
            for (final item in items.whereType<Map<String, dynamic>>())
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(item['item_name'] as String? ?? 'Menu'),
                    ),
                    Text('× ${item['quantity'] ?? 1}'),
                    const SizedBox(width: 14),
                    Text(_rupiah((item['subtotal'] as num?)?.toDouble() ?? 0)),
                  ],
                ),
              ),
            const Divider(height: 20),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Total pesanan',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  _rupiah(total),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.tertiary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _payAndPrint,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            isPaid
                                ? Icons.print_outlined
                                : Icons.point_of_sale_outlined,
                          ),
                    label: Text(isPaid ? 'Cetak & terima' : 'Bayar & cetak'),
                  ),
                ),
                if (!isPaid) ...[
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    tooltip: 'Aksi Pesanan',
                    enabled: !_busy,
                    onSelected: (_) => _reject(),
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'reject', child: Text('Tolak')),
                    ],
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentDetails {
  const _PaymentDetails({required this.method, required this.amount});

  final String method;
  final double amount;
}

class _QrPaymentDialog extends StatefulWidget {
  const _QrPaymentDialog({required this.total});

  final double total;

  @override
  State<_QrPaymentDialog> createState() => _QrPaymentDialogState();
}

class _QrPaymentDialogState extends State<_QrPaymentDialog> {
  late final TextEditingController _amountController;
  String _method = 'TUNAI';

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.total.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Pembayaran pesanan QR'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Total ${_rupiah(widget.total)}'),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _method,
          decoration: const InputDecoration(labelText: 'Metode pembayaran'),
          items: const [
            DropdownMenuItem(value: 'TUNAI', child: Text('Tunai')),
            DropdownMenuItem(
              value: 'QRIS_STATIS',
              child: Text('QRIS di kasir'),
            ),
          ],
          onChanged: (value) {
            setState(() {
              _method = value ?? 'TUNAI';
              if (_method == 'QRIS_STATIS') {
                _amountController.text = widget.total.toStringAsFixed(0);
              }
            });
          },
        ),
        if (_method == 'TUNAI') ...[
          const SizedBox(height: 12),
          TextField(
            controller: _amountController,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Uang diterima',
              prefixText: 'Rp ',
            ),
          ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          final amount = _method == 'QRIS_STATIS'
              ? widget.total
              : double.tryParse(
                  _amountController.text
                      .replaceAll('.', '')
                      .replaceAll(',', '.'),
                );
          if (amount == null || amount < widget.total) return;
          Navigator.pop(
            context,
            _PaymentDetails(method: _method, amount: amount),
          );
        },
        child: const Text('Bayar'),
      ),
    ],
  );
}

CartLine _receiptLine(Map<String, dynamic> item) {
  final quantity = ((item['quantity'] as num?)?.round() ?? 1)
      .clamp(1, 999)
      .toInt();
  final subtotal = (item['subtotal'] as num?)?.toDouble() ?? 0;
  final temperatureType = item['temperature_type'] as String? ?? 'HOT';
  return CartLine(
    menu: MenuProduct(
      id: item['menu_id'] as String? ?? '',
      name: item['item_name'] as String? ?? 'Menu',
      price: subtotal / quantity,
      available: true,
      variants: const [],
      temperatureType: temperatureType,
    ),
    variant: null,
    modifiers: const [],
    quantity: quantity,
    temperatureType: temperatureType,
    notes: item['notes'] as String?,
  );
}

String _rupiah(num amount) => NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
).format(amount);
