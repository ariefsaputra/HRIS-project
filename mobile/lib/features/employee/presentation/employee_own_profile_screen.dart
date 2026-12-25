import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../../auth/models/user_model.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/employee_own_files_repository.dart';

/// Data kepegawaian milik karyawan yang sedang masuk.
class EmployeeOwnProfileScreen extends StatefulWidget {
  final UserModel user;
  final TenantModel tenant;
  final EmployeeOwnFilesRepository repository;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;

  const EmployeeOwnProfileScreen({
    super.key,
    required this.user,
    required this.tenant,
    required this.repository,
    this.appBar,
    this.bottomNavigationBar,
  });

  @override
  State<EmployeeOwnProfileScreen> createState() =>
      _EmployeeOwnProfileScreenState();
}

class _EmployeeOwnProfileScreenState extends State<EmployeeOwnProfileScreen> {
  late Future<EmployeeOwnProfile> _profile;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _profile = widget.repository.profile(widget.tenant.id);
  }

  @override
  Widget build(BuildContext context) {
    return SelfServiceRequestScaffold(
      title: 'Profil Saya',
      description: 'Hubungi HR jika ada data yang perlu diperbaiki.',
      appBar: widget.appBar,
      bottomNavigationBar: widget.bottomNavigationBar,
      children: [
        FutureBuilder<EmployeeOwnProfile>(
          future: _profile,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return LoadFailure(
                message: 'Profil tidak dapat dimuat.',
                onRetry: () => setState(_load),
              );
            }
            final profile = snapshot.requireData;
            final joinDate = profile.joinDate;
            return Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              child: Column(
                children: [
                  for (final (label, value) in [
                    ('Nama', profile.name),
                    ('Nomor karyawan', profile.number),
                    ('Email akun', widget.user.email),
                    ('Perusahaan', widget.tenant.name),
                    (
                      'Tanggal bergabung',
                      joinDate == null ? '—' : formatReportDate(joinDate),
                    ),
                    ('Status', _statusText(profile.status)),
                  ])
                    ListTile(title: Text(label), subtitle: Text(value)),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

String _statusText(String status) => switch (status) {
  'active' => 'Aktif',
  'inactive' => 'Nonaktif',
  'suspended' => 'Ditangguhkan',
  'resigned' => 'Mengundurkan diri',
  'terminated' => 'Diberhentikan',
  _ => status,
};
