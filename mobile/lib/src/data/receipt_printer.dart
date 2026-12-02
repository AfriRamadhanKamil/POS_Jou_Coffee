import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import 'pos_repository.dart';
import 'receipt_template.dart';

class ReceiptPrinter {
  Future<bool> printOrder(
    BuildContext context, {
    required String orderNumber,
    required List<CartLine> items,
    required double total,
    required ReceiptTemplate template,
    String? customerName,
    String? customerPhone,
    String? tableNumber,
    String? orderType,
    String? paymentMethod,
    double discount = 0,
  }) async {
    if (!await PrintBluetoothThermal.isPermissionBluetoothGranted) {
      throw Exception('Izin Bluetooth belum diberikan pada perangkat.');
    }
    final printers = await PrintBluetoothThermal.pairedBluetooths;
    if (printers.isEmpty) {
      throw Exception(
        'Tidak ada printer Bluetooth yang terhubung ke perangkat.',
      );
    }
    if (!context.mounted) return false;
    final selected = await showDialog<BluetoothInfo>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Pilih printer'),
        children: [
          for (final printer in printers)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, printer),
              child: Text(printer.name),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
    if (selected == null) return false;

    final connected = await PrintBluetoothThermal.connect(
      macPrinterAddress: selected.macAdress,
    );
    if (!connected) {
      throw Exception('Tidak dapat terhubung ke printer ${selected.name}.');
    }
    try {
      final profile = await CapabilityProfile.load();
      final generator = Generator(PaperSize.mm58, profile);
      final bytes = <int>[
        ...generator.text(
          template.storeName,
          styles: const PosStyles(
            align: PosAlign.center,
            bold: true,
            height: PosTextSize.size2,
            width: PosTextSize.size2,
          ),
        ),
        if (template.address.isNotEmpty)
          ...generator.text(
            template.address,
            styles: const PosStyles(align: PosAlign.center),
          ),
        if (template.phone.isNotEmpty)
          ...generator.text(
            template.phone,
            styles: const PosStyles(align: PosAlign.center),
          ),
        if (template.headerText.isNotEmpty)
          ...generator.text(
            template.headerText,
            styles: const PosStyles(align: PosAlign.center),
          ),
        ...generator.text(
          'Bukti Pesanan',
          styles: const PosStyles(align: PosAlign.center),
        ),
        ...generator.hr(),
        ...generator.text('No: $orderNumber'),
        if (customerName != null && customerName.isNotEmpty)
          ...generator.text('Pelanggan: $customerName'),
        if (customerPhone != null && customerPhone.isNotEmpty)
          ...generator.text('HP: $customerPhone'),
        if (tableNumber != null && tableNumber.isNotEmpty)
          ...generator.text('Meja: $tableNumber'),
        if (orderType != null) ...generator.text('Tipe: $orderType'),
        if (paymentMethod != null) ...generator.text('Metode: $paymentMethod'),
        ...generator.text(
          DateFormat('dd/MM/yyyy HH:mm:ss').format(DateTime.now()),
        ),
        ...generator.hr(),
        for (final item in items) ...[
          ...generator.text(
            '${item.quantity}x ${item.menu.name} [${item.temperatureType == 'HOT' ? 'Hot' : 'Iced'}]'
            '${item.variant == null ? '' : ' (${item.variant!.name})'}',
          ),
          for (final modifier in item.modifiers)
            ...generator.text('   + ${modifier.name}'),
          ...generator.text(_rupiah(item.unitPrice * item.quantity)),
        ],
        ...generator.hr(),
        if (discount > 0) ...generator.text('DISKON  -${_rupiah(discount)}'),
        ...generator.text(
          'TOTAL  ${_rupiah(total)}',
          styles: const PosStyles(bold: true, height: PosTextSize.size2),
        ),
        if (template.additionalNote.isNotEmpty) ...[
          ...generator.hr(),
          ...generator.text(
            template.additionalNote,
            styles: const PosStyles(align: PosAlign.center),
          ),
        ],
        if (template.footerText.isNotEmpty) ...[
          ...generator.text(
            template.footerText,
            styles: const PosStyles(align: PosAlign.center),
          ),
        ],
        ...generator.feed(3),
        ...generator.cut(),
      ];
      final printed = await PrintBluetoothThermal.writeBytes(bytes);
      if (!printed) throw Exception('Printer gagal mencetak struk.');
      return true;
    } finally {
      await PrintBluetoothThermal.disconnect;
    }
  }
}

String _rupiah(num amount) => 'Rp ${amount.toStringAsFixed(0)}';
