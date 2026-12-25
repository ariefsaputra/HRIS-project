import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../tenant/models/tenant_model.dart';
import 'organization_list_screen.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/page_parts.dart';
import '../../../core/widgets/reveal.dart';

class OrganizationScreen extends StatelessWidget {
  final TenantModel tenant;
  final Widget? bottomNavigationBar;
  final PreferredSizeWidget? appBar;
  final ValueChanged<OrganizationCategory> onSectionSelected;

  const OrganizationScreen({
    super.key,
    required this.tenant,
    this.bottomNavigationBar,
    this.appBar,
    required this.onSectionSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar ?? AppBar(title: const Text('Organisasi')),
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
                  title: 'Struktur organisasi',
                  description: 'Informasi departemen dan jabatan perusahaan.',
                ),
                const SizedBox(height: 22),
                CompanyBanner(tenant.name),
                const SizedBox(height: 28),
                const SectionTitle(
                  'Data organisasi',
                  subtitle: 'Pilih kategori untuk melihat data organisasi.',
                ),
                const SizedBox(height: 14),
                MenuCard(
                  leading: const IconTile(AppIcons.accountTreeOutlined),
                  title: 'Departemen',
                  description: 'Lihat daftar departemen.',
                  onTap: () =>
                      onSectionSelected(OrganizationCategory.department),
                ),
                MenuCard(
                  leading: const IconTile.gold(AppIcons.workOutlineRounded),
                  title: 'Jabatan',
                  description: 'Lihat daftar jabatan.',
                  onTap: () => onSectionSelected(OrganizationCategory.position),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
