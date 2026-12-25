import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/network/request_failure.dart';
import '../../../core/widgets/self_service_request_list.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/employee_leave_repository.dart';
import 'employee_leave_form_screen.dart';

class EmployeeLeaveScreen extends StatefulWidget {
  final TenantModel tenant;
  final EmployeeLeaveRepository repository;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;

  const EmployeeLeaveScreen({
    super.key,
    required this.tenant,
    required this.repository,
    this.appBar,
    this.bottomNavigationBar,
  });

  @override
  State<EmployeeLeaveScreen> createState() => _EmployeeLeaveScreenState();
}

class _EmployeeLeaveScreenState extends State<EmployeeLeaveScreen> {
  final _list = GlobalKey<SelfServiceRequestListState>();

  Future<void> _openForm() async {
    final submitted = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (context) => EmployeeLeaveFormScreen(
          tenant: widget.tenant,
          repository: widget.repository,
        ),
      ),
    );
    if (!mounted) return;
    _list.currentState?.reload();
    if (submitted == true) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Pengajuan cuti terkirim.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SelfServiceRequestScaffold(
      title: 'Pengajuan cuti',
      description: 'Ajukan cuti dan pantau persetujuannya.',
      appBar: widget.appBar,
      bottomNavigationBar: widget.bottomNavigationBar,
      children: [
        FilledButton.icon(
          onPressed: _openForm,
          icon: const Icon(AppIcons.addRounded),
          label: const Text('Ajukan cuti'),
        ),
        const SizedBox(height: 28),
        SelfServiceRequestList(
          key: _list,
          noun: 'cuti',
          load: (page) =>
              widget.repository.list(tenantId: widget.tenant.id, page: page),
          cancel: (id) =>
              widget.repository.cancel(tenantId: widget.tenant.id, id: id),
          describeCancelFailure: (error) => describeRequestFailure(
            error,
            codes: const {
              'LEAVE_REQUEST_NOT_PENDING':
                  'Pengajuan sudah diputuskan sehingga tidak dapat dibatalkan.',
            },
            invalidInput: 'Pembatalan ditolak server.',
          ),
        ),
      ],
    );
  }
}
