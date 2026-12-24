import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/network/request_failure.dart';
import '../../../core/widgets/self_service_request_list.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/employee_overtime_repository.dart';
import 'employee_overtime_form_screen.dart';

class EmployeeOvertimeScreen extends StatefulWidget {
  final TenantModel tenant;
  final EmployeeOvertimeRepository repository;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;

  const EmployeeOvertimeScreen({
    super.key,
    required this.tenant,
    required this.repository,
    this.appBar,
    this.bottomNavigationBar,
  });

  @override
  State<EmployeeOvertimeScreen> createState() => _EmployeeOvertimeScreenState();
}

class _EmployeeOvertimeScreenState extends State<EmployeeOvertimeScreen> {
  final _list = GlobalKey<SelfServiceRequestListState>();

  Future<void> _openForm() async {
    final submitted = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (context) => EmployeeOvertimeFormScreen(
          tenant: widget.tenant,
          repository: widget.repository,
        ),
      ),
    );
    if (!mounted) return;
    _list.currentState?.reload();
    if (submitted == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengajuan lembur terkirim.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SelfServiceRequestScaffold(
      title: 'Pengajuan lembur',
      description:
          'Ajukan rencana lembur dan pantau persetujuannya. Jam ditampilkan '
          'dalam zona waktu perangkat Anda.',
      appBar: widget.appBar,
      bottomNavigationBar: widget.bottomNavigationBar,
      children: [
        FilledButton.icon(
          onPressed: _openForm,
          icon: const Icon(AppIcons.addRounded),
          label: const Text('Ajukan lembur'),
        ),
        const SizedBox(height: 28),
        SelfServiceRequestList(
          key: _list,
          noun: 'lembur',
          load: (page) =>
              widget.repository.list(tenantId: widget.tenant.id, page: page),
          cancel: (id) =>
              widget.repository.cancel(tenantId: widget.tenant.id, id: id),
          describeCancelFailure: (error) => describeRequestFailure(
            error,
            codes: const {
              'OVERTIME_NOT_PENDING':
                  'Pengajuan sudah diputuskan sehingga tidak dapat dibatalkan.',
            },
            invalidInput: 'Pembatalan ditolak server.',
          ),
        ),
      ],
    );
  }
}
