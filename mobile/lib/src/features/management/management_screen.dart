import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../app/providers.dart';
import '../../data/api/api_client.dart';
import 'receipt_management_page.dart';

const _qrMenuBaseUrl = String.fromEnvironment('QR_MENU_BASE_URL');

enum ManagementFeature {
  home,
  menus,
  ingredients,
  recipes,
  stock,
  tables,
  channels,
  accounts,
  outlets,
  receipts,
}

class ManagementScreen extends ConsumerStatefulWidget {
  const ManagementScreen({super.key});

  @override
  ConsumerState<ManagementScreen> createState() => _ManagementScreenState();
}

class _ManagementScreenState extends ConsumerState<ManagementScreen> {
  ManagementFeature _currentFeature = ManagementFeature.home;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider).session;
    final isSuperAdmin = session?.role == 'super_admin';
    final canManageReceipt =
        session?.role == 'admin' || session?.role == 'super_admin';

    return WillPopScope(
      onWillPop: () async {
        if (_currentFeature != ManagementFeature.home) {
          setState(() => _currentFeature = ManagementFeature.home);
          return false;
        }
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _currentFeature == ManagementFeature.home
                ? 'Kelola'
                : _featureTitle(_currentFeature),
          ),
          leading: _currentFeature != ManagementFeature.home
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () =>
                      setState(() => _currentFeature = ManagementFeature.home),
                )
              : null,
        ),
        body: switch (_currentFeature) {
          ManagementFeature.home => _ManagementHome(
            isSuperAdmin: isSuperAdmin,
            canManageReceipt: canManageReceipt,
            onSelect: (feature) => setState(() => _currentFeature = feature),
          ),
          ManagementFeature.menus => const _MenusManagementPage(),
          ManagementFeature.ingredients => const _IngredientsManagementPage(),
          ManagementFeature.recipes => const _RecipesManagementPage(),
          ManagementFeature.stock => const _StockManagementPage(),
          ManagementFeature.tables => const _TablesManagementPage(),
          ManagementFeature.channels => const _ChannelsManagementPage(),
          ManagementFeature.accounts => const _AccountsManagementPage(),
          ManagementFeature.outlets => const _OutletsManagementPage(),
          ManagementFeature.receipts => const ReceiptManagementPage(),
        },
      ),
    );
  }

  String _featureTitle(ManagementFeature feature) => switch (feature) {
    ManagementFeature.home => 'Kelola',
    ManagementFeature.menus => 'Manajemen Menu',
    ManagementFeature.ingredients => 'Manajemen Bahan Baku',
    ManagementFeature.recipes => 'Manajemen Resep',
    ManagementFeature.stock => 'Manajemen Stok',
    ManagementFeature.tables => 'Manajemen QR',
    ManagementFeature.channels => 'Manajemen Channel',
    ManagementFeature.accounts => 'Manajemen Akun',
    ManagementFeature.outlets => 'Manajemen Outlet',
    ManagementFeature.receipts => 'Manajemen Cetak Struk',
  };
}

// -------------------------------------------------------------
// MENU DAFTAR FITUR KELOLA (1 FITUR 1 HALAMAN)
// -------------------------------------------------------------
class _ManagementHome extends StatelessWidget {
  const _ManagementHome({
    required this.isSuperAdmin,
    required this.canManageReceipt,
    required this.onSelect,
  });

  final bool isSuperAdmin;
  final bool canManageReceipt;
  final ValueChanged<ManagementFeature> onSelect;

  @override
  Widget build(BuildContext context) {
    final features = [
      (
        ManagementFeature.menus,
        'Manajemen Menu',
        'Menu, tipe suhu, HPP, setting harga jual',
        Icons.restaurant_menu,
      ),
      (
        ManagementFeature.ingredients,
        'Manajemen Bahan Baku',
        'Kemasan bahan, satuan, harga satuan',
        Icons.inventory_2_outlined,
      ),
      (
        ManagementFeature.recipes,
        'Manajemen Resep',
        'Resep Umum, Hot Only, dan Iced Only',
        Icons.receipt_long,
      ),
      (
        ManagementFeature.stock,
        'Manajemen Stok',
        'Isi awal, masuk, keluar, sisa, reset stok',
        Icons.store_mall_directory_outlined,
      ),
      (
        ManagementFeature.tables,
        'Manajemen QR',
        'QR menu dan link delivery untuk pelanggan',
        Icons.qr_code_2,
      ),
      (
        ManagementFeature.channels,
        'Manajemen Channel',
        'GoFood, GrabFood, ShopeeFood & komisi',
        Icons.delivery_dining,
      ),
      if (canManageReceipt)
        (
          ManagementFeature.receipts,
          'Manajemen Cetak Struk',
          'Atur identitas toko, catatan, dan pratinjau waktu cetak',
          Icons.receipt_long_outlined,
        ),
      if (isSuperAdmin)
        (
          ManagementFeature.accounts,
          'Manajemen Akun',
          'Kelola pengguna, role, dan hak akses',
          Icons.manage_accounts,
        ),
      if (isSuperAdmin)
        (
          ManagementFeature.outlets,
          'Manajemen Outlet',
          'Tambah dan atur outlet',
          Icons.store_outlined,
        ),
    ];

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: features.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final (feature, title, subtitle, icon) = features[index];
        return Card(
          elevation: 1,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            leading: CircleAvatar(
              radius: 24,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Icon(
                icon,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(subtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => onSelect(feature),
          ),
        );
      },
    );
  }
}

// -------------------------------------------------------------
// 1. MANAJEMEN MENU
// -------------------------------------------------------------
class _MenusManagementPage extends ConsumerStatefulWidget {
  const _MenusManagementPage();

  @override
  ConsumerState<_MenusManagementPage> createState() =>
      _MenusManagementPageState();
}

