import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../app/providers.dart';
import '../../app/state_providers.dart';
import '../../data/api/api_client.dart';
import '../../data/local/app_database.dart';
import '../../data/pos_repository.dart';
import '../../data/receipt_printer.dart';
import '../../data/receipt_template.dart';
import '../reports/reports_screen.dart' show reportDataProvider;

final posCatalogProvider = FutureProvider<PosCatalog>(
  (ref) => ref.watch(posRepositoryProvider).loadCatalog(),
);

class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key});

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  final _searchController = TextEditingController();
  final _externalOrderController = TextEditingController();
  final _customerNameController = TextEditingController();
  final _tableNumberController = TextEditingController();
  final List<CartLine> _cart = [];
  String _search = '';
  String _orderType = 'DINE_IN';
  String _paymentMethod = 'TUNAI';
  String _discountMode = 'AMOUNT';
  double _discountValue = 0;
  String? _selectedCategory;
  String? _selectedChannelId;

  @override
  void dispose() {
    _searchController.dispose();
    _externalOrderController.dispose();
    _customerNameController.dispose();
    _tableNumberController.dispose();
    super.dispose();
  }

  double get _subtotal =>
      _cart.fold(0, (total, line) => total + line.unitPrice * line.quantity);

  double get _discountAmount => _discountMode == 'PERCENT'
      ? _subtotal * _discountValue / 100
      : _discountValue;

  double get _total =>
      (_subtotal - _discountAmount).clamp(0, _subtotal).toDouble();

  Future<void> _addProduct(
    MenuProduct product,
    List<ModifierGroup> groups,
  ) async {
    if (!product.available) {
      _showMessage('${product.name} saat ini stok habis.');
      return;
    }

    CartLine? selected;
    if (product.temperatureType == 'HOT_ONLY') {
      selected = CartLine(
        menu: product,
        variant: null,
        modifiers: const [],
        quantity: 1,
        temperatureType: 'HOT',
      );
    } else if (product.temperatureType == 'ICED_ONLY') {
      selected = CartLine(
        menu: product,
        variant: null,
        modifiers: const [],
        quantity: 1,
        temperatureType: 'ICED',
      );
    } else {
      selected = await showDialog<CartLine>(
        context: context,
        builder: (context) =>
            _ProductOptionsDialog(product: product, groups: groups),
      );
    }

    if (selected == null || !mounted) return;
    setState(() {
      final index = _cart.indexWhere(
        (line) =>
            line.menu.id == selected!.menu.id &&
            line.temperatureType == selected.temperatureType &&
            line.variant?.id == selected.variant?.id &&
            _modifierKey(line.modifiers) == _modifierKey(selected.modifiers),
      );
      if (index < 0) {
        _cart.add(selected!);
      } else {
        _cart[index] = _cart[index].withQuantity(_cart[index].quantity + 1);
      }
    });
  }

  String _modifierKey(List<MenuModifier> modifiers) =>
      (modifiers.map((item) => item.id).toList()..sort()).join(',');

  void _changeQuantity(int index, int amount, {VoidCallback? onChanged}) {
    var discountCleared = false;
    setState(() {
      final next = _cart[index].quantity + amount;
      if (next <= 0) {
        _cart.removeAt(index);
      } else {
        _cart[index] = _cart[index].withQuantity(next);
      }
      if (_discountMode == 'AMOUNT' && _discountValue > _subtotal) {
        _discountValue = 0;
        discountCleared = true;
      }
    });
    onChanged?.call();
    if (discountCleared) {
      _showMessage('Diskon nominal dihapus karena subtotal pesanan berubah.');
    }
  }

  Future<void> _editNote(int index) async {
    final controller = TextEditingController(text: _cart[index].notes ?? '');
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Catatan item'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 200,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Contoh: tanpa gula'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note == null || !mounted) return;
    setState(
      () => _cart[index] = _cart[index].withNotes(note.isEmpty ? null : note),
    );
  }

  Future<void> _editDiscount({VoidCallback? onChanged}) async {
    final selection = await showDialog<_DiscountSelection>(
      context: context,
      builder: (context) => _DiscountDialog(
        subtotal: _subtotal,
        mode: _discountMode,
        value: _discountValue,
      ),
    );
    if (selection == null || !mounted) return;
    setState(() {
      _discountMode = selection.mode;
      _discountValue = selection.value;
    });
    onChanged?.call();
  }

  Future<String?> _verifyAdminPin() async {
    final controller = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Persetujuan PIN Admin'),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          maxLength: 6,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'PIN Admin 6 digit'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (RegExp(r'^\d{6}$').hasMatch(controller.text)) {
                Navigator.pop(context, controller.text);
              }
            },
            child: const Text('Verifikasi'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (pin == null || !mounted) return null;
    try {
      final response = await ref
          .read(apiClientProvider)
          .postData('/auth/verify-pin', body: {'pin': pin, 'role': 'admin'});
      final token = response['approval_token'];
      if (token is! String || token.isEmpty) {
        throw const FormatException(
          'Server tidak mengembalikan token persetujuan.',
        );
      }
      return token;
    } on Exception catch (error) {
      if (mounted) _showMessage('Persetujuan gagal: ${apiErrorMessage(error)}');
      return null;
    }
  }

  Future<void> _checkout({VoidCallback? onChanged}) async {
    if (_cart.isEmpty) return;
    if (_customerNameController.text.trim().isEmpty) {
      _showMessage('Nama Pelanggan wajib diisi.');
      return;
    }
    if (_orderType == 'DINE_IN' && _tableNumberController.text.trim().isEmpty) {
      _showMessage('Nomor meja wajib diisi untuk pesanan Dine In.');
      return;
    }
    if (_orderType == 'DELIVERY' && _selectedChannelId == null) {
      _showMessage('Pilih channel pesanan online.');
      return;
    }
    if (_orderType == 'DELIVERY' &&
        _externalOrderController.text.trim().isEmpty) {
      _showMessage('ID pesanan platform wajib diisi.');
      return;
    }

    String? discountApprovalToken;
    if (_discountAmount > _subtotal * 0.1) {
      if (ref.read(connectivityStatusProvider).asData?.value == false) {
        _showMessage(
          'Diskon di atas 10% memerlukan verifikasi online PIN Admin.',
        );
        return;
      }
      discountApprovalToken = await _verifyAdminPin();
      if (discountApprovalToken == null || !mounted) return;
    }

    final selection = _orderType == 'DELIVERY'
        ? _PaymentSelection('PLATFORM', _total)
        : await showDialog<_PaymentSelection>(
            context: context,
            builder: (context) => _PaymentDialog(
              total: _total,
              initialMethod: _paymentMethod,
              onMethodChanged: (method) {
                if (mounted) {
                  setState(() => _paymentMethod = method);
                  onChanged?.call();
                }
              },
            ),
          );
    if (selection == null || !mounted) return;
    if (_orderType != 'DELIVERY') {
      setState(() => _paymentMethod = selection.method);
      onChanged?.call();
    }

    final catalog = ref.read(posCatalogProvider).asData?.value;
    final channel = catalog?.channels
        .where((item) => item.id == _selectedChannelId)
        .firstOrNull;
    final idempotencyKey = const Uuid().v4();
    final payload = <String, Object?>{
      'idempotency_key': idempotencyKey,
      'source': _orderType == 'DELIVERY' ? 'ONLINE_PLATFORM' : 'POS',
      'order_type': _orderType,
      'customer_name': _customerNameController.text.trim(),
      if (_orderType == 'DINE_IN')
        'table_number': _tableNumberController.text.trim(),
      if (_orderType == 'DELIVERY') ...{
        'channel_id': _selectedChannelId,
        'external_order_id': _externalOrderController.text.trim(),
        'platform_commission': _total * (channel?.commission ?? 0) / 100,
      },
      'is_paid': true,
      'total': _total,
      'discount': _discountAmount,
      'discount_approval_token': ?discountApprovalToken,
      'items': [
        for (final line in _cart)
          {
            'menu_id': line.menu.id,
            'item_name': line.menu.name,
            'temperature_type': line.temperatureType,
            'quantity': line.quantity,
            'unit_price':
                line.menu.price + (line.variant?.priceAdjustment ?? 0),
            if (line.variant != null) 'variant_id': line.variant!.id,
            'discount': 0,
            if (line.notes != null && line.notes!.isNotEmpty)
              'notes': line.notes,
            'modifiers': [
              for (final modifier in line.modifiers)
                {
                  'modifier_id': modifier.id,
                  'modifier_name': modifier.name,
                  'price': modifier.price,
                },
            ],
          },
      ],
      'payment': {
        'payment_method': _orderType == 'DELIVERY'
            ? 'PLATFORM'
            : selection.method,
        'amount': selection.amount,
      },
    };

    try {
      final order = await ref.read(posRepositoryProvider).createOrder(payload);
      ref.invalidate(pendingOrdersProvider);
      if (!order.queued) ref.invalidate(reportDataProvider);
      if (!mounted) return;
      final purchasedItems = List<CartLine>.of(_cart);
      final tableNumber = _orderType == 'DINE_IN'
          ? _tableNumberController.text.trim()
          : null;
      setState(() {
        _cart.clear();
        _externalOrderController.clear();
        _tableNumberController.clear();
        _discountValue = 0;
      });
      await _showOrderComplete(order, purchasedItems, tableNumber: tableNumber);
    } on Exception catch (error) {
      if (mounted) {
        _showMessage('Pesanan belum tersimpan: ${apiErrorMessage(error)}');
      }
    }
  }

  Future<void> _showOrderComplete(
    CreatedOrder order,
    List<CartLine> purchasedItems, {
    String? tableNumber,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          order.queued ? 'Pesanan tersimpan offline' : 'Pesanan tersimpan',
        ),
        content: Text(
          order.queued
              ? 'Pesanan disimpan di perangkat dan menunggu koneksi untuk disinkronkan.'
              : 'Nomor pesanan ${order.orderNumber}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Selesai'),
          ),
          FilledButton.icon(
            onPressed: () async {
              Navigator.pop(dialogContext);
              try {
                final templateLoad =
                    await ReceiptTemplateRepository(
                      api: ref.read(apiClientProvider),
                      database: ref.read(appDatabaseProvider),
                    ).load(
                      ref.read(authControllerProvider).session?.outletId ??
                          defaultReceiptOutletId,
                    );
                if (!mounted) return;
                if (templateLoad.warning != null && mounted) {
                  _showMessage(
                    'Peringatan template struk: ${templateLoad.warning}',
                  );
                }
                await ReceiptPrinter().printOrder(
                  context,
                  orderNumber: order.orderNumber,
                  items: purchasedItems,
                  total: order.total,
                  template: templateLoad.template,
                  customerName: _customerNameController.text.trim(),
                  tableNumber: tableNumber,
                  orderType: _orderType,
                  paymentMethod: _paymentMethod,
                  discount: _discountAmount,
                );
                if (mounted) _showMessage('Struk berhasil dicetak.');
              } on Exception catch (error) {
                if (mounted) {
                  _showMessage('Struk gagal dicetak: ${error.toString()}');
                }
              }
            },
            icon: const Icon(Icons.print_outlined),
            label: const Text('Cetak struk'),
          ),
        ],
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openCartSheet(PosCatalog catalog) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final keyboardOpen = MediaQuery.viewInsetsOf(sheetContext).bottom > 0;
          return FractionallySizedBox(
            heightFactor: keyboardOpen ? 1 : 0.96,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              child: _cartPanel(
                catalog,
                onChanged: () => setSheetState(() {}),
                showBackButton: true,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _mobileCartSummary(PosCatalog catalog) {
    final itemCount = _cart.fold<int>(
      0,
      (count, line) => count + line.quantity,
    );
    if (itemCount == 0) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xffe6dfd6)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: 'Buka keranjang, $itemCount item',
              child: InkWell(
                onTap: () => _openCartSheet(catalog),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Keranjang ($itemCount)',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _rupiah(_total),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Theme.of(context).colorScheme.tertiary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: () => _openCartSheet(catalog),
            icon: const Icon(Icons.shopping_bag_outlined),
            label: const Text('Lihat'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(posCatalogProvider);
    return catalogAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stackTrace) => _LoadError(
        error: error,
        onRetry: () => ref.invalidate(posCatalogProvider),
      ),
      data: (catalog) {
        final pending =
            ref.watch(pendingOrdersProvider).asData?.value ?? const [];
        final hasNetwork = ref.watch(connectivityStatusProvider).asData?.value;
        final allProducts = catalog.categories
            .expand((category) => category.menus)
            .where(
              (product) =>
                  (_selectedCategory == null ||
                      catalog.categories
                          .firstWhere(
                            (category) => category.id == _selectedCategory,
                          )
                          .menus
                          .any((item) => item.id == product.id)) &&
                  product.name.toLowerCase().contains(_search.toLowerCase()),
            )
            .toList();

        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              if (catalog.isOffline || hasNetwork == false)
                _StatusBanner(
                  message: hasNetwork == false
                      ? 'Offline — transaksi tersimpan di SQLite dan akan disinkronkan saat jaringan kembali.'
                      : 'Server belum dapat dijangkau — transaksi tersimpan di SQLite dan akan disinkronkan saat tersedia.',
                  icon: Icons.cloud_off_outlined,
                ),
              if (pending.isNotEmpty)
                _PendingSyncBanner(orders: pending, onSync: _syncPending),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 700;
                    final products = _productPanel(catalog, allProducts);
                    final cart = _cartPanel(catalog);
                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 7, child: products),
                          const SizedBox(width: 16),
                          SizedBox(width: 350, child: cart),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        Expanded(child: products),
                        _mobileCartSummary(catalog),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _syncPending() async {
    try {
      final count = await ref.read(posRepositoryProvider).syncPendingOrders();
      ref.invalidate(pendingOrdersProvider);
      if (mounted) _showMessage('$count pesanan berhasil disinkronkan.');
    } on Exception catch (error) {
      ref.invalidate(pendingOrdersProvider);
      if (mounted) {
        _showMessage('Sinkronisasi gagal: ${apiErrorMessage(error)}');
      }
    }
  }

  Widget _productPanel(PosCatalog catalog, List<MenuProduct> products) {
    return Column(
      children: [
        TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _search = value),
          decoration: const InputDecoration(
            hintText: 'Cari menu...',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _CategoryChip(
                label: 'Semua',
                selected: _selectedCategory == null,
                onTap: () => setState(() => _selectedCategory = null),
              ),
              for (final category in catalog.categories)
                _CategoryChip(
                  label: category.name,
                  selected: _selectedCategory == category.id,
                  onTap: () => setState(() => _selectedCategory = category.id),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: products.isEmpty
              ? Center(
                  child: Text(
                    _search.isEmpty
                        ? 'Belum ada menu.'
                        : 'Menu tidak ditemukan.',
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 900
                        ? 4
                        : constraints.maxWidth >= 500
                        ? 3
                        : 2;
                    return GridView.builder(
                      itemCount: products.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: constraints.maxWidth < 300
                            ? 0.68
                            : columns == 4
                            ? 0.88
                            : 0.82,
                      ),
                      itemBuilder: (context, index) {
                        final product = products[index];
                        return _ProductCard(
                          product: product,
                          onTap: product.available
                              ? () =>
                                    _addProduct(product, catalog.modifierGroups)
                              : null,
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _cartPanel(
    PosCatalog catalog, {
    VoidCallback? onChanged,
    bool showBackButton = false,
  }) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                if (showBackButton)
                  IconButton(
                    tooltip: 'Kembali ke POS',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back),
                  ),
                Expanded(
                  child: Text(
                    showBackButton
                        ? 'Keranjang'
                        : 'Keranjang (${_cart.fold<int>(0, (n, line) => n + line.quantity)})',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_cart.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Kosongkan keranjang?'),
                          content: const Text(
                            'Semua item dalam keranjang akan dihapus.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Batal'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Kosongkan'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !mounted) return;
                      setState(() {
                        _cart.clear();
                        _discountValue = 0;
                      });
                      onChanged?.call();
                    },
                    child: const Text('Kosongkan'),
                  ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: SegmentedButton<String>(
                      showSelectedIcon: true,
                      segments: const [
                        ButtonSegment(value: 'DINE_IN', label: Text('Dine In')),
                        ButtonSegment(
                          value: 'TAKE_AWAY',
                          label: Text('Take Away'),
                        ),
                        ButtonSegment(
                          value: 'DELIVERY',
                          label: Text('Delivery'),
                        ),
                      ],
                      selected: {_orderType},
                      onSelectionChanged: (selection) {
                        final nextType = selection.first;
                        setState(() {
                          _orderType = nextType;
                          _selectedChannelId = null;
                          if (nextType != 'DELIVERY') {
                            _externalOrderController.clear();
                          }
                        });
                        onChanged?.call();
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                    child: TextField(
                      controller: _customerNameController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nama Pelanggan',
                        hintText: 'Wajib diisi',
                        isDense: true,
                      ),
                      onChanged: (_) => onChanged?.call(),
                    ),
                  ),
                  if (_orderType == 'DINE_IN')
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                      child: TextField(
                        controller: _tableNumberController,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Nomor Meja',
                          hintText: 'Contoh: 1 atau A-01',
                          isDense: true,
                        ),
                        onChanged: (_) => onChanged?.call(),
                      ),
                    ),
                  if (_orderType == 'DELIVERY') ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedChannelId,
                        decoration: const InputDecoration(
                          labelText: 'Channel',
                          isDense: true,
                        ),
                        hint: const Text('Pilih channel'),
                        items: [
                          for (final channel in catalog.channels)
                            DropdownMenuItem(
                              value: channel.id,
                              child: Text(channel.name),
                            ),
                        ],
                        onChanged: (value) {
                          setState(() => _selectedChannelId = value);
                          onChanged?.call();
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                      child: TextField(
                        controller: _externalOrderController,
                        decoration: const InputDecoration(
                          labelText: 'ID pesanan platform',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                  const Divider(height: 18),
                  if (_cart.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Keranjang masih kosong. Pilih menu untuk mulai.',
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: _cart.length,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final line = _cart[index];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            line.menu.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15),
                          ),
                          subtitle: Text(
                            [
                              if (line.variant != null) line.variant!.name,
                              ...line.modifiers.map((item) => item.name),
                              if (line.notes != null) 'Catatan: ${line.notes}',
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => _editNote(index),
                          trailing: SizedBox(
                            width: 120,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                IconButton(
                                  tooltip: 'Kurangi jumlah',
                                  constraints: const BoxConstraints(
                                    minWidth: 44,
                                    minHeight: 44,
                                  ),
                                  onPressed: () => _changeQuantity(
                                    index,
                                    -1,
                                    onChanged: onChanged,
                                  ),
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                                Text('${line.quantity}'),
                                IconButton(
                                  tooltip: 'Tambah jumlah',
                                  constraints: const BoxConstraints(
                                    minWidth: 44,
                                    minHeight: 44,
                                  ),
                                  onPressed: () => _changeQuantity(
                                    index,
                                    1,
                                    onChanged: onChanged,
                                  ),
                                  icon: const Icon(Icons.add_circle_outline),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const Expanded(child: Text('Subtotal')),
                            Text(_rupiah(_subtotal)),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: TextButton.icon(
                                onPressed: _cart.isEmpty
                                    ? null
                                    : () => _editDiscount(onChanged: onChanged),
                                icon: const Icon(Icons.discount_outlined),
                                label: Text(
                                  _discountAmount > 0
                                      ? 'Diskon ${_discountMode == 'PERCENT' ? '${_discountValue.toStringAsFixed(1)}%' : ''}'
                                      : 'Tambah diskon',
                                ),
                              ),
                            ),
                            Text('-${_rupiah(_discountAmount)}'),
                          ],
                        ),
                        Row(
                          children: [
                            const Expanded(child: Text('Total')),
                            Text(
                              _rupiah(_total),
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (_orderType != 'DELIVERY') ...[
                          SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(
                                value: 'TUNAI',
                                label: Text('Tunai'),
                              ),
                              ButtonSegment(
                                value: 'QRIS_STATIS',
                                label: Text('QRIS statis'),
                              ),
                            ],
                            selected: {_paymentMethod},
                            onSelectionChanged: (selection) {
                              setState(() => _paymentMethod = selection.first);
                              onChanged?.call();
                            },
                          ),
                          const SizedBox(height: 12),
                        ],
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _cart.isEmpty
                                ? null
                                : () => _checkout(onChanged: onChanged),
                            icon: const Icon(Icons.payments_outlined),
                            label: Text('Bayar ${_rupiah(_total)}'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});

  final MenuProduct product;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final variantNames = product.variants
        .map((variant) => variant.name)
        .where((name) => name.isNotEmpty)
        .take(2)
        .join(' / ');
    final minimumPrice = product.variants.fold<double>(product.price, (
      lowestPrice,
      variant,
    ) {
      final variantPrice = product.price + variant.priceAdjustment;
      return variantPrice < lowestPrice ? variantPrice : lowestPrice;
    });
    final temperatureLabel = switch (product.temperatureType) {
      'HOT_ONLY' => 'Hot Only',
      'ICED_ONLY' => 'Iced Only',
      _ => 'Hot / Iced',
    };
    final temperatureColor = switch (product.temperatureType) {
      'HOT_ONLY' => Colors.red.shade700,
      'ICED_ONLY' => Colors.blue.shade700,
      _ => colors.primary,
    };
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 36,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: temperatureColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    temperatureLabel,
                    style: TextStyle(
                      color: temperatureColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 42,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xff7c4a22),
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 22,
              child: Align(
                alignment: Alignment.centerLeft,
                child: variantNames.isEmpty
                    ? const SizedBox.shrink()
                    : Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          variantNames,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: const Color(0xff7c4a22),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 22,
              child: Text(
                product.available ? _rupiah(minimumPrice) : 'Stok habis',
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: product.available ? colors.tertiary : colors.error,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: onTap,
                child: Text(product.available ? 'Tambah' : 'Stok habis'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    ),
  );
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.message, required this.icon});

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text(message, style: const TextStyle(fontSize: 14))),
      ],
    ),
  );
}

class _PendingSyncBanner extends StatelessWidget {
  const _PendingSyncBanner({required this.orders, required this.onSync});

  final List<PendingOrder> orders;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xfffff2dc),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      children: [
        Row(
          children: [
            const Icon(Icons.sync, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${orders.length} pesanan menunggu sinkronisasi.',
                style: const TextStyle(fontSize: 14),
              ),
            ),
            TextButton(onPressed: onSync, child: const Text('Coba lagi')),
          ],
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          title: const Text('Lihat transaksi tersimpan'),
          children: [
            for (final order in orders)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text(_pendingOrderSummary(order)),
                subtitle: order.lastError == null
                    ? Text(
                        'Tersimpan ${DateFormat('dd/MM/yyyy HH:mm').format(order.createdAt.toLocal())}',
                      )
                    : Text('Gagal sinkron: ${order.lastError}'),
              ),
          ],
        ),
      ],
    ),
  );
}

String _pendingOrderSummary(PendingOrder order) {
  try {
    final payload = jsonDecode(order.payload);
    if (payload is Map<String, dynamic>) {
      final type = payload['order_type'];
      final total = payload['total'];
      if (type is String && total is num) {
        return '$type • ${_rupiah(total)}';
      }
    }
  } on FormatException {
    return 'Data pesanan lokal tidak dapat dibaca';
  }
  return 'Pesanan lokal ${order.idempotencyKey}';
}

class _ProductOptionsDialog extends StatefulWidget {
  const _ProductOptionsDialog({required this.product, required this.groups});

  final MenuProduct product;
  final List<ModifierGroup> groups;

  @override
  State<_ProductOptionsDialog> createState() => _ProductOptionsDialogState();
}

class _ProductOptionsDialogState extends State<_ProductOptionsDialog> {
  MenuVariant? _variant;
  late String _temperatureType;
  final Map<String, List<MenuModifier>> _selected = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _variant = widget.product.variants.firstOrNull;
    _temperatureType = widget.product.temperatureType == 'ICED_ONLY'
        ? 'ICED'
        : 'HOT';
  }

  void _toggle(ModifierGroup group, MenuModifier modifier, bool checked) {
    final selected = [...?_selected[group.name]];
    if (checked) {
      if (group.maxSelection > 0 && selected.length >= group.maxSelection) {
        setState(
          () => _error =
              'Maksimal ${group.maxSelection} pilihan untuk ${group.name}.',
        );
        return;
      }
      selected.add(modifier);
    } else {
      selected.removeWhere((item) => item.id == modifier.id);
    }
    setState(() {
      _selected[group.name] = selected;
      _error = null;
    });
  }

  void _add() {
    final missing = widget.groups.where((group) {
      return group.required &&
          (_selected[group.name]?.length ?? 0) < group.minSelection;
    });
    if (missing.isNotEmpty) {
      setState(() => _error = 'Pilih ${missing.first.name} terlebih dahulu.');
      return;
    }
    Navigator.of(context).pop(
      CartLine(
        menu: widget.product,
        variant: _variant,
        modifiers: _selected.values.expand((items) => items).toList(),
        quantity: 1,
        temperatureType: _temperatureType,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.product.name),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.product.temperatureType == 'PILIHAN') ...[
                const Text('Tipe Suhu'),
                const SizedBox(height: 4),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'HOT', label: Text('Hot')),
                    ButtonSegment(value: 'ICED', label: Text('Iced')),
                  ],
                  selected: {_temperatureType},
                  onSelectionChanged: (value) {
                    setState(() => _temperatureType = value.first);
                  },
                ),
                const SizedBox(height: 8),
              ] else
                Text(
                  widget.product.temperatureType == 'ICED_ONLY'
                      ? 'Iced'
                      : 'Hot',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              if (widget.product.variants.isNotEmpty) ...[
                const Text('Ukuran'),
                const SizedBox(height: 4),
                RadioGroup<MenuVariant>(
                  groupValue: _variant,
                  onChanged: (value) => setState(() => _variant = value),
                  child: Column(
                    children: [
                      for (final variant in widget.product.variants)
                        RadioListTile<MenuVariant>(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(variant.name),
                          subtitle: variant.priceAdjustment == 0
                              ? null
                              : Text('+${_rupiah(variant.priceAdjustment)}'),
                          value: variant,
                        ),
                    ],
                  ),
                ),
              ],
              for (final group in widget.groups) ...[
                const Divider(),
                Text(
                  group.required ? '${group.name} · Wajib' : group.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                for (final modifier in group.modifiers)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(modifier.name),
                    subtitle: modifier.price == 0
                        ? null
                        : Text('+${_rupiah(modifier.price)}'),
                    value:
                        _selected[group.name]?.any(
                          (item) => item.id == modifier.id,
                        ) ??
                        false,
                    onChanged: (value) =>
                        _toggle(group, modifier, value ?? false),
                  ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _add, child: const Text('Tambah')),
      ],
    );
  }
}

