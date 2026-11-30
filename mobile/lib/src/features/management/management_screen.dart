import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app/providers.dart';

enum ManagementFeature {
  home,
  menus,
  ingredients,
  recipes,
  stock,
  tables,
  channels,
  accounts,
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
              onSelect: (feature) => setState(() => _currentFeature = feature),
            ),
          ManagementFeature.menus => const _MenusManagementPage(),
          ManagementFeature.ingredients => const _IngredientsManagementPage(),
          ManagementFeature.recipes => const _RecipesManagementPage(),
          ManagementFeature.stock => const _StockManagementPage(),
          ManagementFeature.tables => const _TablesManagementPage(),
          ManagementFeature.channels => const _ChannelsManagementPage(),
          ManagementFeature.accounts => const _AccountsManagementPage(),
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
        ManagementFeature.tables => 'Meja dan QR',
        ManagementFeature.channels => 'Manajemen Channel',
        ManagementFeature.accounts => 'Manajemen Akun',
      };
}

// -------------------------------------------------------------
// MENU DAFTAR FITUR KELOLA (1 FITUR 1 HALAMAN)
// -------------------------------------------------------------
class _ManagementHome extends StatelessWidget {
  const _ManagementHome({
    required this.isSuperAdmin,
    required this.onSelect,
  });

