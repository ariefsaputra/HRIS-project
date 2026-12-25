import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_providers.dart';
import 'auth_state.dart';
import '../../tenant/providers/tenant_providers.dart';

final appInitializerProvider = FutureProvider<void>((ref) async {
  // Beri kesempatan Riverpod menyelesaikan proses build provider.
  await Future<void>.delayed(Duration.zero);

  // 1. Pulihkan sesi autentikasi.
  final authController = ref.read(authControllerProvider.notifier);
  await authController.restoreSession();

  final authState = ref.read(authControllerProvider);

  // Belum login atau terjadi kesalahan pemulihan sesi.
  if (authState.status != AuthStatus.authenticated) {
    return;
  }

  // 2. Muat daftar tenant.
  final tenantController = ref.read(tenantControllerProvider.notifier);

  // Kegagalan ditampilkan lewat status tenant. Melempar kesalahan di sini
  // membuat Riverpod mengulang diam-diam sambil menahan layar pembuka.
  await tenantController.loadTenants();
});
