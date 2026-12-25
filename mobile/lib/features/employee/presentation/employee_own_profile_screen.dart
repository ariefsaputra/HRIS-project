import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../../auth/models/user_model.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/employee_own_files_repository.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/reveal.dart';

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
              return const AppSkeleton(rows: 4);
            }
            if (snapshot.hasError) {
              return LoadFailure(
                message: 'Profil tidak dapat dimuat.',
                onRetry: () => setState(_load),
              );
            }
            final profile = snapshot.requireData;
            final joinDate = profile.joinDate;
            return AppCard(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: revealAll([
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: InitialAvatar(profile.name, radius: 36),
                  ),
                  for (final (icon, label, value) in [
                    (AppIcons.personOutlineRounded, 'Nama', profile.name),
                    (AppIcons.badgeOutlined, 'Nomor karyawan', profile.number),
                    (
                      AppIcons.mailOutlineRounded,
                      'Email akun',
                      widget.user.email,
                    ),
                    (
                      AppIcons.apartmentRounded,
                      'Perusahaan',
                      widget.tenant.name,
                    ),
                    (
                      AppIcons.calendarMonthOutlined,
                      'Tanggal bergabung',
                      joinDate == null ? '—' : formatReportDate(joinDate),
                    ),
                    (
                      AppIcons.infoOutlineRounded,
                      'Status',
                      _statusText(profile.status),
                    ),
                  ])
                    ListTile(
                      leading: IconTile(icon, size: 40),
                      title: Text(label, style: AppTypography.caption),
                      subtitle: Text(
                        value,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ]),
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
