import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/login_request.dart';
import '../providers/auth_providers.dart';

class AuthTestScreen extends ConsumerWidget {
  const AuthTestScreen({super.key});

  Future<void> testLogin(WidgetRef ref) async {
    final repository = ref.read(authRepositoryProvider);

    try {
      final result = await repository.login(
        const LoginRequest(
          email: 'EMAIL_AKUN',
          password: 'PASSWORD_AKUN',
          deviceName: 'ORVANTA Android',
        ),
      );

      debugPrint('LOGIN RESPONSE: $result');
    } catch (e) {
      debugPrint('LOGIN ERROR: $e');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('ORVANTA API Test')),
      body: Center(
        child: ElevatedButton(
          onPressed: () => testLogin(ref),
          child: const Text('Test Login API'),
        ),
      ),
    );
  }
}
