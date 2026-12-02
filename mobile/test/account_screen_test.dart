import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/src/app/providers.dart';
import 'package:mobile/src/app/session_controller.dart';
import 'package:mobile/src/data/api/api_client.dart';
import 'package:mobile/src/features/home/account_screen.dart';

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

class _AccountApiClient extends ApiClient {
  final postCalls = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> getData(
    String path, {
    Map<String, Object?>? query,
  }) async => {};

  @override
  Future<Map<String, dynamic>> postData(
    String path, {
    Map<String, Object?>? body,
  }) async {
    postCalls.add({'path': path, 'body': body});
    return {};
  }
}

void main() {
  testWidgets('account page opens and submits the shift form', (tester) async {
    tester.view.physicalSize = const Size(393, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final apiClient = _AccountApiClient();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_AdminAuthController.new),
          apiClientProvider.overrideWithValue(apiClient),
        ],
        child: const MaterialApp(home: AccountScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Buka shift'));
    await tester.pumpAndSettle();
    expect(find.text('Modal awal shift'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '100000');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(apiClient.postCalls, hasLength(1));
    expect(apiClient.postCalls.single['path'], '/shifts/open');
    final body = apiClient.postCalls.single['body'] as Map<String, Object?>;
    expect(body['starting_cash'], 100000);
    expect(body['idempotency_key'], isA<String>());
    expect(tester.takeException(), isNull);
  });
}
