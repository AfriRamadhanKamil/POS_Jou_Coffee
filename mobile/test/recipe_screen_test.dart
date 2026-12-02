import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/src/app/providers.dart';
import 'package:mobile/src/data/api/api_client.dart';
import 'package:mobile/src/features/recipes/recipe_screen.dart';

class _RecipeApiClient extends ApiClient {
  String? requestedPath;

  @override
  Future<Map<String, dynamic>> getData(
    String path, {
    Map<String, Object?>? query,
  }) async {
    requestedPath = path;
    return {
      'items': [
        {
          'id': 'recipe-1',
          'menu_name': 'Kopi Susu',
          'variant_name': 'Large',
          'temperature_type': 'ICED_ONLY',
          'items': [
            {'ingredient_name': 'Kopi', 'quantity': 18, 'unit_symbol': 'g'},
            {'ingredient_name': 'Susu', 'quantity': 120.5, 'unit_symbol': 'ml'},
          ],
        },
      ],
    };
  }
}

void main() {
  testWidgets('cashier recipe page lists all ingredients and quantities', (
    tester,
  ) async {
    final apiClient = _RecipeApiClient();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(apiClient)],
        child: const MaterialApp(home: RecipeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(apiClient.requestedPath, '/recipes/guide');
    expect(find.text('Kopi Susu'), findsOneWidget);
    await tester.tap(find.text('Kopi Susu'));
    await tester.pumpAndSettle();
    expect(find.text('Kopi'), findsOneWidget);
    expect(find.text('18 g'), findsOneWidget);
    expect(find.text('Susu'), findsOneWidget);
    expect(find.text('120.5 ml'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
