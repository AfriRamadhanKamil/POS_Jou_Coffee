import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/providers.dart';
import '../../data/receipt_template.dart';

class ReceiptManagementPage extends ConsumerStatefulWidget {
  const ReceiptManagementPage({super.key});

  @override
  ConsumerState<ReceiptManagementPage> createState() =>
      _ReceiptManagementPageState();
}

class _ReceiptManagementPageState extends ConsumerState<ReceiptManagementPage> {
  final _storeNameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _headerController = TextEditingController();
  final _footerController = TextEditingController();
  final _noteController = TextEditingController();
  late final String _outletId;
  Timer? _clockTimer;
  DateTime _previewTime = DateTime.now();
  bool _loading = true;
  bool _saving = false;
  String? _warning;

  @override
  void initState() {
    super.initState();
    _outletId =
        ref.read(authControllerProvider).session?.outletId ??
        defaultReceiptOutletId;
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _previewTime = DateTime.now());
    });
    _loadTemplate();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _storeNameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _headerController.dispose();
    _footerController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  ReceiptTemplateRepository get _repository => ReceiptTemplateRepository(
    api: ref.read(apiClientProvider),
    database: ref.read(appDatabaseProvider),
  );

  Future<void> _loadTemplate() async {
    try {
      final result = await _repository.load(_outletId);
      if (!mounted) return;
      _applyTemplate(result.template);
      setState(() => _warning = result.warning);
    } on Exception catch (error) {
      if (mounted) _showMessage('Gagal memuat tampilan struk: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyTemplate(ReceiptTemplate template) {
    _storeNameController.text = template.storeName;
    _addressController.text = template.address;
    _phoneController.text = template.phone;
    _headerController.text = template.headerText;
    _footerController.text = template.footerText;
    _noteController.text = template.additionalNote;
  }

  ReceiptTemplate _readTemplate() => ReceiptTemplate(
    storeName: _storeNameController.text.trim(),
    address: _addressController.text.trim(),
    phone: _phoneController.text.trim(),
    headerText: _headerController.text.trim(),
    footerText: _footerController.text.trim(),
    additionalNote: _noteController.text.trim(),
  );

  void _onTemplateChanged(String _) {
    setState(() {});
  }

  Future<void> _save() async {
    if (_storeNameController.text.trim().isEmpty) {
      _showMessage('Nama toko wajib diisi.');
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await _repository.save(_outletId, _readTemplate());
      if (!mounted) return;
      _applyTemplate(saved);
      setState(() => _warning = null);
      _showMessage('Tampilan struk berhasil disimpan.');
    } on Exception catch (error) {
      if (mounted) _showMessage('Gagal menyimpan tampilan struk: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final template = _readTemplate();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_warning != null) ...[
          Material(
            color: Theme.of(context).colorScheme.errorContainer,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Tidak dapat memuat template dari server. Pratinjau menggunakan template terakhir/default. $_warning',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        _ReceiptTextField(
          controller: _storeNameController,
          label: 'Nama toko',
          maxLength: 100,
          onChanged: _onTemplateChanged,
        ),
        _ReceiptTextField(
          controller: _addressController,
          label: 'Alamat',
          maxLength: 255,
          onChanged: _onTemplateChanged,
        ),
        _ReceiptTextField(
          controller: _phoneController,
          label: 'Nomor telepon',
          maxLength: 32,
          keyboardType: TextInputType.phone,
          onChanged: _onTemplateChanged,
        ),
        _ReceiptTextField(
          controller: _headerController,
          label: 'Teks header',
          maxLength: 500,
          maxLines: 2,
          onChanged: _onTemplateChanged,
        ),
        _ReceiptTextField(
          controller: _footerController,
          label: 'Teks footer',
          maxLength: 500,
          maxLines: 2,
          onChanged: _onTemplateChanged,
        ),
        _ReceiptTextField(
          controller: _noteController,
          label: 'Catatan tambahan',
          maxLength: 500,
          maxLines: 3,
          onChanged: _onTemplateChanged,
        ),
        const SizedBox(height: 8),
        Text('Pratinjau struk', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        _ReceiptPreview(template: template, dateTime: _previewTime),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_outlined),
          label: Text(_saving ? 'Menyimpan...' : 'Simpan Tampilan Struk'),
        ),
      ],
    );
  }
}

class _ReceiptTextField extends StatelessWidget {
  const _ReceiptTextField({
    required this.controller,
    required this.label,
    required this.maxLength,
    required this.onChanged,
    this.maxLines = 1,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String label;
  final int maxLength;
  final ValueChanged<String> onChanged;
  final int maxLines;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      maxLength: maxLength,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        counterText: '',
      ),
      onChanged: onChanged,
    ),
  );
}

class _ReceiptPreview extends StatelessWidget {
  const _ReceiptPreview({required this.template, required this.dateTime});

  final ReceiptTemplate template;
  final DateTime dateTime;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 280,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.black12),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: DefaultTextStyle(
        style: const TextStyle(
          color: Colors.black87,
          fontFamily: 'monospace',
          fontSize: 12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              template.storeName.isEmpty ? 'Nama toko' : template.storeName,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            if (template.address.isNotEmpty)
              Text(template.address, textAlign: TextAlign.center),
            if (template.phone.isNotEmpty)
              Text(template.phone, textAlign: TextAlign.center),
            if (template.headerText.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(template.headerText, textAlign: TextAlign.center),
            ],
            const Divider(color: Colors.black54),
            const Text('Bukti Pesanan'),
            Text(DateFormat('dd/MM/yyyy HH:mm:ss').format(dateTime)),
            const Divider(color: Colors.black54),
            const Text('1x Contoh Menu'),
            const Text('TOTAL                    Rp 20.000'),
            if (template.additionalNote.isNotEmpty) ...[
              const Divider(color: Colors.black54),
              Text(template.additionalNote, textAlign: TextAlign.center),
            ],
            if (template.footerText.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(template.footerText, textAlign: TextAlign.center),
            ],
          ],
        ),
      ),
    ),
  );
}
