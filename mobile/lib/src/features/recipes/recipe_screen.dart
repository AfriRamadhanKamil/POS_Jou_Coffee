import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/api/api_client.dart';

class RecipeScreen extends ConsumerStatefulWidget {
  const RecipeScreen({super.key});

  @override
  ConsumerState<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends ConsumerState<RecipeScreen> {
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _recipes = [];
  bool _loading = true;
  String? _error;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadRecipes();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRecipes() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await ref
          .read(apiClientProvider)
          .getData('/recipes/guide');
      if (!mounted) return;
      setState(() {
        _recipes = (response['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
      });
    } catch (error) {
      if (mounted) setState(() => _error = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _recipes.where((recipe) {
      final query = _search.trim().toLowerCase();
      if (query.isEmpty) return true;
      final menuName = (recipe['menu_name'] as String? ?? '').toLowerCase();
      final variantName = (recipe['variant_name'] as String? ?? '')
          .toLowerCase();
      final items = (recipe['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>();
      return menuName.contains(query) ||
          variantName.contains(query) ||
          items.any(
            (item) => (item['ingredient_name'] as String? ?? '')
                .toLowerCase()
                .contains(query),
          );
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Resep')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadRecipes,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      labelText: 'Cari menu atau bahan',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _search.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Hapus pencarian',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _search = '');
                              },
                              icon: const Icon(Icons.clear),
                            ),
                    ),
                    onChanged: (value) => setState(() => _search = value),
                  ),
                  const SizedBox(height: 12),
                  if (_error != null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Text('Gagal memuat resep: $_error'),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: _loadRecipes,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 32),
                      child: Center(
                        child: Text(
                          _recipes.isEmpty
                              ? 'Belum ada resep yang tersedia.'
                              : 'Tidak ada resep yang cocok.',
                        ),
                      ),
                    )
                  else
                    for (final recipe in filtered) _RecipeCard(recipe: recipe),
                ],
              ),
            ),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.recipe});

  final Map<String, dynamic> recipe;

  @override
  Widget build(BuildContext context) {
    final items = (recipe['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final variant = recipe['variant_name'] as String?;
    final type = switch (recipe['temperature_type']) {
      'HOT_ONLY' => 'Hot Only',
      'ICED_ONLY' => 'Iced Only',
      _ => 'Umum',
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        leading: const Icon(Icons.coffee),
        title: Text(
          recipe['menu_name'] as String? ?? '-',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          [
            if (variant != null && variant.isNotEmpty) variant,
            type,
          ].join(' · '),
        ),
        children: items.isEmpty
            ? const [
                ListTile(title: Text('Belum ada bahan aktif pada resep ini.')),
              ]
            : [
                for (final item in items)
                  ListTile(
                    dense: true,
                    title: Text(item['ingredient_name'] as String? ?? '-'),
                    trailing: Text(
                      '${_formatQuantity(item['quantity'])} '
                      '${item['unit_symbol'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
      ),
    );
  }
}

String _formatQuantity(dynamic value) {
  final quantity = value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '') ?? 0;
  if (quantity == 0) return '0';
  return quantity
      .toStringAsFixed(4)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}