class _MenusManagementPageState extends ConsumerState<_MenusManagementPage> {
  bool _loading = false;
  List<Map<String, dynamic>> _menus = [];
  List<Map<String, dynamic>> _categories = [];
  Map<String, dynamic> _pricingSetting = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final api = ref.read(apiClientProvider);
      final menusRes = await api.getData('/menus');
      final catRes = await api.getData('/categories');
      final priceRes = await api.getData('/pricing-setting');
      setState(() {
        _menus = (menusRes['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _categories = (catRes['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _pricingSetting = priceRes;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal memuat menu: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final validHppCount = _menus.where((m) {
      final type = m['temperature_type'] as String? ?? 'PILIHAN';
      if (type == 'HOT_ONLY') return _number(m['hpp_hot']) > 0;
      if (type == 'ICED_ONLY') return _number(m['hpp_iced']) > 0;
      return _number(m['hpp_hot']) > 0 && _number(m['hpp_iced']) > 0;
    }).length;

    final autoMode = _pricingSetting['auto_price_enabled'] == true;
    final markup = _number(_pricingSetting['markup_percent']);
    final rounding = _pricingSetting['rounding'] ?? '100';

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _InfoGrid(
            children: [
              _InfoCard(
                label: 'Total Menu',
                value: '${_menus.length}',
                icon: Icons.coffee,
              ),
              _InfoCard(
                label: 'Setting Aktif',
                value: autoMode
                    ? 'Auto (${markup.toStringAsFixed(0)}%, Rp$rounding)'
                    : 'Manual',
                icon: Icons.tune,
              ),
              _InfoCard(
                label: 'Dengan HPP Valid',
                value: '$validHppCount / ${_menus.length}',
                icon: Icons.check_circle_outline,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.settings),
                label: const Text('Setting Harga Jual'),
                onPressed: _showPricingSettingDialog,
              ),
              FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Tambah Menu'),
                onPressed: _showAddMenuDialog,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: _menus.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Belum ada data menu.'),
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
                                'Menu / Kategori',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                'Harga & HPP',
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
                        itemCount: _menus.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, idx) {
                          final m = _menus[idx];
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
                                        m['name'] ?? '-',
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
                                          Text(
                                            '${m['menu_code'] ?? m['id'].toString().substring(0, 4)} · ${m['category_name'] ?? '-'}',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.blue.withValues(
                                                alpha: 0.1,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(3),
                                            ),
                                            child: Text(
                                              m['temperature_type'] ??
                                                  'PILIHAN',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.blue.shade800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        'Margin: ${_formatMargin(m)}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.green.shade700,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _rupiah(_number(m['base_price'])),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.primary,
                                        ),
                                      ),
                                      Text(
                                        'HPP: ${_formatHpp(m)}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 44,
                                  child: Center(
                                    child: _OverflowMenu(
                                      tooltip: 'Aksi Menu',
                                      actions: const [
                                        _OverflowAction('edit', 'Edit Menu'),
                                        _OverflowAction(
                                          'delete',
                                          'Hapus Menu',
                                          color: Colors.red,
                                        ),
                                      ],
                                      onSelected: (action) {
                                        if (action == 'edit') {
                                          _showEditMenuDialog(m);
                                        } else {
                                          _confirmDeleteMenu(m['id']);
                                        }
                                      },
                                    ),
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
  }

  String _formatHpp(Map<String, dynamic> m) {
    final type = m['temperature_type'] ?? 'PILIHAN';
    final hot = _number(m['hpp_hot']);
    final iced = _number(m['hpp_iced']);
    if (type == 'HOT_ONLY') return _rupiah(hot);
    if (type == 'ICED_ONLY') return _rupiah(iced);
    return 'H: ${_rupiah(hot)} / I: ${_rupiah(iced)}';
  }

  String _formatMargin(Map<String, dynamic> m) {
    final price = _number(m['base_price']);
    final type = m['temperature_type'] ?? 'PILIHAN';
    if (type == 'HOT_ONLY') {
      return _formatMarginFor(price, _number(m['hpp_hot']));
    }
    if (type == 'ICED_ONLY') {
      return _formatMarginFor(price, _number(m['hpp_iced']));
    }
    return 'H: ${_formatMarginFor(price, _number(m['hpp_hot']))} / '
        'I: ${_formatMarginFor(price, _number(m['hpp_iced']))}';
  }

  String _formatMarginFor(double price, double hpp) {
    if (price <= 0 || hpp <= 0) return '-';
    final margin = price - hpp;
    final percent = margin / price * 100;
    return '${_rupiah(margin)} (${percent.toStringAsFixed(0)}%)';
  }

  Future<void> _showAddMenuDialog() async {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    String? categoryId = _categories.isNotEmpty
        ? _categories.first['id'] as String
        : null;
    String tempType = 'PILIHAN';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Tambah Menu'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'ID Menu (kosong = otomatis)',
                  ),
                ),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Menu'),
                ),
                DropdownButtonFormField<String>(
                  value: categoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: [
                    for (final c in _categories)
                      DropdownMenuItem(
                        value: c['id'] as String,
                        child: Text(c['name'] ?? '-'),
                      ),
                  ],
                  onChanged: (v) => setDialogState(() => categoryId = v),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () async {
                      var categoryNameInput = '';
                      final categoryName = await showDialog<String>(
                        context: ctx,
                        builder: (categoryContext) => AlertDialog(
                          title: const Text('Tambah Kategori Menu'),
                          content: TextField(
                            autofocus: true,
                            onChanged: (value) => categoryNameInput = value,
                            decoration: const InputDecoration(
                              labelText: 'Nama Kategori',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(categoryContext),
                              child: const Text('Batal'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(
                                categoryContext,
                                categoryNameInput.trim(),
                              ),
                              child: const Text('Simpan'),
                            ),
                          ],
                        ),
                      );
                      final name = categoryName?.trim();
                      if (name == null || name.isEmpty) return;
                      try {
                        final result = await ref
                            .read(apiClientProvider)
                            .postData('/categories', body: {'name': name});
                        final id = result['id'];
                        final savedName = result['name'];
                        if (id is! String || savedName is! String) {
                          throw const FormatException(
                            'Respons kategori tidak lengkap.',
                          );
                        }
                        final category = {
                          'id': id,
                          'name': savedName,
                          'is_active': true,
                        };
                        setDialogState(() {
                          _categories.removeWhere(
                            (item) => item['id'] == category['id'],
                          );
                          _categories.add(category);
                          categoryId = id;
                        });
                      } catch (error) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Gagal menambah kategori: '
                                '${apiErrorMessage(error)}',
                              ),
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Tambah Kategori'),
                  ),
                ),
                DropdownButtonFormField<String>(
                  value: tempType,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tipe Suhu'),
                  items: const [
                    DropdownMenuItem(
                      value: 'PILIHAN',
                      child: Text('Pilihan (Hot/Iced)'),
                    ),
                    DropdownMenuItem(
                      value: 'HOT_ONLY',
                      child: Text('Hot Only'),
                    ),
                    DropdownMenuItem(
                      value: 'ICED_ONLY',
                      child: Text('Iced Only'),
                    ),
                  ],
                  onChanged: (v) =>
                      setDialogState(() => tempType = v ?? 'PILIHAN'),
                ),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Harga Jual (Rp)',
                  ),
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
              onPressed: categoryId == null
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && mounted) {
      if (categoryId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tambahkan kategori terlebih dahulu.')),
        );
        return;
      }
      try {
        await ref
            .read(apiClientProvider)
            .postData(
              '/menus',
              body: {
                'menu_code': codeCtrl.text.trim(),
                'name': nameCtrl.text.trim(),
                'category_id': categoryId,
                'temperature_type': tempType,
                'base_price': double.tryParse(priceCtrl.text) ?? 0,
              },
            );
        _loadData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal menambah menu: ${apiErrorMessage(e)}'),
            ),
          );
        }
      }
    }
  }

  Future<void> _showEditMenuDialog(Map<String, dynamic> item) async {
    final nameCtrl = TextEditingController(text: item['name'] ?? '');
    final priceCtrl = TextEditingController(
      text: _number(item['base_price']).toStringAsFixed(0),
    );
    String tempType = item['temperature_type'] ?? 'PILIHAN';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Edit Menu'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nama Menu'),
              ),
              DropdownButtonFormField<String>(
                value: tempType,
                decoration: const InputDecoration(labelText: 'Tipe Suhu'),
                items: const [
                  DropdownMenuItem(
                    value: 'PILIHAN',
                    child: Text('Pilihan (Hot/Iced)'),
                  ),
                  DropdownMenuItem(value: 'HOT_ONLY', child: Text('Hot Only')),
                  DropdownMenuItem(
                    value: 'ICED_ONLY',
                    child: Text('Iced Only'),
                  ),
                ],
                onChanged: (v) =>
                    setDialogState(() => tempType = v ?? 'PILIHAN'),
              ),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Harga Jual (Rp)'),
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

    if (ok == true && mounted) {
      try {
        await ref
            .read(apiClientProvider)
            .patchData(
              '/menus/${item['id']}',
              body: {
                'name': nameCtrl.text.trim(),
                'temperature_type': tempType,
                'base_price': double.tryParse(priceCtrl.text) ?? 0,
              },
            );
        _loadData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Gagal mengubah menu: $e')));
        }
      }
    }
  }

  Future<void> _confirmDeleteMenu(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Menu?'),
        content: const Text('Menu akan dinonaktifkan / soft-delete.'),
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
    if (ok == true && mounted) {
      await ref.read(apiClientProvider).deleteData('/menus/$id');
      _loadData();
    }
  }

  Future<void> _showPricingSettingDialog() async {
    bool autoEnabled = _pricingSetting['auto_price_enabled'] == true;
    final markupCtrl = TextEditingController(
      text: _number(_pricingSetting['markup_percent']).toStringAsFixed(0),
    );
    String rounding = _pricingSetting['rounding'] ?? '100';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Setting Harga Jual'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Mode Perhitungan Otomatis'),
                          Text(
                            'Harga = HPP + Markup% dibulatkan',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: autoEnabled,
                      onChanged: (val) =>
                          setDialogState(() => autoEnabled = val),
                    ),
                  ],
                ),
                TextField(
                  controller: markupCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Persentase Markup (%)',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: rounding,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Pembulatan (Rp)',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'OTOMATIS',
                      child: Text('Otomatis (ratusan)'),
                    ),
                    DropdownMenuItem(
                      value: '100',
                      child: Text('Kelipatan 100'),
                    ),
                    DropdownMenuItem(
                      value: '500',
                      child: Text('Kelipatan 500'),
                    ),
                    DropdownMenuItem(
                      value: '1000',
                      child: Text('Kelipatan 1.000'),
                    ),
                    DropdownMenuItem(
                      value: '5000',
                      child: Text('Kelipatan 5.000'),
                    ),
                  ],
                  onChanged: (v) => setDialogState(() => rounding = v ?? '100'),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  color: Colors.grey.shade100,
                  child: Text(
                    'Preview: Contoh HPP Rp 10.000 + Markup ${markupCtrl.text}% = '
                    '${_rupiah(_calculatePreview(10000, double.tryParse(markupCtrl.text) ?? 0, int.tryParse(rounding) ?? 100))}',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await ref
                        .read(apiClientProvider)
                        .postData('/pricing-setting/recalculate');
                    _loadData();
                  },
                  child: const Text('Hitung Ulang Semua'),
                ),
                FilledButton(
                  onPressed: () async {
                    await ref
                        .read(apiClientProvider)
                        .putData(
                          '/pricing-setting',
                          body: {
                            'auto_price_enabled': autoEnabled,
                            'markup_percent':
                                double.tryParse(markupCtrl.text) ?? 0,
                            'rounding': rounding,
                          },
                        );
                    Navigator.pop(ctx);
                    _loadData();
                  },
                  child: const Text('Simpan Setingan'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  double _calculatePreview(double hpp, double markup, int round) {
    final raw = hpp * (1 + markup / 100);
    return (raw / round).ceil() * round.toDouble();
  }
}

// -------------------------------------------------------------
// 2. MANAJEMEN BAHAN BAKU
// -------------------------------------------------------------
class _IngredientsManagementPage extends ConsumerStatefulWidget {
  const _IngredientsManagementPage();

  @override
  ConsumerState<_IngredientsManagementPage> createState() =>
      _IngredientsManagementPageState();
}

class _IngredientsManagementPageState
    extends ConsumerState<_IngredientsManagementPage> {
  bool _loading = false;
  List<Map<String, dynamic>> _packages = [];
  List<Map<String, dynamic>> _ingredients = [];
  List<Map<String, dynamic>> _units = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await ref
          .read(apiClientProvider)
          .getData('/ingredient-packages');
      final ingredientsRes = await ref
          .read(apiClientProvider)
          .getData('/ingredients');
      final unitsRes = await ref.read(apiClientProvider).getData('/units');
      setState(() {
        _packages = (res['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _ingredients = (ingredientsRes['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _units = (unitsRes['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final totalNilai = _packages.fold<double>(
      0,
      (sum, p) => sum + _number(p['package_price']),
    );
    final pushedCount = _packages
        .where((p) => p['pushed_to_stock'] == true)
        .length;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _InfoGrid(
            children: [
              _InfoCard(
                label: 'Total Jenis',
                value: '${_packages.length}',
                icon: Icons.category,
              ),
              _InfoCard(
                label: 'Total Nilai Kemasan',
                value: _rupiah(totalNilai),
                icon: Icons.payments,
              ),
              _InfoCard(
                label: 'Sudah DiPush',
                value: '$pushedCount / ${_packages.length}',
                icon: Icons.publish,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.upload),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Push Semua ke Stok'),
                  ),
                  onPressed: _pushAllToStock,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Tambah Bahan'),
                  ),
                  onPressed: _showAddPackageDialog,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: _packages.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Belum ada bahan baku.'),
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
                                'Bahan / Kemasan',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                'Harga & Isi',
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
                        itemCount: _packages.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, idx) {
                          final p = _packages[idx];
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
                                        p['ingredient_name'] ?? '-',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Kemasan: ${p['package_name'] ?? '-'}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 2,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            '@ ${_rupiah(_number(p['unit_price']))} / ${p['unit_symbol'] ?? '-'}',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.teal.shade700,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          if (p['pushed_to_stock'] == true)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.green.withValues(
                                                  alpha: 0.15,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: const Text(
                                                'Pushed',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.green,
                                                ),
                                              ),
                                            )
                                          else
                                            OutlinedButton(
                                              style: OutlinedButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                visualDensity:
                                                    VisualDensity.compact,
                                              ),
                                              onPressed: () async {
                                                await ref
                                                    .read(apiClientProvider)
                                                    .postData(
                                                      '/ingredient-packages/${p['id']}/push',
                                                    );
                                                _loadData();
                                              },
                                              child: const Text(
                                                'Push',
                                                style: TextStyle(fontSize: 13),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _rupiah(_number(p['package_price'])),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.primary,
                                        ),
                                      ),
                                      Text(
                                        'Isi: ${_number(p['package_size']).toStringAsFixed(0)} ${p['unit_symbol'] ?? '-'}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 44,
                                  child: Center(
                                    child: _OverflowMenu(
                                      tooltip: 'Aksi Bahan Baku',
                                      actions: const [
                                        _OverflowAction(
                                          'edit',
                                          'Edit Bahan Baku',
                                        ),
                                        _OverflowAction(
                                          'delete',
                                          'Hapus Bahan Baku',
                                          color: Colors.red,
                                        ),
                                      ],
                                      onSelected: (action) {
                                        if (action == 'edit') {
                                          _showEditIngredientDialog(p);
                                        } else {
                                          _confirmDeleteIngredient(p);
                                        }
                                      },
                                    ),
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
  }

  Future<void> _pushAllToStock() async {
    for (final p in _packages) {
      if (p['pushed_to_stock'] != true) {
        await ref
            .read(apiClientProvider)
            .postData('/ingredient-packages/${p['id']}/push');
      }
    }
    _loadData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Semua bahan berhasil di-push ke stok')),
      );
    }
  }

  Future<void> _showEditIngredientDialog(Map<String, dynamic> package) async {
    final ingredientId = package['ingredient_id'] as String?;
    final matchingIngredients = _ingredients.where(
      (item) => item['id'] == ingredientId,
    );
    if (ingredientId == null || matchingIngredients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data bahan baku tidak ditemukan.')),
      );
      return;
    }

    final ingredient = matchingIngredients.first;
    final nameCtrl = TextEditingController(
      text: ingredient['name'] as String? ?? '',
    );
    final minStockCtrl = TextEditingController(
      text: _number(ingredient['min_stock']).toStringAsFixed(0),
    );
    final purchasePriceCtrl = TextEditingController(
      text: _number(ingredient['last_purchase_price']).toStringAsFixed(0),
    );
    final unit = _units.where((item) => item['id'] == ingredient['unit_id']);
    final unitSymbol = unit.isEmpty ? '-' : unit.first['symbol'] as String;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Bahan Baku'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Bahan Baku'),
            ),
            TextFormField(
              initialValue: unitSymbol,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Satuan (tidak dapat diubah)',
              ),
            ),
            TextField(
              controller: minStockCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Stok Minimum'),
            ),
            TextField(
              controller: purchasePriceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Harga Beli per Satuan (Rp)',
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
    );

    if (ok == true && mounted) {
      final name = nameCtrl.text.trim();
      final minStock = double.tryParse(minStockCtrl.text);
      final purchasePrice = double.tryParse(purchasePriceCtrl.text);
      if (name.isEmpty ||
          minStock == null ||
          !minStock.isFinite ||
          minStock < 0 ||
          purchasePrice == null ||
          !purchasePrice.isFinite ||
          purchasePrice < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Periksa nama, stok minimum, dan harga beli.'),
          ),
        );
        return;
      }
      try {
        await ref
            .read(apiClientProvider)
            .patchData(
              '/ingredients/$ingredientId',
              body: {
                'name': name,
                'min_stock': minStock,
                'last_purchase_price': purchasePrice,
              },
            );
        await _loadData();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Gagal mengubah bahan baku: ${apiErrorMessage(error)}',
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _confirmDeleteIngredient(Map<String, dynamic> package) async {
    final ingredientId = package['ingredient_id'] as String?;
    if (ingredientId == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Bahan Baku?'),
        content: Text(
          'Bahan ${package['ingredient_name'] ?? ''} akan dihapus. '
          'Bahan yang masih dipakai resep atau memiliki sisa stok tidak dapat dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await ref
            .read(apiClientProvider)
            .deleteData('/ingredients/$ingredientId');
        await _loadData();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Gagal menghapus bahan baku: ${apiErrorMessage(error)}',
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _showAddPackageDialog() async {
    final nameCtrl = TextEditingController();
    final pkgCtrl = TextEditingController();
    final sizeCtrl = TextEditingController(text: '1000');
    final priceCtrl = TextEditingController();
    String unit = 'g';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Tambah Bahan Baku'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Bahan Baku',
                  ),
                ),
                TextField(
                  controller: pkgCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Kemasan (mis. Sachet 1kg)',
                  ),
                ),
                TextField(
                  controller: sizeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Isi Kemasan (Angka)',
                  ),
                ),
                DropdownButtonFormField<String>(
                  value: unit,
                  decoration: const InputDecoration(labelText: 'Satuan Isi'),
                  items: const [
                    DropdownMenuItem(value: 'g', child: Text('gram')),
                    DropdownMenuItem(value: 'ml', child: Text('ml')),
                    DropdownMenuItem(value: 'pcs', child: Text('pcs')),
                    DropdownMenuItem(
                      value: 'paket',
                      child: Text('Paket (Jasa)'),
                    ),
                  ],
                  onChanged: (v) => setDialogState(() => unit = v ?? 'g'),
                ),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Harga Kemasan (Rp)',
                  ),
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

    if (ok == true && mounted) {
      final size = double.tryParse(sizeCtrl.text) ?? 1;
      final price = double.tryParse(priceCtrl.text) ?? 0;
      final ingredientName = nameCtrl.text.trim();
      final packageName = pkgCtrl.text.trim();
      if (ingredientName.isEmpty ||
          packageName.isEmpty ||
          size <= 0 ||
          price < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Periksa nama, isi, dan harga bahan.')),
        );
        return;
      }

      try {
        final api = ref.read(apiClientProvider);
        Map<String, dynamic>? ingredient;
        for (final item in _ingredients) {
          if ((item['name'] as String? ?? '').toLowerCase() ==
              ingredientName.toLowerCase()) {
            ingredient = item;
            break;
          }
        }

        final selectedUnit = _units.where(
          (item) => (item['symbol'] as String? ?? '').toLowerCase() == unit,
        );
        String? unitId = selectedUnit.isEmpty
            ? null
            : selectedUnit.first['id'] as String?;
        if (unitId == null) {
          final unitNames = {
            'g': 'Gram',
            'ml': 'Mililiter',
            'pcs': 'Pcs',
            'paket': 'Paket',
          };
          final createdUnit = await api.postData(
            '/units',
            body: {'name': unitNames[unit] ?? unit, 'symbol': unit},
          );
          unitId = createdUnit['id'] as String?;
        }
        if (unitId == null) {
          throw const FormatException('Respons satuan tidak berisi ID.');
        }

        String? ingredientId = ingredient?['id'] as String?;
        if (ingredient != null && ingredient['unit_id'] != unitId) {
          throw const FormatException(
            'Satuan bahan ini berbeda. Gunakan nama bahan lain atau satuan yang sesuai.',
          );
        }
        if (ingredientId == null) {
          final createdIngredient = await api.postData(
            '/ingredients',
            body: {
              'name': ingredientName,
              'unit_id': unitId,
              'last_purchase_price': price / size,
            },
          );
          ingredientId = createdIngredient['id'] as String?;
        }
        if (ingredientId == null) {
          throw const FormatException('Respons bahan tidak berisi ID.');
        }

        await api.postData(
          '/ingredient-packages',
          body: {
            'ingredient_id': ingredientId,
            'package_name': packageName,
            'package_size': size,
            'unit_symbol': unit,
            'package_price': price,
          },
        );
        await _loadData();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menyimpan bahan baku: $error')),
          );
        }
      }
    }
  }
}

