import 'dart:convert';

import 'package:dio/dio.dart';

import 'api/api_client.dart';
import 'local/app_database.dart';

const defaultReceiptOutletId = '00000000-0000-0000-0000-000000000001';

class ReceiptTemplate {
  const ReceiptTemplate({
    this.storeName = 'JOU COFFEE',
    this.address = '',
    this.phone = '',
    this.headerText = '',
    this.footerText = '',
    this.additionalNote = '',
  });

  final String storeName;
  final String address;
  final String phone;
  final String headerText;
  final String footerText;
  final String additionalNote;

  factory ReceiptTemplate.fromJson(Map<String, dynamic> json) {
    String readText(String key, String fallback) {
      final value = json[key];
      if (value == null) return fallback;
      if (value is! String) {
        throw FormatException('Kolom template struk "$key" tidak valid.');
      }
      return value;
    }

    return ReceiptTemplate(
      storeName: readText('store_name', 'JOU COFFEE'),
      address: readText('address', ''),
      phone: readText('phone', ''),
      headerText: readText('header_text', ''),
      footerText: readText('footer_text', ''),
      additionalNote: readText('additional_note', ''),
    );
  }

  Map<String, Object?> toJson() => {
    'store_name': storeName,
    'address': address,
    'phone': phone,
    'header_text': headerText,
    'footer_text': footerText,
    'additional_note': additionalNote,
  };
}

class ReceiptTemplateLoad {
  const ReceiptTemplateLoad({
    required this.template,
    this.warning,
  });

  final ReceiptTemplate template;
  final String? warning;
}

class ReceiptTemplateRepository {
  const ReceiptTemplateRepository({required this.api, required this.database});

  final ApiClient api;
  final AppDatabase database;

  Future<ReceiptTemplateLoad> load(String outletId) async {
    try {
      final template = ReceiptTemplate.fromJson(
        await api.getData('/orders/receipt-template'),
      );
      await database.cacheReceiptTemplate(
        outletId,
        jsonEncode(template.toJson()),
      );
      return ReceiptTemplateLoad(template: template);
    } on DioException catch (error) {
      if (error.response != null) rethrow;
      final cached = await database.readCachedReceiptTemplate(outletId);
      if (cached != null) {
        return ReceiptTemplateLoad(
          template: ReceiptTemplate.fromJson(
            Map<String, dynamic>.from(jsonDecode(cached) as Map),
          ),
          warning: apiErrorMessage(error),
        );
      }
      return ReceiptTemplateLoad(
        template: const ReceiptTemplate(),
        warning: apiErrorMessage(error),
      );
    }
  }

  Future<ReceiptTemplate> save(
    String outletId,
    ReceiptTemplate template,
  ) async {
    final saved = ReceiptTemplate.fromJson(
      await api.putData('/orders/receipt-template', body: template.toJson()),
    );
    await database.cacheReceiptTemplate(outletId, jsonEncode(saved.toJson()));
    return saved;
  }
}
