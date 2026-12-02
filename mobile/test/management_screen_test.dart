import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:mobile/src/app/providers.dart';
import 'package:mobile/src/app/session_controller.dart';
import 'package:mobile/src/data/api/api_client.dart';
import 'package:mobile/src/data/local/app_database.dart';
import 'package:mobile/src/features/management/management_screen.dart';

class _AdminAuthController extends AuthController {
  @override
  AuthState build() => AuthState(
    ready: true,
    session: const AppSession(
      accessToken: '',
      refreshToken: '',
      userId: 'admin-1',
      username: 'admin',
      name: 'Admin',
      role: 'super_admin',
      deviceId: '',
    ),
  );
}

class _ManagementApiClient extends ApiClient {
  final getCalls = <String>[];
  final postCalls = <Map<String, dynamic>>[];
  final putCalls = <Map<String, dynamic>>[];
  final patchCalls = <Map<String, dynamic>>[];
  final deleteCalls = <String>[];
  final channels = <Map<String, dynamic>>[
    {
      'id': 'channel-1',
      'name': 'GoFood',
      'code': 'GOFOOD',
      'commission_percent': 20,
      'delivery_url': null,
      'is_active': true,
    },
  ];
  final outlets = <Map<String, dynamic>>[
    {
      'id': 'outlet-1',
      'name': 'Outlet Utama',
      'is_active': true,
      'is_default': true,
    },
  ];
  final receiptTemplate = <String, dynamic>{
    'store_name': 'JOU COFFEE',
    'address': '',
    'phone': '',
    'header_text': '',
    'footer_text': '',
    'additional_note': '',
  };

  @override
  Future<Map<String, dynamic>> getData(
    String path, {
    Map<String, Object?>? query,
  }) async {
    getCalls.add(path);
    switch (path) {
      case '/menus':
        return {
          'items': [
            {
              'id': 'menu-1',
              'menu_code': 'JOU-01',
              'name': 'PRACANDA',
              'category_name': 'Coffee',
              'temperature_type': 'ICED_ONLY',
              'base_price': 20000,
              'hpp_hot': 0,
              'hpp_iced': 5000,
            },
          ],
        };
      case '/users':
        return {
          'items': [
            {
              'id': 'user-1',
              'name': 'Super Admin Jou Coffee',
              'username': 'superadmin',
              'role': 'super_admin',
              'is_active': true,
            },
          ],
        };
      case '/ingredient-packages':
        return {
          'items': [
            {
              'id': 'package-1',
              'ingredient_id': 'ingredient-1',
              'ingredient_name': 'Susu',
              'package_name': 'Kemasan 1L',
              'unit_price': 20,
              'unit_symbol': 'ml',
              'package_price': 20000,
              'package_size': 1000,
              'pushed_to_stock': true,
            },
          ],
        };
      case '/units':
        return {
          'items': [
            {'id': 'unit-g', 'name': 'Gram', 'symbol': 'g'},
            {'id': 'unit-ml', 'name': 'Mililiter', 'symbol': 'ml'},
          ],
        };
      case '/ingredients':
        return {
          'items': [
            {
              'id': 'ingredient-1',
              'name': 'Susu',
              'unit_id': 'unit-g',
              'min_stock': 5,
              'last_purchase_price': 20,
            },
            {
              'id': 'ingredient-2',
              'name': 'Gula',
              'unit_id': 'unit-g',
              'min_stock': 5,
              'last_purchase_price': 10,
            },
            {
              'id': 'ingredient-deleted',
              'name': 'Bahan Terhapus',
              'unit_id': 'unit-g',
              'min_stock': 0,
              'last_purchase_price': 0,
              'is_active': false,
            },
          ],
        };
      case '/recipes':
        return {
          'items': [
            {
              'id': 'recipe-1',
              'menu_id': 'menu-1',
              'menu_name': 'PRACANDA',
              'variant_id': null,
              'temperature_type': 'UMUM',
              'items': [
                {
                  'ingredient_id': 'ingredient-1',
                  'ingredient_name': 'Susu',
                  'quantity': 15,
                  'unit_symbol': 'g',
                },
                {
                  'ingredient_id': 'ingredient-2',
                  'ingredient_name': 'Gula',
                  'quantity': 2.5,
                  'unit_symbol': 'g',
                },
              ],
            },
          ],
        };
      case '/inventory/stock-balances':
        if (deleteCalls.contains('/inventory/stock-balances/ingredient-1')) {
          return {
            'items': [
              {
                'ingredient_id': 'ingredient-2',
                'ingredient_name': 'Gula',
                'unit': 'g',
                'current_stock': 8,
                'min_stock': 2,
                'is_low_stock': false,
              },
            ],
          };
        }
        return {
          'items': [
            {
              'ingredient_id': 'ingredient-1',
              'ingredient_name': 'Kopi',
              'unit': 'g',
              'last_purchase_price': 20,
              'current_stock': 20,
              'min_stock': 5,
              'is_low_stock': false,
            },
            {
              'ingredient_id': 'ingredient-2',
              'ingredient_name': 'Gula',
              'unit': 'g',
              'last_purchase_price': 0,
              'current_stock': 8,
              'min_stock': 2,
              'is_low_stock': false,
            },
          ],
        };
      case '/roles':
      case '/categories':
        return {'items': []};
      case '/channels':
        return {'items': channels};
      case '/outlets':
        return {'items': outlets};
      case '/tables':
        return {'items': []};
      case '/pricing-setting':
        return {
          'auto_price_enabled': false,
          'markup_percent': 50,
          'rounding': 'OTOMATIS',
        };
      case '/orders/receipt-template':
        return receiptTemplate;
      default:
        return {};
    }
  }