// -------------------------------------------------------------
// 3. MANAJEMEN RESEP
// -------------------------------------------------------------
class _RecipesManagementPage extends ConsumerStatefulWidget {
  const _RecipesManagementPage();

  @override
  ConsumerState<_RecipesManagementPage> createState() =>
      _RecipesManagementPageState();
}

class _RecipesManagementPageState
    extends ConsumerState<_RecipesManagementPage> {
  bool _loading = false;
  List<Map<String, dynamic>> _recipes = [];
  List<Map<String, dynamic>> _menus = [];
  List<Map<String, dynamic>> _ingredients = [];
  String _typeFilter = 'SEMUA';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final api = ref.read(apiClientProvider);
      final rRes = await api.getData('/recipes');
      final mRes = await api.getData('/menus');
      final iRes = await api.getData('/ingredients');
      setState(() {
        _recipes = (rRes['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _menus = (mRes['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _ingredients = (iRes['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .where(
              (ingredient) =>
                  ingredient['is_active'] != false &&
                  ingredient['deleted_at'] == null,
            )
            .toList();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    var filtered = _recipes;
    if (_typeFilter != 'SEMUA') {
      filtered = filtered
          .where((r) => r['temperature_type'] == _typeFilter)
          .toList();
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DropdownButton<String>(
                value: _typeFilter,
                items: const [
                  DropdownMenuItem(value: 'SEMUA', child: Text('Semua Tipe')),
                  DropdownMenuItem(value: 'UMUM', child: Text('Umum')),
                  DropdownMenuItem(value: 'HOT_ONLY', child: Text('Hot Only')),
                  DropdownMenuItem(
                    value: 'ICED_ONLY',
                    child: Text('Iced Only'),
                  ),
                ],
                onChanged: (v) => setState(() => _typeFilter = v ?? 'SEMUA'),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Tambah Resep'),
                onPressed: _showAddRecipeDialog,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: filtered.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Belum ada resep.'),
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
                                'Menu / Bahan',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                'Tipe',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                'Takaran',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 144,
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
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, idx) {
                          final r = filtered[idx];
                          final itemsList =
                              (r['items'] as List<dynamic>? ?? const [])
                                  .whereType<Map<String, dynamic>>()
                                  .toList();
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
                                        r['menu_name'] ?? '-',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        itemsList.isEmpty
                                            ? 'Belum ada bahan'
                                            : '${itemsList.length} bahan dalam resep',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade600,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            (r['temperature_type'] == 'HOT_ONLY'
                                                    ? Colors.orange
                                                    : (r['temperature_type'] ==
                                                              'ICED_ONLY'
                                                          ? Colors.blue
                                                          : Colors.teal))
                                                .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        r['temperature_type'] == 'HOT_ONLY'
                                            ? 'Hot Only'
                                            : (r['temperature_type'] ==
                                                      'ICED_ONLY'
                                                  ? 'Iced Only'
                                                  : 'Umum'),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color:
                                              r['temperature_type'] ==
                                                  'HOT_ONLY'
                                              ? Colors.deepOrange
                                              : (r['temperature_type'] ==
                                                        'ICED_ONLY'
                                                    ? Colors.blue.shade700
                                                    : Colors.teal.shade700),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    itemsList.isNotEmpty
                                        ? '${itemsList.length} bahan'
                                        : '-',
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 64,
                                  child: Center(
                                    child: _OverflowMenu(
                                      tooltip: 'Aksi Resep',
                                      actions: const [
                                        _OverflowAction(
                                          'view',
                                          'Lihat Bahan Resep',
                                        ),
                                        _OverflowAction('edit', 'Edit Resep'),
                                        _OverflowAction(
                                          'delete',
                                          'Hapus Resep',
                                          color: Colors.red,
                                        ),
                                      ],
                                      onSelected: (action) {
                                        if (action == 'view') {
                                          _showRecipeDetails(r);
                                        } else if (action == 'edit') {
                                          _showEditRecipeDialog(r);
                                        } else {
                                          _confirmDeleteRecipe(r);
                                        }
                                      },
                                    ),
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
  }

  Future<void> _showRecipeDetails(Map<String, dynamic> recipe) {
    final items = (recipe['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Bahan Resep · ${recipe['menu_name'] ?? '-'}'),
        content: items.isEmpty
            ? const Text('Belum ada bahan aktif pada resep ini.')
            : SizedBox(
                width: 360,
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(item['ingredient_name'] ?? '-'),
                      trailing: Text(
                        '${_formatQuantity(item['quantity'])} '
                        '${item['unit_symbol'] ?? item['unit'] ?? ''}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    );
                  },
                ),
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

  Future<void> _showAddRecipeDialog() => _showRecipeDialog();

  Future<void> _showEditRecipeDialog(Map<String, dynamic> recipe) =>
      _showRecipeDialog(recipe: recipe);

  Future<void> _showRecipeDialog({Map<String, dynamic>? recipe}) async {
    if (_menus.isEmpty || _ingredients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Menu dan Bahan Baku harus sudah dibuat.'),
        ),
      );
      return;
    }
    final selectedMenuId = recipe?['menu_id'] as String?;
    String menuId = _menus.any((menu) => menu['id'] == selectedMenuId)
        ? selectedMenuId!
        : _menus.first['id'] as String;
    String tempType = recipe?['temperature_type'] as String? ?? 'UMUM';
    final recipeItems = (recipe?['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    final drafts = recipeItems.map((item) {
      final selectedIngredientId = item['ingredient_id'] as String?;
      final ingredientId =
          _ingredients.any(
            (ingredient) => ingredient['id'] == selectedIngredientId,
          )
          ? selectedIngredientId!
          : _ingredients.first['id'] as String;
      return _RecipeItemDraft(
        ingredientId: ingredientId,
        quantity: _number(item['quantity']).toString(),
      );
    }).toList();
    if (drafts.isEmpty) {
      drafts.add(
        _RecipeItemDraft(
          ingredientId: _ingredients.first['id'] as String,
          quantity: '15',
        ),
      );
    }
    final allDrafts = List<_RecipeItemDraft>.from(drafts);

    void disposeDrafts() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final draft in allDrafts) {
          draft.quantityController.dispose();
        }
      });
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(recipe == null ? 'Tambah Resep' : 'Edit Resep'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (recipe == null)
                  DropdownButtonFormField<String>(
                    initialValue: menuId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Menu'),
                    items: [
                      for (final m in _menus)
                        DropdownMenuItem(
                          value: m['id'] as String,
                          child: Text(m['name'] ?? '-'),
                        ),
                    ],
                    onChanged: (v) =>
                        setDialogState(() => menuId = v ?? menuId),
                  )
                else
                  TextFormField(
                    initialValue: recipe['menu_name'] as String? ?? '-',
                    readOnly: true,
                    decoration: const InputDecoration(labelText: 'Menu'),
                  ),
                if (recipe == null)
                  DropdownButtonFormField<String>(
                    initialValue: tempType,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Tipe Resep'),
                    items: const [
                      DropdownMenuItem(
                        value: 'UMUM',
                        child: Text('Umum (Hot & Iced)'),
                      ),
                      DropdownMenuItem(
                        value: 'HOT_ONLY',
                        child: Text('Hot Only'),
                      ),
                      DropdownMenuItem(
                        value: 'ICED_ONLY',
                        child: Text('Iced Only'),
                      ),
                    ],
                    onChanged: (v) =>
                        setDialogState(() => tempType = v ?? 'UMUM'),
                  )
                else
                  TextFormField(
                    initialValue: tempType,
                    readOnly: true,
                    decoration: const InputDecoration(labelText: 'Tipe Resep'),
                  ),
                const SizedBox(height: 8),
                for (var index = 0; index < drafts.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: drafts[index].ingredientId,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: 'Bahan ${index + 1}',
                                ),
                                items: [
                                  for (final ingredient in _ingredients)
                                    DropdownMenuItem(
                                      value: ingredient['id'] as String,
                                      child: Text(ingredient['name'] ?? '-'),
                                    ),
                                ],
                                onChanged: (value) {
                                  if (value != null) {
                                    setDialogState(
                                      () => drafts[index].ingredientId = value,
                                    );
                                  }
                                },
                              ),
                            ),
                            if (drafts.length > 1)
                              IconButton(
                                tooltip: 'Hapus bahan dari resep',
                                icon: const Icon(
                                  Icons.remove_circle_outline,
                                  color: Colors.red,
                                ),
                                onPressed: () => setDialogState(() {
                                  drafts.removeAt(index);
                                }),
                              ),
                          ],
                        ),
                        TextField(
                          controller: drafts[index].quantityController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Jumlah',
                          ),
                        ),
                      ],
                    ),
                  ),
                TextButton.icon(
                  onPressed: () {
                    final draft = _RecipeItemDraft(
                      ingredientId: _ingredients.first['id'] as String,
                      quantity: '1',
                    );
                    setDialogState(() {
                      drafts.add(draft);
                      allDrafts.add(draft);
                    });
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah Bahan'),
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

    if (ok != true || !mounted) {
      disposeDrafts();
      return;
    }

    final items = <Map<String, Object?>>[];
    for (final draft in drafts) {
      final quantity = double.tryParse(draft.quantityController.text);
      if (quantity == null || !quantity.isFinite || quantity <= 0) {
        disposeDrafts();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Isi semua takaran resep dengan benar.'),
          ),
        );
        return;
      }
      items.add({'ingredient_id': draft.ingredientId, 'quantity': quantity});
    }

    try {
      await ref
          .read(apiClientProvider)
          .postData(
            '/recipes',
            body: {
              'menu_id': menuId,
              'variant_id': recipe?['variant_id'],
              'temperature_type': tempType,
              'items': items,
            },
          );
      await _loadData();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan resep: ${apiErrorMessage(error)}'),
          ),
        );
      }
    } finally {
      disposeDrafts();
    }
  }

  Future<void> _confirmDeleteRecipe(Map<String, dynamic> recipe) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Resep?'),
        content: Text('Resep ${recipe['menu_name'] ?? ''} akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await ref
            .read(apiClientProvider)
            .deleteData('/recipes/${recipe['id']}');
        await _loadData();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal menghapus resep: ${apiErrorMessage(error)}'),
            ),
          );
        }
      }
    }
  }
}