class _PaymentSelection {
  const _PaymentSelection(this.method, this.amount);

  final String method;
  final double amount;
}

class _DiscountSelection {
  const _DiscountSelection(this.mode, this.value);

  final String mode;
  final double value;
}

class _DiscountDialog extends StatefulWidget {
  const _DiscountDialog({
    required this.subtotal,
    required this.mode,
    required this.value,
  });

  final double subtotal;
  final String mode;
  final double value;

  @override
  State<_DiscountDialog> createState() => _DiscountDialogState();
}

class _DiscountDialogState extends State<_DiscountDialog> {
  late final TextEditingController _valueController;
  late String _mode;
  String? _error;

  @override
  void initState() {
    super.initState();
    _mode = widget.mode;
    _valueController = TextEditingController(
      text: widget.value == 0 ? '' : widget.value.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  void _save() {
    final value = double.tryParse(
      _valueController.text.trim().replaceAll(',', '.'),
    );
    if (value == null || value < 0) {
      setState(() => _error = 'Masukkan nilai diskon yang valid.');
      return;
    }
    if (_mode == 'PERCENT' && value > 100) {
      setState(() => _error = 'Persentase diskon maksimal 100%.');
      return;
    }
    if (_mode == 'AMOUNT' && value > widget.subtotal) {
      setState(() => _error = 'Diskon tidak boleh melebihi subtotal.');
      return;
    }
    Navigator.pop(context, _DiscountSelection(_mode, value));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Diskon pesanan'),
    content: SizedBox(
      width: 360,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'AMOUNT', label: Text('Nominal')),
              ButtonSegment(value: 'PERCENT', label: Text('Persentase')),
            ],
            selected: {_mode},
            onSelectionChanged: (value) => setState(() {
              _mode = value.first;
              _error = null;
            }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _valueController,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: _mode == 'PERCENT'
                  ? 'Persentase diskon'
                  : 'Nominal diskon',
              prefixText: _mode == 'PERCENT' ? null : 'Rp ',
              suffixText: _mode == 'PERCENT' ? '%' : null,
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    ),
    actions: [
      if (widget.value > 0)
        TextButton(
          onPressed: () =>
              Navigator.pop(context, const _DiscountSelection('AMOUNT', 0)),
          child: const Text('Hapus diskon'),
        ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(onPressed: _save, child: const Text('Simpan')),
    ],
  );
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({
    required this.total,
    required this.initialMethod,
    required this.onMethodChanged,
  });

  final double total;
  final String initialMethod;
  final ValueChanged<String> onMethodChanged;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  late final TextEditingController _amountController;
  late String _method;
  bool _qrisReceived = false;
  String? _error;

  double get _cashReceived =>
      double.tryParse(_amountController.text.replaceAll('.', '')) ?? 0;

  @override
  void initState() {
    super.initState();
    _method = widget.initialMethod;
    _amountController = TextEditingController(
      text: widget.total.toStringAsFixed(0),
    )..addListener(_onAmountChanged);
  }

  void _onAmountChanged() => setState(() {});

  @override
  void dispose() {
    _amountController.removeListener(_onAmountChanged);
    _amountController.dispose();
    super.dispose();
  }

  void _confirm() {
    final amount = _method == 'QRIS_STATIS'
        ? widget.total
        : double.tryParse(_amountController.text.replaceAll('.', '')) ?? 0;
    if (amount < widget.total) {
      setState(() => _error = 'Nominal pembayaran kurang dari total.');
      return;
    }
    if (_method == 'QRIS_STATIS' && !_qrisReceived) {
      setState(() => _error = 'Konfirmasikan dana QRIS telah masuk.');
      return;
    }
    Navigator.of(context).pop(_PaymentSelection(_method, amount));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Pembayaran'),
    content: SizedBox(
      width: 380,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total ${_rupiah(widget.total)}'),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'TUNAI', label: Text('Tunai')),
              ButtonSegment(value: 'QRIS_STATIS', label: Text('QRIS')),
            ],
            selected: {_method},
            onSelectionChanged: (values) {
              final method = values.first;
              setState(() {
                _method = method;
                _error = null;
              });
              widget.onMethodChanged(method);
            },
          ),
          if (_method == 'TUNAI') ...[
            const SizedBox(height: 14),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Uang diterima',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Kembalian ${_rupiah((_cashReceived - widget.total).clamp(0, double.infinity))}',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ] else
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _qrisReceived,
              onChanged: (value) =>
                  setState(() => _qrisReceived = value ?? false),
              title: const Text('Dana QRIS sudah masuk'),
              subtitle: const Text(
                'Periksa bukti pembayaran sebelum konfirmasi.',
              ),
            ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Batal'),
      ),
      FilledButton(onPressed: _confirm, child: const Text('Konfirmasi')),
    ],
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 44),
          const SizedBox(height: 12),
          const Text('Katalog belum tersedia di perangkat.'),
          const SizedBox(height: 6),
          Text(
            apiErrorMessage(error),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    ),
  );
}

String _rupiah(num amount) => NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
).format(amount);