  @override
  Future<Map<String, dynamic>> postData(
    String path, {
    Map<String, Object?>? body,
  }) async {
    postCalls.add({'path': path, 'body': body});
    return switch (path) {
      '/categories' => {'id': 'category-new', 'name': body?['name']},
      '/outlets' => _createOutlet(body),
      '/ingredients' => {'id': 'ingredient-new', 'name': 'Kopi'},
      '/units' => {'id': 'unit-new'},
      _ => {'id': 'created-id'},
    };
  }

  Map<String, dynamic> _createOutlet(Map<String, Object?>? body) {
    final outlet = {
      'id': 'outlet-new',
      'name': body?['name'],
      'is_active': true,
      'is_default': false,
    };
    outlets.add(outlet);
    return outlet;
  }

  @override
  Future<Map<String, dynamic>> putData(
    String path, {
    Map<String, Object?>? body,
  }) async {
    putCalls.add({'path': path, 'body': body});
    if (path == '/orders/receipt-template') {
      receiptTemplate.addAll(body ?? const {});
      return receiptTemplate;
    }
    return {'success': true};
  }

  @override
  Future<Map<String, dynamic>> patchData(
    String path, {
    Map<String, Object?>? body,
  }) async {
    patchCalls.add({'path': path, 'body': body});
    return {'success': true};
  }

  @override
  Future<Map<String, dynamic>> deleteData(String path) async {
    deleteCalls.add(path);
    return {'success': true};
  }
}