class _RecipeItemDraft {
  _RecipeItemDraft({required this.ingredientId, required String quantity})
    : quantityController = TextEditingController(text: quantity);

  String ingredientId;
  final TextEditingController quantityController;
}

// -------------------------------------------------------------
// 4. MANAJEMEN STOK
// -------------------------------------------------------------
class _StockManagementPage extends ConsumerStatefulWidget {
  const _StockManagementPage();

  @override
  ConsumerState<_StockManagementPage> createState() =>
      _StockManagementPageState();
}

class _StockManagementPageState extends ConsumerState<_StockManagementPage> {
  bool _loading = false;
  List<Map<String, dynamic>> _stocks = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await ref
          .read(apiClientProvider)
          .getData('/inventory/stock-balances');
      setState(() {
        _stocks = (res['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final lowStock = _stocks.where((stock) => stock['is_low_stock'] == true);

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (lowStock.isNotEmpty)
            Card(
              color: Colors.red.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Peringatan stok minimum: ${lowStock.map((s) => s['ingredient_name']).join(', ')}',
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.restart_alt, color: Colors.red),
                label: const Text(
                  'Reset Stok',
                  style: TextStyle(color: Colors.red),
                ),
                onPressed: _confirmResetStock,
              ),
              FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Tambah Stok'),
                onPressed: _showAddStockDialog,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: _stocks.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Belum ada data stok.'),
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
                                'Bahan / Satuan',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                'Status',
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
                                'Sisa Stok',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 56,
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
                        itemCount: _stocks.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, idx) {
                          final s = _stocks[idx];
                          final sisa = _number(s['current_stock']);
                          final isOutOfStock = sisa <= 0;
                          final isLowStock =
                              !isOutOfStock && s['is_low_stock'] == true;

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
                                        s['ingredient_name'] ?? '-',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Stok minimum: ${_number(s['min_stock']).toStringAsFixed(0)}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade600,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        'Satuan: ${s['unit'] ?? '-'}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.teal.shade700,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            (isOutOfStock
                                                    ? Colors.red
                                                    : (isLowStock
                                                          ? Colors.orange
                                                          : Colors.green))
                                                .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        isOutOfStock
                                            ? 'Habis'
                                            : (isLowStock ? 'Menipis' : 'Aman'),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: isOutOfStock
                                              ? Colors.red
                                              : (isLowStock
                                                    ? Colors.deepOrange
                                                    : Colors.green),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${sisa.toStringAsFixed(0)} ${s['unit'] ?? '-'}',
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                          color: isOutOfStock
                                              ? Colors.red
                                              : (isLowStock
                                                    ? Colors.deepOrange
                                                    : Theme.of(
                                                        context,
                                                      ).colorScheme.primary),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 56,
                                  child: IconButton(
                                    tooltip: 'Hapus Stok',
                                    icon: const Icon(
                                      Icons.delete,
                                      size: 18,
                                      color: Colors.red,
                                    ),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 48,
                                      height: 48,
                                    ),
                                    onPressed: () => _confirmDeleteStock(s),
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
  }

  Future<void> _confirmDeleteStock(Map<String, dynamic> stock) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Stok?'),
        content: Text(
          'Baris ${stock['ingredient_name'] ?? ''} akan dihapus dari daftar '
          'stok. Data bahan baku tetap ada; saldo akan disesuaikan ke 0 dan '
          'riwayat pergerakan tetap tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await ref
            .read(apiClientProvider)
            .deleteData('/inventory/stock-balances/${stock['ingredient_id']}');
        await _loadData();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal menghapus stok: ${apiErrorMessage(error)}'),
            ),
          );
        }
      }
    }
  }

  Future<void> _showAddStockDialog() async {
    if (_stocks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Buat bahan baku sebelum menambah stok.')),
      );
      return;
    }
    final sizeCtrl = TextEditingController(text: '1000');
    String? ingredientId = _stocks.first['ingredient_id'] as String?;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final selectedStock = _stocks.firstWhere(
            (stock) => stock['ingredient_id'] == ingredientId,
            orElse: () => _stocks.first,
          );
          final unit = selectedStock['unit'] ?? '-';
          return AlertDialog(
            title: const Text('Tambah Stok'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: ingredientId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Nama Bahan Baku',
                    ),
                    items: [
                      for (final stock in _stocks)
                        DropdownMenuItem(
                          value: stock['ingredient_id'] as String,
                          child: Text(stock['ingredient_name'] ?? '-'),
                        ),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => ingredientId = value),
                  ),
                  TextField(
                    controller: sizeCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Isi Kemasan ($unit)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Harga satuan mengikuti harga terakhir: '
                      '${_rupiah(_number(selectedStock['last_purchase_price']))} / $unit',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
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
          );
        },
      ),
    );

    if (ok == true && mounted) {
      final packageSize = double.tryParse(sizeCtrl.text) ?? 0;
      if (ingredientId == null || !packageSize.isFinite || packageSize <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Periksa bahan dan isi kemasan.')),
        );
        return;
      }
      try {
        await ref
            .read(apiClientProvider)
            .postData(
              '/stock/add',
              body: {
                'ingredient_id': ingredientId,
                'package_size': packageSize,
                'idempotency_key': const Uuid().v4(),
              },
            );
        await _loadData();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menambah stok: $error')),
          );
        }
      }
    }
  }

  Future<void> _confirmResetStock() async {
    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Stok ke 0?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Seluruh saldo stok bahan akan di-reset menjadi 0. Masukkan PIN Admin:',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: 'PIN Admin'),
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
    if (ok == true && mounted) {
      try {
        await ref
            .read(apiClientProvider)
            .postData(
              '/stock/reset',
              body: {
                'admin_pin': pinCtrl.text,
                'idempotency_key': const Uuid().v4(),
              },
            );
        await _loadData();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Gagal mereset stok: $error')));
        }
      }
    }
  }
}

