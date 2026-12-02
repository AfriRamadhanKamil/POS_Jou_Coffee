import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../app/providers.dart';
import '../../data/api/api_client.dart';

final accountDataProvider = FutureProvider<AccountData>((ref) async {
  final api = ref.watch(apiClientProvider);
  final shift = await api.getData('/shifts/current');
  return AccountData(shift: shift.isEmpty ? null : shift);
});

class AccountData {
  const AccountData({required this.shift});

  final Map<String, dynamic>? shift;
}

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).session;
    if (session == null) {
      return const Center(child: Text('Sesi akun tidak tersedia.'));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Akun', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        _ProfileCard(name: session.name, role: session.role),
        const SizedBox(height: 12),
        ref
            .watch(accountDataProvider)
            .when(
              data: (data) => ShiftCard(
                shift: data.shift,
                onChanged: () => ref.invalidate(accountDataProvider),
              ),
              loading: () => const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
              error: (error, stackTrace) => Card(
                child: ListTile(
                  leading: const Icon(Icons.cloud_off_outlined),
                  title: const Text('Data shift belum dapat dimuat.'),
                  subtitle: Text(apiErrorMessage(error)),
                  trailing: IconButton(
                    tooltip: 'Coba lagi',
                    onPressed: () => ref.invalidate(accountDataProvider),
                    icon: const Icon(Icons.refresh),
                  ),
                ),
              ),
            ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.devices_outlined),
                title: const Text('Perangkat ini'),
                subtitle: Text(
                  '${session.isOffline ? 'Offline' : 'Online'} · ${session.deviceId}',
                ),
                trailing: Icon(
                  session.isOffline
                      ? Icons.cloud_off_outlined
                      : Icons.cloud_done_outlined,
                  color: session.isOffline
                      ? Theme.of(context).colorScheme.onSurfaceVariant
                      : const Color(0xff2e7d32),
                ),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('Versi aplikasi'),
                trailing: Text('2.1'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () async {
            final confirmed = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Keluar dari akun?'),
                content: const Text(
                  'Pesanan offline yang belum tersinkron tetap disimpan di perangkat.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Batal'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Keluar'),
                  ),
                ],
              ),
            );
            if (confirmed == true) {
              await ref.read(authControllerProvider.notifier).logout();
            }
          },
          icon: const Icon(Icons.logout),
          label: const Text('Keluar'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
            side: BorderSide(color: Theme.of(context).colorScheme.error),
            minimumSize: const Size.fromHeight(56),
          ),
        ),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.name, required this.role});

  final String name;
  final String role;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            child: Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Chip(
                  label: Text(_roleLabel(role)),
                  visualDensity: VisualDensity.compact,
                  side: BorderSide.none,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

String _roleLabel(String role) => switch (role) {
  'kasir' => 'Kasir',
  'admin' => 'Admin/Owner',
  'super_admin' => 'Super Admin',
  _ => role,
};

class ShiftCard extends ConsumerWidget {
  const ShiftCard({required this.shift, required this.onChanged, super.key});

  final Map<String, dynamic>? shift;
  final VoidCallback onChanged;

  Future<void> _openShift(BuildContext context, WidgetRef ref) async {
    final amount = await _askAmount(context, 'Modal awal shift');
    if (amount == null) return;
    try {
      await ref
          .read(apiClientProvider)
          .postData(
            '/shifts/open',
            body: {
              'starting_cash': amount,
              'idempotency_key': const Uuid().v4(),
            },
          );
      onChanged();
    } on Exception catch (error) {
      if (context.mounted) _showError(context, apiErrorMessage(error));
    }
  }

  Future<void> _closeShift(BuildContext context, WidgetRef ref) async {
    final id = shift?['id'];
    if (id is! String) return;
    final amount = await _askAmount(context, 'Uang kas saat tutup shift');
    if (amount == null) return;
    try {
      final result = await ref
          .read(apiClientProvider)
          .postData(
            '/shifts/$id/close',
            body: {
              'ending_cash_actual': amount,
              'idempotency_key': const Uuid().v4(),
            },
          );
      onChanged();
      if (context.mounted) {
        showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Shift ditutup'),
            content: Text(
              'Kas sistem ${_rupiah((result['ending_cash_expected'] as num?)?.toDouble() ?? 0)}\n'
              'Selisih ${_rupiah((result['cash_difference'] as num?)?.toDouble() ?? 0)}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Tutup'),
              ),
            ],
          ),
        );
      }
    } on Exception catch (error) {
      if (context.mounted) _showError(context, apiErrorMessage(error));
    }
  }

  Future<double?> _askAmount(BuildContext context, String title) async {
    return showDialog<double>(
      context: context,
      builder: (context) => _ShiftAmountDialog(title: title),
    );
  }

  Future<void> _recordMovement(BuildContext context, WidgetRef ref) async {
    final currentShiftId = shift?['id'];
    if (currentShiftId is! String) return;
    final movement = await showDialog<_CashMovement>(
      context: context,
      builder: (context) => const _CashMovementDialog(),
    );
    if (movement == null) return;
    try {
      await ref
          .read(apiClientProvider)
          .postData(
            '/cash-movements',
            body: {
              'shift_id': currentShiftId,
              'type': movement.type,
              'amount': movement.amount,
              'notes': movement.notes,
              'idempotency_key': const Uuid().v4(),
            },
          );
      onChanged();
    } on Exception catch (error) {
      if (context.mounted) _showError(context, apiErrorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opened = shift != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.point_of_sale_outlined),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    opened ? 'Shift sedang berjalan' : 'Belum ada shift aktif',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Chip(
                  label: Text(opened ? 'OPEN' : 'CLOSED'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            if (opened) ...[
              const SizedBox(height: 8),
              _ValueRow(
                label: 'Kas yang diharapkan',
                value: _rupiah(
                  (shift!['expected_cash_drawer'] as num?)?.toDouble() ?? 0,
                ),
              ),
              _ValueRow(
                label: 'Modal awal',
                value: _rupiah(
                  (shift!['starting_cash'] as num?)?.toDouble() ?? 0,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!opened)
                  FilledButton.icon(
                    onPressed: () => _openShift(context, ref),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Buka shift'),
                  ),
                if (opened) ...[
                  OutlinedButton.icon(
                    onPressed: () => _recordMovement(context, ref),
                    icon: const Icon(Icons.swap_vert),
                    label: const Text('Kas masuk/keluar'),
                  ),
                  FilledButton.icon(
                    onPressed: () => _closeShift(context, ref),
                    icon: const Icon(Icons.stop),
                    label: const Text('Tutup shift'),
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

class _ShiftAmountDialog extends StatefulWidget {
  const _ShiftAmountDialog({required this.title});

  final String title;

  @override
  State<_ShiftAmountDialog> createState() => _ShiftAmountDialogState();
}

class _ShiftAmountDialogState extends State<_ShiftAmountDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(
        labelText: 'Nominal',
        prefixText: 'Rp ',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          final amount =
              double.tryParse(_controller.text.replaceAll('.', '')) ?? 0;
          if (amount > 0) Navigator.pop(context, amount);
        },
        child: const Text('Simpan'),
      ),
    ],
  );
}

class _CashMovement {
  const _CashMovement(this.type, this.amount, this.notes);

  final String type;
  final double amount;
  final String notes;
}

class _CashMovementDialog extends StatefulWidget {
  const _CashMovementDialog();

  @override
  State<_CashMovementDialog> createState() => _CashMovementDialogState();
}

class _CashMovementDialogState extends State<_CashMovementDialog> {
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  String _type = 'CASH_IN';

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Kas masuk / keluar'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _type,
          items: const [
            DropdownMenuItem(value: 'CASH_IN', child: Text('Kas masuk')),
            DropdownMenuItem(value: 'CASH_OUT', child: Text('Kas keluar')),
          ],
          onChanged: (value) => setState(() => _type = value ?? 'CASH_IN'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amount,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Nominal',
            prefixText: 'Rp ',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notes,
          decoration: const InputDecoration(labelText: 'Catatan'),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          final amount = double.tryParse(_amount.text.replaceAll('.', '')) ?? 0;
          if (amount > 0) {
            Navigator.pop(
              context,
              _CashMovement(_type, amount, _notes.text.trim()),
            );
          }
        },
        child: const Text('Simpan'),
      ),
    ],
  );
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );
}

void _showError(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

String _rupiah(num amount) => NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
).format(amount);