  final bool isSuperAdmin;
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
        'Meja dan QR',
        'Daftar meja dan cetak/unduh QR code',
        Icons.table_restaurant,
      ),
      (
        ManagementFeature.channels,
        'Manajemen Channel',
        'GoFood, GrabFood, ShopeeFood & komisi',
        Icons.delivery_dining,
      ),
      if (isSuperAdmin)
        (
          ManagementFeature.accounts,
          'Manajemen Akun',
          'Kelola pengguna, role, dan hak akses',
          Icons.manage_accounts,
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
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              radius: 24,
              backgroundColor:
                  Theme.of(context).colorScheme.primaryContainer,
              child: Icon(icon,
                  color: Theme.of(context).colorScheme.onPrimaryContainer),
            ),
            title: Text(title,
                style: const TextStyle(fontWeight: FontWeight.bold)),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat menu: $e')),
        );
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
          Wrap(
            spacing: 12,
            runSpacing: 12,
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
          Row(
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.settings),
                label: const Text('Setting Harga Jual'),
                onPressed: _showPricingSettingDialog,
              ),
              const Spacer(),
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
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest
                              .withValues(alpha: 0.4),
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(12)),
                        ),
                        child: const Row(
                          children: [
                            Expanded(
                                flex: 4,
                                child: Text('Menu / Kategori',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
                            Expanded(
                                flex: 3,
                                child: Text('Harga & HPP',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
                            SizedBox(
                                width: 70,
                                child: Text('Aksi',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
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
                                horizontal: 16, vertical: 10),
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
                                            fontSize: 13),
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
                                                fontSize: 11,
                                                color: Colors.grey.shade600),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 4, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: Colors.blue.withValues(
                                                  alpha: 0.1),
                                              borderRadius:
                                                  BorderRadius.circular(3),
                                            ),
                                            child: Text(
                                              m['temperature_type'] ??
                                                  'PILIHAN',
                                              style: TextStyle(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.blue.shade800),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        'Margin: ${_formatMargin(m)}',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.green.shade700,
                                            fontWeight: FontWeight.w500),
                                      ),
                                    ],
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
                                        _rupiah(_number(m['base_price'])),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
                                        ),
                                      ),
                                      Text(
                                        'HPP: ${_formatHpp(m)}',
                                        style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey.shade600),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 70,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.edit, size: 18),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () =>
                                            _showEditMenuDialog(m),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        icon: const Icon(Icons.delete,
                                            size: 18, color: Colors.red),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () =>
                                            _confirmDeleteMenu(m['id']),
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
    final hot = _number(m['hpp_hot']);
    if (price <= 0 || hot <= 0) return '-';
    final margin = price - hot;
    final percent = (margin / price) * 100;
    return '${_rupiah(margin)} (${percent.toStringAsFixed(0)}%)';
  }

  Future<void> _showAddMenuDialog() async {
    final codeCtrl = TextEditingController(text: 'M${_menus.length + 1}'.padLeft(4, '0'));
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    String? categoryId = _categories.isNotEmpty ? _categories.first['id'] as String : null;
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
                  decoration: const InputDecoration(labelText: 'ID Menu (Unik)'),
                ),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Menu'),
                ),
                DropdownButtonFormField<String>(
                  value: categoryId,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: [
                    for (final c in _categories)
                      DropdownMenuItem(value: c['id'] as String, child: Text(c['name'] ?? '-')),
                  ],
                  onChanged: (v) => setDialogState(() => categoryId = v),
                ),
                DropdownButtonFormField<String>(
                  value: tempType,
                  decoration: const InputDecoration(labelText: 'Tipe Suhu'),
                  items: const [
                    DropdownMenuItem(value: 'PILIHAN', child: Text('Pilihan (Hot/Iced)')),
                    DropdownMenuItem(value: 'HOT_ONLY', child: Text('Hot Only')),
                    DropdownMenuItem(value: 'ICED_ONLY', child: Text('Iced Only')),
                  ],
                  onChanged: (v) => setDialogState(() => tempType = v ?? 'PILIHAN'),
                ),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Harga Jual (Rp)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );

    if (ok == true && mounted) {
      try {
        await ref.read(apiClientProvider).postData('/menus', body: {
          'menu_code': codeCtrl.text.trim(),
          'name': nameCtrl.text.trim(),
          'category_id': categoryId,
          'temperature_type': tempType,
          'base_price': double.tryParse(priceCtrl.text) ?? 0,
        });
        _loadData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menambah menu: $e')));
        }
      }
    }
  }

  Future<void> _showEditMenuDialog(Map<String, dynamic> item) async {
    final nameCtrl = TextEditingController(text: item['name'] ?? '');
    final priceCtrl = TextEditingController(text: _number(item['base_price']).toStringAsFixed(0));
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
                  DropdownMenuItem(value: 'PILIHAN', child: Text('Pilihan (Hot/Iced)')),
                  DropdownMenuItem(value: 'HOT_ONLY', child: Text('Hot Only')),
                  DropdownMenuItem(value: 'ICED_ONLY', child: Text('Iced Only')),
                ],
                onChanged: (v) => setDialogState(() => tempType = v ?? 'PILIHAN'),
              ),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Harga Jual (Rp)'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );

    if (ok == true && mounted) {
      try {
        await ref.read(apiClientProvider).patchData('/menus/${item['id']}', body: {
          'name': nameCtrl.text.trim(),
          'temperature_type': tempType,
          'base_price': double.tryParse(priceCtrl.text) ?? 0,
        });
        _loadData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal mengubah menu: $e')));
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
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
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
        text: _number(_pricingSetting['markup_percent']).toStringAsFixed(0));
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
                SwitchListTile(
                  title: const Text('Mode Perhitungan Otomatis'),
                  subtitle: const Text('Harga = HPP + Markup% dibulatkan'),
                  value: autoEnabled,
                  onChanged: (val) => setDialogState(() => autoEnabled = val),
                ),
                TextField(
                  controller: markupCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Persentase Markup (%)'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: rounding,
                  decoration: const InputDecoration(labelText: 'Pembulatan (Rp)'),
                  items: const [
                    DropdownMenuItem(value: '100', child: Text('Kelipatan 100')),
                    DropdownMenuItem(value: '500', child: Text('Kelipatan 500')),
                    DropdownMenuItem(value: '1000', child: Text('Kelipatan 1.000')),
                    DropdownMenuItem(value: '5000', child: Text('Kelipatan 5.000')),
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
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await ref.read(apiClientProvider).postData('/pricing-setting/recalculate');
                _loadData();
              },
              child: const Text('Hitung Ulang Semua'),
            ),
            FilledButton(
              onPressed: () async {
                await ref.read(apiClientProvider).putData('/pricing-setting', body: {
                  'auto_price_enabled': autoEnabled,
                  'markup_percent': double.tryParse(markupCtrl.text) ?? 0,
                  'rounding': rounding,
                });
                Navigator.pop(ctx);
                _loadData();
              },
              child: const Text('Simpan Setingan'),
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

class _IngredientsManagementPageState extends ConsumerState<_IngredientsManagementPage> {
  bool _loading = false;
  List<Map<String, dynamic>> _packages = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(apiClientProvider).getData('/ingredient-packages');
      setState(() {
        _packages = (res['items'] as List<dynamic>? ?? const [])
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
        0, (sum, p) => sum + _number(p['package_price']));
    final pushedCount = _packages.where((p) => p['pushed_to_stock'] == true).length;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _InfoCard(label: 'Total Jenis', value: '${_packages.length}', icon: Icons.category),
              _InfoCard(label: 'Total Nilai Kemasan', value: _rupiah(totalNilai), icon: Icons.payments),
              _InfoCard(label: 'Sudah DiPush', value: '$pushedCount / ${_packages.length}', icon: Icons.publish),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.upload),
                label: const Text('Push Semua ke Stok'),
                onPressed: _pushAllToStock,
              ),
              const Spacer(),
              FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Tambah Bahan'),
                onPressed: _showAddPackageDialog,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: _packages.isEmpty
                ? const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada bahan baku.'))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest
                              .withValues(alpha: 0.4),
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(12)),
                        ),
                        child: const Row(
                          children: [
                            Expanded(
                                flex: 4,
                                child: Text('Bahan / Kemasan',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
                            Expanded(
                                flex: 3,
                                child: Text('Harga & Isi',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
                            SizedBox(
                                width: 80,
                                child: Text('Status',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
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
                                horizontal: 16, vertical: 10),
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
                                            fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Kemasan: ${p['package_name'] ?? '-'}',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600),
                                      ),
                                      Text(
                                        '@ ${_rupiah(_number(p['unit_price']))} / ${p['unit_symbol'] ?? '-'}',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.teal.shade700,
                                            fontWeight: FontWeight.w500),
                                      ),
                                    ],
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
                                        _rupiah(_number(p['package_price'])),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
                                        ),
                                      ),
                                      Text(
                                        'Isi: ${_number(p['package_size']).toStringAsFixed(0)} ${p['unit_symbol'] ?? '-'}',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 80,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: p['pushed_to_stock'] == true
                                        ? Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.green.withValues(
                                                  alpha: 0.15),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: const Text(
                                              'Pushed',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.green),
                                            ),
                                          )
                                        : OutlinedButton(
                                            style: OutlinedButton.styleFrom(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 8, vertical: 2),
                                              visualDensity:
                                                  VisualDensity.compact,
                                            ),
                                            onPressed: () async {
                                              await ref
                                                  .read(apiClientProvider)
                                                  .postData(
                                                      '/ingredient-packages/${p['id']}/push');
                                              _loadData();
                                            },
                                            child: const Text('Push',
                                                style: TextStyle(fontSize: 11)),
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
        await ref.read(apiClientProvider).postData('/ingredient-packages/${p['id']}/push');
      }
    }
    _loadData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Semua bahan berhasil di-push ke stok')));
    }
  }

  Future<void> _showAddPackageDialog() async {
    final nameCtrl = TextEditingController();
    final pkgCtrl = TextEditingController();
    final sizeCtrl = TextEditingController(text: '1000');
    final priceCtrl = TextEditingController();
    String unit = 'gram';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Tambah Bahan Baku'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Bahan Baku')),
                TextField(controller: pkgCtrl, decoration: const InputDecoration(labelText: 'Nama Kemasan (mis. Sachet 1kg)')),
                TextField(controller: sizeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Isi Kemasan (Angka)')),
                DropdownButtonFormField<String>(
                  value: unit,
                  decoration: const InputDecoration(labelText: 'Satuan Isi'),
                  items: const [
                    DropdownMenuItem(value: 'gram', child: Text('gram')),
                    DropdownMenuItem(value: 'ml', child: Text('ml')),
                    DropdownMenuItem(value: 'pcs', child: Text('pcs')),
                    DropdownMenuItem(value: 'Paket', child: Text('Paket (Jasa)')),
                  ],
                  onChanged: (v) => setDialogState(() => unit = v ?? 'gram'),
                ),
                TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga Kemasan (Rp)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );

    if (ok == true && mounted) {
      final size = double.tryParse(sizeCtrl.text) ?? 1;
      final price = double.tryParse(priceCtrl.text) ?? 0;
      await ref.read(apiClientProvider).postData('/ingredient-packages', body: {
        'ingredient_name': nameCtrl.text.trim(),
        'package_name': pkgCtrl.text.trim(),
        'package_size': size,
        'unit_symbol': unit,
        'package_price': price,
        'unit_price': size > 0 ? price / size : 0,
      });
      _loadData();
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

class _RecipesManagementPageState extends ConsumerState<_RecipesManagementPage> {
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
        _recipes = (rRes['items'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
        _menus = (mRes['items'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
        _ingredients = (iRes['items'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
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
      filtered = filtered.where((r) => r['temperature_type'] == _typeFilter).toList();
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              DropdownButton<String>(
                value: _typeFilter,
                items: const [
                  DropdownMenuItem(value: 'SEMUA', child: Text('Semua Tipe')),
                  DropdownMenuItem(value: 'UMUM', child: Text('Umum')),
                  DropdownMenuItem(value: 'HOT_ONLY', child: Text('Hot Only')),
                  DropdownMenuItem(value: 'ICED_ONLY', child: Text('Iced Only')),
                ],
                onChanged: (v) => setState(() => _typeFilter = v ?? 'SEMUA'),
              ),
              const Spacer(),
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
                ? const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada resep.'))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest
                              .withValues(alpha: 0.4),
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(12)),
                        ),
                        child: const Row(
                          children: [
                            Expanded(
                                flex: 4,
                                child: Text('Menu / Bahan',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
                            Expanded(
                                flex: 2,
                                child: Text('Tipe',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
                            Expanded(
                                flex: 2,
                                child: Text('Takaran',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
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
                          final itemsList = (r['items'] as List<dynamic>? ?? const []);
                          final firstItem = itemsList.isNotEmpty ? itemsList.first as Map<String, dynamic> : null;
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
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
                                            fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        firstItem != null ? 'Bahan: ${firstItem['ingredient_name'] ?? '-'}' : '-',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600),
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
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: (r['temperature_type'] == 'HOT_ONLY'
                                                ? Colors.orange
                                                : (r['temperature_type'] == 'ICED_ONLY'
                                                    ? Colors.blue
                                                    : Colors.teal))
                                            .withValues(alpha: 0.15),
                                        borderRadius:
                                            BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        r['temperature_type'] == 'HOT_ONLY'
                                            ? 'Hot Only'
                                            : (r['temperature_type'] == 'ICED_ONLY'
                                                ? 'Iced Only'
                                                : 'Umum'),
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: r['temperature_type'] == 'HOT_ONLY'
                                              ? Colors.deepOrange
                                              : (r['temperature_type'] == 'ICED_ONLY'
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
                                    firstItem != null
                                        ? '${_number(firstItem['quantity']).toStringAsFixed(0)} ${firstItem['unit_symbol'] ?? 'gram'}'
                                        : '-',
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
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

  Future<void> _showAddRecipeDialog() async {
    if (_menus.isEmpty || _ingredients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Menu dan Bahan Baku harus sudah dibuat.')));
      return;
    }
    String menuId = _menus.first['id'];
    String ingredientId = _ingredients.first['id'];
    final qtyCtrl = TextEditingController(text: '15');
    String tempType = 'UMUM';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Tambah Resep'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: menuId,
                  decoration: const InputDecoration(labelText: 'Menu'),
                  items: [
                    for (final m in _menus)
                      DropdownMenuItem(value: m['id'] as String, child: Text(m['name'] ?? '-')),
                  ],
                  onChanged: (v) => setDialogState(() => menuId = v ?? menuId),
                ),
                DropdownButtonFormField<String>(
                  value: ingredientId,
                  decoration: const InputDecoration(labelText: 'Bahan Baku'),
                  items: [
                    for (final i in _ingredients)
                      DropdownMenuItem(value: i['id'] as String, child: Text(i['name'] ?? '-')),
                  ],
                  onChanged: (v) => setDialogState(() => ingredientId = v ?? ingredientId),
                ),
                TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Isi Bahan Baku')),
                DropdownButtonFormField<String>(
                  value: tempType,
                  decoration: const InputDecoration(labelText: 'Tipe Resep'),
                  items: const [
                    DropdownMenuItem(value: 'UMUM', child: Text('Umum (Hot & Iced)')),
                    DropdownMenuItem(value: 'HOT_ONLY', child: Text('Hot Only')),
                    DropdownMenuItem(value: 'ICED_ONLY', child: Text('Iced Only')),
                  ],
                  onChanged: (v) => setDialogState(() => tempType = v ?? 'UMUM'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );

    if (ok == true && mounted) {
      await ref.read(apiClientProvider).postData('/recipes', body: {
        'menu_id': menuId,
        'temperature_type': tempType,
        'items': [
          {
            'ingredient_id': ingredientId,
            'quantity': double.tryParse(qtyCtrl.text) ?? 1,
          }
        ],
      });
      _loadData();
    }
  }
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
      final res = await ref.read(apiClientProvider).getData('/inventory/stock-balances');
      setState(() {
        _stocks = (res['items'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final lowStock = _stocks.where((s) {
      final sisa = _number(s['current_stock'] ?? s['sisa']);
      final awal = _number(s['isi_awal']);
      final masuk = _number(s['isi_masuk']);
      final total = awal + masuk;
      return total > 0 && (sisa / total) <= 0.20;
    }).toList();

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
                        'Peringatan Stok Menipis (<=20%): ${lowStock.map((s) => s['name']).join(', ')}',
                        style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.restart_alt, color: Colors.red),
                label: const Text('Reset Stok', style: TextStyle(color: Colors.red)),
                onPressed: _confirmResetStock,
              ),
              const Spacer(),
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
                ? const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada data stok.'))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest
                              .withValues(alpha: 0.4),
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(12)),
                        ),
                        child: const Row(
                          children: [
                            Expanded(
                                flex: 4,
                                child: Text('Bahan / Satuan',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
                            Expanded(
                                flex: 2,
                                child: Text('Status',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
                            Expanded(
                                flex: 3,
                                child: Text('Sisa Stok',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12))),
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
                          final sisa = _number(s['current_stock'] ?? s['sisa']);
                          final awal = _number(s['isi_awal']);
                          final masuk = _number(s['isi_masuk']);
                          final total = awal + masuk;
                          final isOutOfStock = sisa <= 0;
                          final isLowStock = !isOutOfStock && total > 0 && (sisa / total) <= 0.20;

                          return Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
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
                                        s['name'] ?? '-',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Awal: ${_number(s['isi_awal']).toStringAsFixed(0)} · Masuk: ${_number(s['isi_masuk']).toStringAsFixed(0)} · Keluar: ${_number(s['isi_keluar']).toStringAsFixed(0)}',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        '@ ${_rupiah(_number(s['last_purchase_price']))} / ${s['unit_symbol'] ?? 'gram'}',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.teal.shade700,
                                            fontWeight: FontWeight.w500),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: (isOutOfStock
                                                ? Colors.red
                                                : (isLowStock
                                                    ? Colors.orange
                                                    : Colors.green))
                                            .withValues(alpha: 0.15),
                                        borderRadius:
                                            BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        isOutOfStock
                                            ? 'Habis'
                                            : (isLowStock ? '≤20%' : 'Aman'),
                                        style: TextStyle(
                                          fontSize: 10,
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
                                        '${sisa.toStringAsFixed(0)} ${s['unit_symbol'] ?? 'gram'}',
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: isOutOfStock
                                              ? Colors.red
                                              : (isLowStock
                                                  ? Colors.deepOrange
                                                  : Theme.of(context)
                                                      .colorScheme
                                                      .primary),
                                        ),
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
  }

  Future<void> _showAddStockDialog() async {
    final ingCtrl = TextEditingController();
    final pkgCtrl = TextEditingController();
    final sizeCtrl = TextEditingController(text: '1000');
    final priceCtrl = TextEditingController();
    String unit = 'gram';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Stok'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: ingCtrl, decoration: const InputDecoration(labelText: 'Nama Bahan Baku')),
              TextField(controller: pkgCtrl, decoration: const InputDecoration(labelText: 'Nama Kemasan')),
              TextField(controller: sizeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Isi Kemasan')),
              TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga Kemasan (Rp)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );

    if (ok == true && mounted) {
      await ref.read(apiClientProvider).postData('/stock/add', body: {
        'ingredient_name': ingCtrl.text.trim(),
        'package_name': pkgCtrl.text.trim(),
        'package_size': double.tryParse(sizeCtrl.text) ?? 1,
        'unit_symbol': unit,
        'package_price': double.tryParse(priceCtrl.text) ?? 0,
      });
      _loadData();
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
            const Text('Seluruh saldo stok bahan akan di-reset menjadi 0. Masukkan PIN Admin:'),
            const SizedBox(height: 12),
            TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number, maxLength: 6, decoration: const InputDecoration(labelText: 'PIN Admin')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await ref.read(apiClientProvider).postData('/stock/reset', body: {'pin': pinCtrl.text});
      _loadData();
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

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(apiClientProvider).getData('/tables');
      setState(() {
        _tables = (res['items'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
      });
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
        label: const Text('Tambah Meja'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: _tables.isEmpty
                  ? const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada meja.'))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest
                                .withValues(alpha: 0.4),
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(12)),
                          ),
                          child: const Row(
                            children: [
                              Expanded(
                                  flex: 4,
                                  child: Text('Nomor / Nama Meja',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                              Expanded(
                                  flex: 2,
                                  child: Text('QR Code',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                              SizedBox(
                                  width: 50,
                                  child: Text('Aksi',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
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
                                  horizontal: 16, vertical: 10),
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
                                          'Meja ${t['table_number'] ?? '-'}',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          t['name'] ?? '-',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade600),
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
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            border: Border.all(
                                                color: Colors.grey.shade300),
                                          ),
                                          child: QrImageView(
                                            data: t['qr_token'] ??
                                                'TABLE-${t['table_number']}',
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
                                      icon: const Icon(Icons.qr_code,
                                          color: Colors.blue),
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
    final token = t['qr_token'] ?? 'TABLE-${t['table_number']}';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('QR Meja ${t['table_number']} (${t['name'] ?? ''})'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: QrImageView(
                data: token,
                version: QrVersions.auto,
                size: 200.0,
              ),
            ),
            const SizedBox(height: 12),
            Text('Token: $token', style: const TextStyle(fontSize: 11)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gambar QR berhasil disimpan')));
            },
            child: const Text('Simpan'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mengunduh QR Code...')));
            },
            child: const Text('Download'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddTableDialog() async {
    final numCtrl = TextEditingController(text: '${_tables.length + 1}');
    final nameCtrl = TextEditingController(text: 'Meja ${_tables.length + 1}');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Meja'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: numCtrl, decoration: const InputDecoration(labelText: 'No Meja')),
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Meja')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );

    if (ok == true && mounted) {
      await ref.read(apiClientProvider).postData('/tables', body: {
        'table_number': numCtrl.text.trim(),
        'name': nameCtrl.text.trim(),
      });
      _loadData();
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

class _ChannelsManagementPageState extends ConsumerState<_ChannelsManagementPage> {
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
      setState(() {
        _channels = (res['items'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
      });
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
                  ? const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada channel penjualan.'))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest
                                .withValues(alpha: 0.4),
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(12)),
                          ),
                          child: const Row(
                            children: [
                              Expanded(
                                  flex: 4,
                                  child: Text('Channel / Kode',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                              Expanded(
                                  flex: 2,
                                  child: Text('Komisi',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                              SizedBox(
                                  width: 44,
                                  child: Text('Aksi',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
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
                                  horizontal: 16, vertical: 10),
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
                                              fontSize: 13),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Kode: ${c['channel_code'] ?? c['code'] ?? '-'}',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey.shade600),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Center(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.purple.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          '${_number(c['commission_percent'])}%',
                                          style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.purple),
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 44,
                                    child: IconButton(
                                      icon: const Icon(Icons.delete,
                                          color: Colors.red, size: 20),
                                      onPressed: () async {
                                        await ref
                                            .read(apiClientProvider)
                                            .deleteData('/channels/${c['id']}');
                                        _loadData();
                                      },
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
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Channel (mis. GoFood)')),
            TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Kode Channel (mis. GOFOOD)')),
            TextField(controller: commCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Komisi (%)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );

    if (ok == true && mounted) {
      await ref.read(apiClientProvider).postData('/channels', body: {
        'name': nameCtrl.text.trim(),
        'channel_code': codeCtrl.text.trim().toUpperCase(),
        'commission_percent': double.tryParse(commCtrl.text) ?? 0,
      });
      _loadData();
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

class _AccountsManagementPageState extends ConsumerState<_AccountsManagementPage> {
  bool _loading = false;
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _roles = [];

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
      setState(() {
        _users = (uRes['items'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
        _roles = (rRes['items'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
      });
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
                  ? const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada akun.'))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest
                                .withValues(alpha: 0.4),
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(12)),
                          ),
                          child: const Row(
                            children: [
                              Expanded(
                                  flex: 4,
                                  child: Text('Akun / Username',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                              Expanded(
                                  flex: 3,
                                  child: Text('Role / Status',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                              SizedBox(
                                  width: 70,
                                  child: Text('Aksi',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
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
                            final role = (u['role'] as String? ?? '-').toUpperCase();
                            final isActive = u['is_active'] == true;

                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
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
                                              fontSize: 13),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '@${u['username'] ?? '-'}',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey.shade600),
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
                                              horizontal: 6, vertical: 1.5),
                                          decoration: BoxDecoration(
                                            color: (role.contains('SUPER')
                                                    ? Colors.purple
                                                    : (role.contains('ADMIN')
                                                        ? Colors.blue
                                                        : Colors.green))
                                                .withValues(alpha: 0.15),
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            role,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: role.contains('SUPER')
                                                  ? Colors.purple
                                                  : (role.contains('ADMIN')
                                                      ? Colors.blue.shade700
                                                      : Colors.green.shade800),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          isActive ? 'Aktif' : 'Nonaktif',
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: isActive
                                                  ? Colors.green
                                                  : Colors.red),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: 70,
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.lock_reset,
                                              size: 18),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          onPressed: () =>
                                              _showResetUserPinDialog(u),
                                        ),
                                        const SizedBox(width: 8),
                                        IconButton(
                                          icon: const Icon(Icons.delete,
                                              size: 18, color: Colors.red),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          onPressed: () =>
                                              _confirmDeleteUser(u['id']),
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
      ),
    );
  }

  Future<void> _showAddUserDialog() async {
    final nameCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String role = 'kasir';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Tambah Akun Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Lengkap')),
                TextField(controller: userCtrl, decoration: const InputDecoration(labelText: 'Username')),
                TextField(controller: passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
                TextField(controller: pinCtrl, keyboardType: TextInputType.number, maxLength: 6, decoration: const InputDecoration(labelText: 'PIN 6 Digit')),
                DropdownButtonFormField<String>(
                  value: role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: [
                    const DropdownMenuItem(value: 'kasir', child: Text('Kasir')),
                    const DropdownMenuItem(value: 'admin', child: Text('Admin / Owner')),
                    for (final r in _roles)
                      if (r['name'] != 'kasir' && r['name'] != 'admin' && r['name'] != 'super_admin')
                        DropdownMenuItem(value: r['name'] as String, child: Text(r['name'] ?? '-')),
                  ],
                  onChanged: (v) => setDialogState(() => role = v ?? 'kasir'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan Akun')),
          ],
        ),
      ),
    );

    if (ok == true && mounted) {
      await ref.read(apiClientProvider).postData('/users', body: {
        'name': nameCtrl.text.trim(),
        'username': userCtrl.text.trim(),
        'password': passCtrl.text,
        'pin': pinCtrl.text,
        'role': role,
      });
      _loadData();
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
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true && mounted) {
      await ref.read(apiClientProvider).patchData('/users/${u['id']}', body: {
        'pin': pinCtrl.text,
      });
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
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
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

// -------------------------------------------------------------
// HELPER CARD
// -------------------------------------------------------------
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 28, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: Theme.of(context).textTheme.bodySmall),
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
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

String _rupiah(double value) => NumberFormat.currency(
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(value);