// -------------------------------------------------------------
// 5. MEJA DAN QR
// -------------------------------------------------------------
class _TablesManagementPage extends ConsumerStatefulWidget {
  const _TablesManagementPage();

  @override
  ConsumerState<_TablesManagementPage> createState() =>
      _TablesManagementPageState();
}

class _TablesManagementPageState extends ConsumerState<_TablesManagementPage> {
  bool _loading = false;
  List<Map<String, dynamic>> _tables = [];
  List<Map<String, dynamic>> _channels = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final api = ref.read(apiClientProvider);
      final responses = await Future.wait([
        api.getData('/tables'),
        api.getData('/channels'),
      ]);
      final tables = responses[0];
      final channels = responses[1];
      if (!mounted) return;
      setState(() {
        _tables = (tables['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _channels = (channels['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal memuat Manajemen QR: ${apiErrorMessage(error)}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddTableDialog,
        icon: const Icon(Icons.add),
        label: const Text('Tambah QR Menu'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'QR akan menampilkan menu aktif dari Manajemen Menu secara otomatis.',
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Link Channel Delivery',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Hanya channel dengan link yang diatur akan tampil di web QR.',
                    ),
                    if (_channels.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          'Belum ada channel. Tambahkan channel terlebih dahulu.',
                        ),
                      )
                    else
                      for (final channel in _channels)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(channel['name'] as String? ?? 'Channel'),
                          subtitle: Text(
                            (channel['delivery_url'] as String? ?? '').isEmpty
                                ? 'Link belum diatur'
                                : channel['delivery_url'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: TextButton(
                            onPressed: () => _editDeliveryLink(channel),
                            child: Text(
                              (channel['delivery_url'] as String? ?? '').isEmpty
                                  ? 'Atur'
                                  : 'Edit',
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: _tables.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada QR menu.'),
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
                                  'Menu Pelanggan',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'QR Code',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 50,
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
                          itemCount: _tables.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final t = _tables[idx];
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
                                          'Menu pelanggan',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Pindai untuk membuka menu',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Center(
                                      child: GestureDetector(
                                        onTap: () => _showQrDialog(t),
                                        child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                            border: Border.all(
                                              color: Colors.grey.shade300,
                                            ),
                                          ),
                                          child: QrImageView(
                                            data: _qrMenuLink(
                                              t['qr_token'] ?? 'QR-${idx + 1}',
                                            ),
                                            version: QrVersions.auto,
                                            size: 36.0,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 50,
                                    child: IconButton(
                                      icon: const Icon(
                                        Icons.qr_code,
                                        color: Colors.blue,
                                      ),
                                      onPressed: () => _showQrDialog(t),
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
      ),
    );
  }

  void _showQrDialog(Map<String, dynamic> t) {
    final token = t['qr_token'] ?? '';
    final link = _qrMenuLink(token);
    final linkIsConfigured = _hasQrMenuBaseUrl;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('QR Menu Pelanggan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: QrImageView(
                data: link,
                version: QrVersions.auto,
                size: 200.0,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              !linkIsConfigured
                  ? 'Atur QR_MENU_BASE_URL agar QR membuka menu pelanggan.'
                  : link,
              style: const TextStyle(fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: linkIsConfigured
                ? () async {
                    await Clipboard.setData(ClipboardData(text: link));
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Link QR berhasil disalin')),
                    );
                  }
                : null,
            child: const Text('Salin Link'),
          ),
          FilledButton(
            onPressed: linkIsConfigured ? () => _shareQr(link) : null,
            child: const Text('Download QR'),
          ),
        ],
      ),
    );
  }

  bool get _hasQrMenuBaseUrl {
    final uri = Uri.tryParse(_qrMenuBaseUrl.trim());
    return uri != null &&
        uri.hasScheme &&
        uri.host.isNotEmpty &&
        {'http', 'https'}.contains(uri.scheme.toLowerCase());
  }

  Future<void> _shareQr(String link) async {
    try {
      final byteData = await QrPainter(
        data: link,
        version: QrVersions.auto,
        gapless: true,
      ).toImageData(1024, format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Gambar QR tidak dapat dibuat.');
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              byteData.buffer.asUint8List(
                byteData.offsetInBytes,
                byteData.lengthInBytes,
              ),
              mimeType: 'image/png',
            ),
          ],
          fileNameOverrides: const ['qr-menu.png'],
          text: link,
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal membagikan QR: $error')));
      }
    }
  }

  Future<void> _editDeliveryLink(Map<String, dynamic> channel) async {
    var urlValue = channel['delivery_url'] as String? ?? '';
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Link Delivery ${channel['name'] ?? ''}'),
        content: TextFormField(
          initialValue: urlValue,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'URL channel',
            hintText: 'https://...',
          ),
          onChanged: (value) => urlValue = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, urlValue),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (value == null || !mounted) return;

    final url = value.trim();
    final uri = Uri.tryParse(url);
    if (url.isNotEmpty &&
        (uri == null ||
            !uri.hasScheme ||
            uri.host.isEmpty ||
            !{'http', 'https'}.contains(uri.scheme.toLowerCase()))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masukkan link HTTP atau HTTPS yang valid.'),
        ),
      );
      return;
    }
    try {
      await ref
          .read(apiClientProvider)
          .patchData(
            '/channels/${channel['id']}',
            body: {'delivery_url': url.isEmpty ? null : url},
          );
      await _loadData();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal menyimpan link delivery: ${apiErrorMessage(error)}',
            ),
          ),
        );
      }
    }
  }

  Future<void> _showAddTableDialog() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah QR Menu'),
        content: const Text(
          'QR ini akan membuka menu aktif yang tersedia untuk pelanggan.',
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
    );

    if (ok == true && mounted) {
      try {
        await ref
            .read(apiClientProvider)
            .postData(
              '/tables',
              body: {'name': 'QR Menu ${_tables.length + 1}'},
            );
        await _loadData();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal membuat QR menu: ${apiErrorMessage(error)}'),
            ),
          );
        }
      }
    }
  }
}