void main() {
  Future<_ManagementApiClient> openFeature(
    WidgetTester tester,
    String feature, {
    bool liveClock = false,
  }) async {
    tester.view.physicalSize = const Size(393, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final apiClient = _ManagementApiClient();
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_AdminAuthController.new),
          apiClientProvider.overrideWithValue(apiClient),
          appDatabaseProvider.overrideWithValue(database),
        ],
        child: const MaterialApp(home: ManagementScreen()),
      ),
    );
    await tester.pumpAndSettle();
    for (
      var attempt = 0;
      attempt < 5 && find.text(feature).evaluate().isEmpty;
      attempt++
    ) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -500));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(feature));
    if (liveClock) {
      await tester.pump(const Duration(milliseconds: 400));
    } else {
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
    return apiClient;
  }

  testWidgets('menu management actions fit on a phone screen', (tester) async {
    await openFeature(tester, 'Manajemen Menu');

    expect(
      tester.getTopLeft(find.text('Total Menu')).dy,
      closeTo(tester.getTopLeft(find.text('Setting Aktif')).dy, 0.1),
    );
    expect(
      tester.getTopLeft(find.text('Total Menu')).dx,
      lessThan(tester.getTopLeft(find.text('Setting Aktif')).dx),
    );
    expect(
      tester.getTopLeft(find.text('Dengan HPP Valid')).dx,
      closeTo(tester.getTopLeft(find.text('Total Menu')).dx, 0.1),
    );
    expect(
      tester.getTopLeft(find.text('Dengan HPP Valid')).dy,
      greaterThan(tester.getTopLeft(find.text('Setting Aktif')).dy),
    );
    expect(find.text('PRACANDA'), findsOneWidget);
    expect(find.text('HPP: Rp 5,000'), findsOneWidget);
    expect(find.text('Margin: Rp 15,000 (75%)'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('PRACANDA')).dx,
      closeTo(tester.getTopLeft(find.text('Menu / Kategori')).dx, 0.1),
    );
    expect(
      tester.getTopRight(find.text('Rp 20,000').first).dx,
      closeTo(tester.getTopRight(find.text('Harga & HPP')).dx, 0.1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('receipt management saves the editable receipt fields', (
    tester,
  ) async {
    final apiClient = await openFeature(
      tester,
      'Manajemen Cetak Struk',
      liveClock: true,
    );
    expect(apiClient.getCalls, contains('/orders/receipt-template'));
    expect(find.text('Manajemen Cetak Struk'), findsOneWidget);
    for (
      var attempt = 0;
      attempt < 10 && find.text('Pratinjau struk').evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 500));
    }

    expect(find.text('Pratinjau struk'), findsOneWidget);
    final receiptTimeFinder = find.textContaining(
      RegExp(r'\d{2}/\d{2}/\d{4} \d{2}:\d{2}:\d{2}'),
    );
    expect(receiptTimeFinder, findsOneWidget);
    final firstReceiptTime = tester.widget<Text>(receiptTimeFinder).data;
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester.widget<Text>(receiptTimeFinder).data,
      isNot(firstReceiptTime),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Nama toko'),
      'Jou Coffee Cabang',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Alamat'),
      'Jl. Contoh No. 1',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Teks footer'),
      'Terima kasih',
    );
    await tester.ensureVisible(find.text('Simpan Tampilan Struk'));
    await tester.tap(find.text('Simpan Tampilan Struk'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final save = apiClient.putCalls.singleWhere(
      (call) => call['path'] == '/orders/receipt-template',
    );
    final body = save['body'] as Map<String, Object?>;
    expect(body['store_name'], 'Jou Coffee Cabang');
    expect(body['address'], 'Jl. Contoh No. 1');
    expect(body['footer_text'], 'Terima kasih');
    expect(tester.takeException(), isNull);
  });

  testWidgets('pricing settings open with automatic rounding default', (
    tester,
  ) async {
    final apiClient = await openFeature(tester, 'Manajemen Menu');

    await tester.tap(find.text('Setting Harga Jual'));
    await tester.pumpAndSettle();

    expect(find.text('Otomatis (ratusan)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Simpan Setingan'));
    await tester.pumpAndSettle();
    final body = apiClient.putCalls.single['body'] as Map<String, Object?>;
    expect(body['rounding'], 'OTOMATIS');
  });

  testWidgets('adding a category from the menu form saves and selects it', (
    tester,
  ) async {
    final apiClient = await openFeature(tester, 'Manajemen Menu');

    await tester.tap(find.text('Tambah Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah Kategori'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Menu Spesial');
    await tester.tap(find.text('Simpan').last);
    await tester.pumpAndSettle();

    expect(find.text('Menu Spesial'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'M-NEW');
    await tester.enterText(find.byType(TextField).at(1), 'Kopi Spesial');
    await tester.enterText(find.byType(TextField).at(2), '25000');
    await tester.tap(find.text('Simpan').last);
    await tester.pumpAndSettle();

    expect(apiClient.postCalls.map((call) => call['path']), [
      '/categories',
      '/menus',
    ]);
    final menuBody = apiClient.postCalls.last['body'] as Map<String, Object?>;
    expect(menuBody['category_id'], 'category-new');
    expect(tester.takeException(), isNull);
  });

  testWidgets('ingredient columns align with their headers', (tester) async {
    await openFeature(tester, 'Manajemen Bahan Baku');

    expect(
      tester.getTopLeft(find.text('Total Jenis')).dy,
      closeTo(tester.getTopLeft(find.text('Total Nilai Kemasan')).dy, 3),
    );
    expect(
      tester.getTopLeft(find.text('Total Jenis')).dx,
      lessThan(tester.getTopLeft(find.text('Total Nilai Kemasan')).dx),
    );
    expect(
      tester.getTopLeft(find.text('Sudah DiPush')).dx,
      closeTo(tester.getTopLeft(find.text('Total Jenis')).dx, 3),
    );
    expect(
      tester.getTopLeft(find.text('Sudah DiPush')).dy,
      greaterThan(tester.getTopLeft(find.text('Total Nilai Kemasan')).dy),
    );
    expect(
      tester.getTopLeft(find.byType(OutlinedButton)).dy,
      closeTo(tester.getTopLeft(find.byType(FilledButton)).dy, 0.1),
    );
    expect(find.text('Susu'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Susu')).dx,
      closeTo(tester.getTopLeft(find.text('Bahan / Kemasan')).dx, 0.1),
    );
    expect(
      tester.getTopRight(find.text('Rp 20,000').last).dx,
      closeTo(tester.getTopRight(find.text('Harga & Isi')).dx, 0.1),
    );
    expect(find.text('Pushed'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ingredient edit updates the master ingredient', (tester) async {
    final apiClient = await openFeature(tester, 'Manajemen Bahan Baku');

    await tester.tap(find.byTooltip('Aksi Bahan Baku').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit Bahan Baku').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Susu UHT');
    await tester.enterText(find.byType(TextField).at(2), '10');
    await tester.enterText(find.byType(TextField).last, '25');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(apiClient.patchCalls.single['path'], '/ingredients/ingredient-1');
    expect(apiClient.patchCalls.single['body'], {
      'name': 'Susu UHT',
      'min_stock': 10.0,
      'last_purchase_price': 25.0,
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('ingredient delete calls the master delete endpoint', (
    tester,
  ) async {
    final apiClient = await openFeature(tester, 'Manajemen Bahan Baku');

    await tester.tap(find.byTooltip('Aksi Bahan Baku').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus Bahan Baku').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus').last);
    await tester.pumpAndSettle();

    expect(apiClient.deleteCalls, ['/ingredients/ingredient-1']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adding an ingredient links it to its package', (tester) async {
    final apiClient = await openFeature(tester, 'Manajemen Bahan Baku');

    await tester.tap(find.text('Tambah Bahan'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Kopi');
    await tester.enterText(fields.at(1), 'Sachet 1kg');
    await tester.enterText(fields.at(2), '1000');
    await tester.enterText(fields.at(3), '50000');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(apiClient.postCalls.map((call) => call['path']), [
      '/ingredients',
      '/ingredient-packages',
    ]);
    final packageBody =
        apiClient.postCalls.last['body'] as Map<String, Object?>;
    expect(packageBody['ingredient_id'], 'ingredient-new');
    expect(packageBody['unit_symbol'], 'g');
    expect(packageBody['package_size'], 1000);
    expect(tester.takeException(), isNull);
  });

  testWidgets('recipe edit saves its ingredient list', (tester) async {
    final apiClient = await openFeature(tester, 'Manajemen Resep');

    await tester.tap(find.byTooltip('Aksi Resep'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit Resep').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '20');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    final call = apiClient.postCalls.single;
    expect(call['path'], '/recipes');
    final body = call['body'] as Map<String, Object?>;
    expect(body['menu_id'], 'menu-1');
    expect(body['items'], [
      {'ingredient_id': 'ingredient-1', 'quantity': 15.0},
      {'ingredient_id': 'ingredient-2', 'quantity': 20.0},
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('recipe form fits on phone and hides inactive ingredients', (
    tester,
  ) async {
    await openFeature(tester, 'Manajemen Resep');

    await tester.tap(find.text('Tambah Resep').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    expect(find.text('Bahan Terhapus'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('recipe details show every ingredient and quantity', (
    tester,
  ) async {
    await openFeature(tester, 'Manajemen Resep');

    await tester.tap(find.byTooltip('Aksi Resep'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat Bahan Resep').last);
    await tester.pumpAndSettle();

    expect(find.text('Bahan Resep · PRACANDA'), findsOneWidget);
    expect(find.text('Susu'), findsOneWidget);
    expect(find.text('15 g'), findsOneWidget);
    expect(find.text('Gula'), findsOneWidget);
    expect(find.text('2.5 g'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('recipe delete calls the recipe delete endpoint', (tester) async {
    final apiClient = await openFeature(tester, 'Manajemen Resep');

    await tester.tap(find.byTooltip('Aksi Resep'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus Resep').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus').last);
    await tester.pumpAndSettle();

    expect(apiClient.deleteCalls, ['/recipes/recipe-1']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adding stock uses the selected backend ingredient', (
    tester,
  ) async {
    final apiClient = await openFeature(tester, 'Manajemen Stok');

    expect(find.text('Kopi'), findsOneWidget);
    await tester.tap(find.text('Tambah Stok'));
    await tester.pumpAndSettle();
    expect(find.text('Harga Kemasan (Rp)'), findsNothing);
    expect(find.text('Nama Kemasan'), findsNothing);
    final fields = find.byType(TextField);
    expect(fields, findsOneWidget);
    expect(
      find.text('Harga satuan mengikuti harga terakhir: Rp 20 / g'),
      findsOneWidget,
    );
    await tester.enterText(fields.first, '1000');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    final stockCall = apiClient.postCalls.single;
    expect(stockCall['path'], '/stock/add');
    final body = stockCall['body'] as Map<String, Object?>;
    expect(body['ingredient_id'], 'ingredient-1');
    expect(body['package_size'], 1000);
    expect(body.containsKey('package_name'), isFalse);
    expect(body.containsKey('package_price'), isFalse);
    expect(body['idempotency_key'], isA<String>());
    expect(tester.takeException(), isNull);
  });

  testWidgets('stock delete removes only the selected balance row', (
    tester,
  ) async {
    final apiClient = await openFeature(tester, 'Manajemen Stok');

    await tester.tap(find.byTooltip('Hapus Stok').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus').last);
    await tester.pumpAndSettle();

    expect(apiClient.deleteCalls, ['/inventory/stock-balances/ingredient-1']);
    expect(find.text('Kopi'), findsNothing);
    expect(find.text('Gula'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reset stock sends the admin pin and idempotency key', (
    tester,
  ) async {
    final apiClient = await openFeature(tester, 'Manajemen Stok');

    await tester.tap(find.text('Reset Stok'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    final resetCall = apiClient.postCalls.single;
    expect(resetCall['path'], '/stock/reset');
    final body = resetCall['body'] as Map<String, Object?>;
    expect(body['admin_pin'], '123456');
    expect(body['idempotency_key'], isA<String>());
    expect(tester.takeException(), isNull);
  });

  testWidgets('account management actions fit on a phone screen', (
    tester,
  ) async {
    await openFeature(tester, 'Manajemen Akun');

    expect(find.text('Super Admin Jou Coffee'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('channel table includes an edit action', (tester) async {
    final apiClient = await openFeature(tester, 'Manajemen Channel');

    expect(find.text('GoFood'), findsOneWidget);
    await tester.tap(find.byTooltip('Aksi Channel').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit Channel'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'GoFood Express');
    await tester.enterText(find.byType(TextField).at(1), 'GOFOOD_EXPRESS');
    await tester.enterText(find.byType(TextField).last, '15');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(apiClient.patchCalls.single['path'], '/channels/channel-1');
    expect(apiClient.patchCalls.single['body'], {
      'name': 'GoFood Express',
      'code': 'GOFOOD_EXPRESS',
      'commission_percent': 15.0,
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('outlet creation refreshes the outlet list', (tester) async {
    final apiClient = await openFeature(tester, 'Manajemen Outlet');

    await tester.tap(find.text('Tambah Outlet'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Outlet Cabang');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(apiClient.postCalls.single['path'], '/outlets');
    expect(find.text('Outlet Cabang'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('QR management creates a menu link without table input', (
    tester,
  ) async {
    final apiClient = await openFeature(tester, 'Manajemen QR');

    await tester.tap(find.text('Tambah QR Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(apiClient.postCalls.single['path'], '/tables');
    expect(apiClient.postCalls.single['body'], {'name': 'QR Menu 1'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('QR management saves delivery links on the selected channel', (
    tester,
  ) async {
    final apiClient = await openFeature(tester, 'Manajemen QR');

    await tester.tap(find.text('Atur'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'https://gofood.co.id');
    await tester.tap(find.text('Simpan').last);
    await tester.pumpAndSettle();

    expect(apiClient.patchCalls.single['path'], '/channels/channel-1');
    expect(apiClient.patchCalls.single['body'], {
      'delivery_url': 'https://gofood.co.id',
    });
    expect(tester.takeException(), isNull);
  });
}
