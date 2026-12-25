import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/approval_request_list.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/admin_leave_repository.dart';
import '../../../core/widgets/page_parts.dart';
import '../../../core/widgets/reveal.dart';

class AdminLeaveScreen extends StatelessWidget {
  final TenantModel tenant;
  final Widget? bottomNavigationBar;
  final PreferredSizeWidget? appBar;
  final AdminLeaveRepository repository;

  const AdminLeaveScreen({
    super.key,
    required this.tenant,
    this.bottomNavigationBar,
    this.appBar,
    required this.repository,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar ?? AppBar(title: const Text('Cuti')),
      bottomNavigationBar: bottomNavigationBar,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: revealAll([
                const PageIntro(
                  title: 'Pengajuan cuti',
                  description:
                      'Pantau pengajuan cuti karyawan perusahaan Anda.',
                ),
                const SizedBox(height: 22),
                CompanyBanner(tenant.name),
                const SizedBox(height: 28),
                ApprovalRequestList(
                  tenantId: tenant.id,
                  noun: 'cuti',
                  isOwner: tenant.isOwner,
                  repository: repository,
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