// -------------------------------------------------------------
// 6. MANAJEMEN CHANNEL
// -------------------------------------------------------------
class _ChannelsManagementPage extends ConsumerStatefulWidget {
  const _ChannelsManagementPage();

  @override
  ConsumerState<_ChannelsManagementPage> createState() =>
      _ChannelsManagementPageState();
}

class _ChannelsManagementPageState
    extends ConsumerState<_ChannelsManagementPage> {
  bool _loading = false;
  List<Map<String, dynamic>> _channels = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(apiClientProvider).getData('/channels');
      if (mounted) {
        setState(() {
          _channels = (res['items'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat channel: ${apiErrorMessage(error)}'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddChannelDialog,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Channel'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: _channels.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada channel penjualan.'),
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
                                  'Channel / Kode',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'Komisi',
                                  textAlign: TextAlign.center,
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
                          itemCount: _channels.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final c = _channels[idx];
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
                                          c['name'] ?? '-',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Kode: ${c['channel_code'] ?? c['code'] ?? '-'}',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Center(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.purple.withValues(
                                            alpha: 0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          '${_number(c['commission_percent'])}%',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.purple,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 44,
                                    child: Center(
                                      child: _OverflowMenu(
                                        tooltip: 'Aksi Channel',
                                        actions: const [
                                          _OverflowAction(
                                            'edit',
                                            'Edit Channel',
                                          ),
                                          _OverflowAction(
                                            'delete',
                                            'Hapus Channel',
                                            color: Colors.red,
                                          ),
                                        ],
                                        onSelected: (action) async {
                                          if (action == 'edit') {
                                            await _showEditChannelDialog(c);
                                            return;
                                          }
                                          try {
                                            await ref
                                                .read(apiClientProvider)
                                                .deleteData(
                                                  '/channels/${c['id']}',
                                                );
                                            await _loadData();
                                          } catch (error) {
                                            if (mounted) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'Gagal menghapus channel: '
                                                    '${apiErrorMessage(error)}',
                                                  ),
                                                ),
                                              );
                                            }
                                          }
                                        },
                                      ),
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
      ),
    );
  }

  Future<void> _showAddChannelDialog() async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final commCtrl = TextEditingController(text: '20');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Channel'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama Channel (mis. GoFood)',
              ),
            ),
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(
                labelText: 'Kode Channel (mis. GOFOOD)',
              ),
            ),
            TextField(
              controller: commCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Komisi (%)'),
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
    );

    if (ok == true && mounted) {
      try {
        await ref
            .read(apiClientProvider)
            .postData(
              '/channels',
              body: {
                'name': nameCtrl.text.trim(),
                'code': codeCtrl.text.trim().toUpperCase(),
                'commission_percent': double.tryParse(commCtrl.text) ?? 0,
              },
            );
        await _loadData();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Gagal menambah channel: ${apiErrorMessage(error)}',
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _showEditChannelDialog(Map<String, dynamic> channel) async {
    var channelName = channel['name'] as String? ?? '';
    var channelCode =
        (channel['code'] ?? channel['channel_code']) as String? ?? '';
    var commissionInput = _number(channel['commission_percent']).toString();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Channel'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: channelName,
                onChanged: (value) => channelName = value,
                decoration: const InputDecoration(labelText: 'Nama Channel'),
              ),
              TextFormField(
                initialValue: channelCode,
                onChanged: (value) => channelCode = value,
                decoration: const InputDecoration(labelText: 'Kode Channel'),
              ),
              TextFormField(
                initialValue: commissionInput,
                onChanged: (value) => commissionInput = value,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Komisi (%)'),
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
    );
    final name = channelName.trim();
    final code = channelCode.trim().toUpperCase();
    final commission = double.tryParse(commissionInput);
    if (ok != true || !mounted) return;
    if (commission == null ||
        !commission.isFinite ||
        commission < 0 ||
        commission > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Komisi harus antara 0 dan 100%.')),
      );
      return;
    }
    try {
      await ref
          .read(apiClientProvider)
          .patchData(
            '/channels/${channel['id']}',
            body: {
              'name': name,
              'code': code,
              'commission_percent': commission,
            },
          );
      await _loadData();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengubah channel: ${apiErrorMessage(error)}'),
          ),
        );
      }
    }
  }
}

