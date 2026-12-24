import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tenant_controller.dart';
import 'tenant_state.dart';

final tenantControllerProvider =
    NotifierProvider<TenantController, TenantState>(TenantController.new);
