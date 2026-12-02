import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session_controller.dart';
import 'dependencies.dart';

export 'dependencies.dart';

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

final outletsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final response = await ref.watch(apiClientProvider).getData('/outlets');
  return (response['items'] as List<dynamic>? ?? const [])
      .whereType<Map<String, dynamic>>()
      .toList();
});