// -------------------------------------------------------------
// 7. MANAJEMEN AKUN (SUPERADMIN ONLY)
// -------------------------------------------------------------
class _AccountsManagementPage extends ConsumerStatefulWidget {
  const _AccountsManagementPage();

  @override
  ConsumerState<_AccountsManagementPage> createState() =>
      _AccountsManagementPageState();
}

class _AccountsManagementPageState
    extends ConsumerState<_AccountsManagementPage> {
  bool _loading = false;
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _roles = [];
  List<Map<String, dynamic>> _outlets = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final uRes = await ref.read(apiClientProvider).getData('/users');
      final rRes = await ref.read(apiClientProvider).getData('/roles');
      final oRes = await ref.read(apiClientProvider).getData('/outlets');
      if (mounted) {
        setState(() {
          _users = (uRes['items'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();
          _roles = (rRes['items'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();
          _outlets = (oRes['items'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat akun: ${apiErrorMessage(error)}'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddUserDialog,
        icon: const Icon(Icons.person_add),
        label: const Text('Tambah Akun'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: _users.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada akun.'),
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
                                  'Akun / Username',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  'Role / Status',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 64,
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
                          itemCount: _users.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final u = _users[idx];
                            final role = (u['role'] as String? ?? '-')
                                .toUpperCase();
                            final isActive = u['is_active'] == true;

                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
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
                                          u['name'] ?? '-',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '@${u['username'] ?? '-'}',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                        if (u['outlet_id'] != null)
                                          Text(
                                            _outletName(u['outlet_id']),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                (role.contains('SUPER')
                                                        ? Colors.purple
                                                        : (role.contains(
                                                                'ADMIN',
                                                              )
                                                              ? Colors.blue
                                                              : Colors.green))
                                                    .withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            role,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: role.contains('SUPER')
                                                  ? Colors.purple
                                                  : (role.contains('ADMIN')
                                                        ? Colors.blue.shade700
                                                        : Colors
                                                              .green
                                                              .shade800),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          isActive ? 'Aktif' : 'Nonaktif',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: isActive
                                                ? Colors.green
                                                : Colors.red,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: 64,
                                    child: Center(
                                      child: _OverflowMenu(
                                        tooltip: 'Aksi Akun',
                                        actions: const [
                                          _OverflowAction(
                                            'outlet',
                                            'Ubah Outlet',
                                          ),
                                          _OverflowAction('reset', 'Reset PIN'),
                                          _OverflowAction(
                                            'delete',
                                            'Hapus Akun',
                                            color: Colors.red,
                                          ),
                                        ],
                                        onSelected: (action) {
                                          if (action == 'outlet') {
                                            _showChangeUserOutletDialog(u);
                                          } else if (action == 'reset') {
                                            _showResetUserPinDialog(u);
                                          } else {
                                            _confirmDeleteUser(u['id']);
                                          }
                                        },
                                      ),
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
      ),
    );
  }

  Future<void> _showAddUserDialog() async {
    final nameCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String role = 'kasir';
    String? outletId = _outlets.isEmpty ? null : _outlets.first['id'] as String;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Tambah Akun Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                ),
                TextField(
                  controller: userCtrl,
                  decoration: const InputDecoration(labelText: 'Username'),
                ),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                ),
                TextField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(labelText: 'PIN 6 Digit'),
                ),
                DropdownButtonFormField<String>(
                  value: role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: [
                    const DropdownMenuItem(
                      value: 'kasir',
                      child: Text('Kasir'),
                    ),
                    const DropdownMenuItem(
                      value: 'admin',
                      child: Text('Admin / Owner'),
                    ),
                    for (final r in _roles)
                      if (r['name'] != 'kasir' &&
                          r['name'] != 'admin' &&
                          r['name'] != 'super_admin')
                        DropdownMenuItem(
                          value: r['name'] as String,
                          child: Text(r['name'] ?? '-'),
                        ),
                  ],
                  onChanged: (v) => setDialogState(() => role = v ?? 'kasir'),
                ),
                if (_outlets.isNotEmpty)
                  DropdownButtonFormField<String>(
                    value: outletId,
                    decoration: const InputDecoration(labelText: 'Outlet'),
                    items: [
                      for (final outlet in _outlets)
                        DropdownMenuItem(
                          value: outlet['id'] as String,
                          child: Text(outlet['name'] as String? ?? '-'),
                        ),
                    ],
                    onChanged: (v) => setDialogState(() => outletId = v),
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
              child: const Text('Simpan Akun'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && mounted) {
      try {
        await ref
            .read(apiClientProvider)
            .postData(
              '/users',
              body: {
                'name': nameCtrl.text.trim(),
                'username': userCtrl.text.trim(),
                'password': passCtrl.text,
                'pin': pinCtrl.text,
                'role': role,
                if (outletId != null) 'outlet_id': outletId,
              },
            );
        await _loadData();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal menambah akun: ${apiErrorMessage(error)}'),
            ),
          );
        }
      }
    }
  }

  String _outletName(dynamic outletId) {
    final matches = _outlets.where((outlet) => outlet['id'] == outletId);
    return matches.isEmpty
        ? 'Outlet'
        : matches.first['name'] as String? ?? 'Outlet';
  }

  Future<void> _showChangeUserOutletDialog(Map<String, dynamic> user) async {
    if (_outlets.isEmpty) return;
    String outletId =
        user['outlet_id'] as String? ?? (_outlets.first['id'] as String);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Ubah Outlet: ${user['name'] ?? '-'}'),
          content: DropdownButtonFormField<String>(
            value: outletId,
            decoration: const InputDecoration(labelText: 'Outlet'),
            items: [
              for (final outlet in _outlets)
                DropdownMenuItem(
                  value: outlet['id'] as String,
                  child: Text(outlet['name'] as String? ?? '-'),
                ),
            ],
            onChanged: (value) =>
                setDialogState(() => outletId = value ?? outletId),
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
    if (ok == true && mounted) {
      try {
        await ref
            .read(apiClientProvider)
            .patchData('/users/${user['id']}', body: {'outlet_id': outletId});
        await _loadData();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Gagal mengubah outlet akun: ${apiErrorMessage(error)}',
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _showResetUserPinDialog(Map<String, dynamic> u) async {
    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Ubah PIN / Password: ${u['name']}'),
        content: TextField(
          controller: pinCtrl,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(labelText: 'PIN Baru 6 Digit'),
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
    );
    if (ok == true && mounted) {
      await ref
          .read(apiClientProvider)
          .patchData('/users/${u['id']}', body: {'pin': pinCtrl.text});
      _loadData();
    }
  }

  Future<void> _confirmDeleteUser(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Akun?'),
        content: const Text('Akun akan dinonaktifkan (soft-delete).'),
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
    if (ok == true && mounted) {
      await ref.read(apiClientProvider).deleteData('/users/$id');
      _loadData();
    }
  }
}

class _OutletsManagementPage extends ConsumerStatefulWidget {
  const _OutletsManagementPage();

  @override
  ConsumerState<_OutletsManagementPage> createState() =>
      _OutletsManagementPageState();
}

class _OutletsManagementPageState
    extends ConsumerState<_OutletsManagementPage> {
  List<Map<String, dynamic>> _outlets = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadOutlets();
  }

  Future<void> _loadOutlets() async {
    setState(() => _loading = true);
    try {
      final response = await ref.read(apiClientProvider).getData('/outlets');
      if (mounted) {
        setState(() {
          _outlets = (response['items'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat outlet: ${apiErrorMessage(error)}'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showAddOutletDialog() async {
    var outletName = '';
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tambah Outlet'),
        content: TextField(
          autofocus: true,
          onChanged: (value) => outletName = value,
          decoration: const InputDecoration(labelText: 'Nama Outlet'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, outletName),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .postData('/outlets', body: {'name': name.trim()});
      await _loadOutlets();
      ref.invalidate(outletsProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menambah outlet: ${apiErrorMessage(error)}'),
          ),
        );
      }
    }
  }

  Future<void> _editOutlet(Map<String, dynamic> outlet) async {
    var outletName = outlet['name'] as String? ?? '';
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ubah Nama Outlet'),
        content: TextFormField(
          initialValue: outletName,
          autofocus: true,
          onChanged: (value) => outletName = value,
          decoration: const InputDecoration(labelText: 'Nama Outlet'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, outletName),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    await _updateOutlet(outlet['id'] as String, {'name': name.trim()});
  }

  Future<void> _updateOutlet(
    String outletId,
    Map<String, Object> values,
  ) async {
    try {
      await ref
          .read(apiClientProvider)
          .patchData('/outlets/$outletId', body: values);
      await _loadOutlets();
      ref.invalidate(outletsProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal memperbarui outlet: ${apiErrorMessage(error)}',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _outlets.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _showAddOutletDialog,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Outlet'),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadOutlets,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: _outlets.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final outlet = _outlets[index];
                final isActive = outlet['is_active'] == true;
                final isDefault = outlet['is_default'] == true;
                return Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.store_outlined,
                      color: isActive ? Colors.green : Colors.grey,
                    ),
                    title: Text(outlet['name'] as String? ?? '-'),
                    subtitle: Text(
                      isDefault
                          ? 'Outlet utama · ${isActive ? 'Aktif' : 'Nonaktif'}'
                          : isActive
                          ? 'Aktif'
                          : 'Nonaktif',
                    ),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Aksi Outlet',
                      onSelected: (action) {
                        if (action == 'edit') {
                          _editOutlet(outlet);
                        } else {
                          _updateOutlet(outlet['id'] as String, {
                            'is_active': !isActive,
                          });
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('Ubah Nama'),
                        ),
                        if (!isDefault || !isActive)
                          PopupMenuItem(
                            value: 'toggle',
                            child: Text(isActive ? 'Nonaktifkan' : 'Aktifkan'),
                          ),
                      ],
                    ),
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

// -------------------------------------------------------------
// HELPER CARD
// -------------------------------------------------------------
class _InfoGrid extends StatelessWidget {
  const _InfoGrid({required this.children});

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

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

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
                mainAxisSize: MainAxisSize.min,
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
    );
  }
}

class _OverflowAction {
  const _OverflowAction(this.value, this.label, {this.color});

  final String value;
  final String label;
  final Color? color;
}

class _OverflowMenu extends StatelessWidget {
  const _OverflowMenu({
    required this.tooltip,
    required this.actions,
    required this.onSelected,
  });

  final String tooltip;
  final List<_OverflowAction> actions;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: tooltip,
      icon: const Icon(Icons.more_vert),
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final action in actions)
          PopupMenuItem<String>(
            value: action.value,
            child: Text(action.label, style: TextStyle(color: action.color)),
          ),
      ],
    );
  }
}

double _number(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0.0;
  return 0.0;
}

String _formatQuantity(dynamic value) {
  final quantity = _number(value);
  if (quantity == 0) return '0';
  final formatted = quantity.toStringAsFixed(4);
  return formatted
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

String _rupiah(double value) =>
    NumberFormat.currency(symbol: 'Rp ', decimalDigits: 0).format(value);

String _qrMenuLink(String token) {
  final baseUrl = _qrMenuBaseUrl.trim();
  if (baseUrl.isEmpty) return token;
  final uri = Uri.tryParse(baseUrl);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return token;
  return uri
      .replace(queryParameters: {...uri.queryParameters, 'token': token})
      .toString();
}
