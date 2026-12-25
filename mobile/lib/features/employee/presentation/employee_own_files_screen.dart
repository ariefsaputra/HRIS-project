import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/network/private_file_link.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/employee_own_files_repository.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/page_parts.dart';
import '../../../core/widgets/reveal.dart';

class EmployeeOwnFilesScreen extends StatefulWidget {
  final TenantModel tenant;
  final EmployeeOwnFilesRepository repository;
  final OpenLink? openLink;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;

  const EmployeeOwnFilesScreen({
    super.key,
    required this.tenant,
    required this.repository,
    this.openLink,
    this.appBar,
    this.bottomNavigationBar,
  });

  @override
  State<EmployeeOwnFilesScreen> createState() => _EmployeeOwnFilesScreenState();
}

class _EmployeeOwnFilesScreenState extends State<EmployeeOwnFilesScreen> {
  late Future<List<EmployeeOwnContract>> _contracts;
  late Future<List<EmployeeOwnDocument>> _documents;
  String? _openingId;

  @override
  void initState() {
    super.initState();
    _loadContracts();
    _loadDocuments();
  }

  void _loadContracts() {
    _contracts = widget.repository.contracts(widget.tenant.id);
  }

  void _loadDocuments() {
    _documents = widget.repository.documents(widget.tenant.id);
  }

  Future<void> _open(EmployeeOwnDocument document) async {
    if (_openingId != null) return;
    setState(() => _openingId = document.id);
    final opened = await openPrivateFile(
      () => widget.repository.documentLink(widget.tenant.id, document.id),
      openLink: widget.openLink,
    );
    if (!mounted) return;
    setState(() => _openingId = null);
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dokumen tidak dapat dibuka.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SelfServiceRequestScaffold(
      title: 'Dokumen Kerja',
      description:
          'Kontrak Anda dan dokumen yang dibagikan perusahaan. Dokumen dibuka '
          'lewat peramban ponsel.',
      appBar: widget.appBar,
      bottomNavigationBar: widget.bottomNavigationBar,
      children: [
        _section<EmployeeOwnContract>(
          title: 'Kontrak',
          future: _contracts,
          empty: 'Belum ada kontrak.',
          failure: 'Kontrak tidak dapat dimuat.',
          onRetry: () => setState(_loadContracts),
          item: (contract) => ListTile(
            leading: const IconTile.gold(AppIcons.editNoteRounded),
            title: Text(contract.number),
            subtitle: Text(
              '${_contractType(contract.type)} · '
              '${_contractStatus(contract.status)}\n'
              '${formatReportDate(contract.start)} – '
              '${contract.end == null ? 'tanpa batas waktu' : formatReportDate(contract.end!)}',
            ),
          ),
        ),
        const SizedBox(height: 20),
        _section<EmployeeOwnDocument>(
          title: 'Dokumen',
          future: _documents,
          empty: 'Belum ada dokumen yang dibagikan kepada Anda.',
          failure: 'Dokumen tidak dapat dimuat.',
          onRetry: () => setState(_loadDocuments),
          item: (document) => ListTile(
            leading: const IconTile(AppIcons.folderOpenOutlined),
            title: Text(document.title),
            subtitle: Text(
              '${document.filename} · ${(document.sizeBytes / 1024).ceil()} KB',
            ),
            trailing: _openingId == document.id
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(AppIcons.chevronRightRounded),
            onTap: _openingId == null ? () => _open(document) : null,
          ),
        ),
      ],
    );
  }

  Widget _section<T>({
    required String title,
    required Future<List<T>> future,
    required String empty,
    required String failure,
    required VoidCallback onRetry,
    required Widget Function(T item) item,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title),
        const SizedBox(height: 10),
        FutureBuilder<List<T>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const AppSkeleton(rows: 1);
            }
            if (snapshot.hasError) {
              return LoadFailure(message: failure, onRetry: onRetry);
            }
            if (snapshot.requireData.isEmpty) {
              return EmptyState(empty, icon: AppIcons.folderOpenOutlined);
            }
            return AppCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: revealAll(snapshot.requireData.map(item).toList()),
              ),
            );
          },
        ),
      ],
    );
  }
}

String _contractType(String type) => switch (type) {
  'permanent' => 'Karyawan tetap',
  'fixed_term' => 'Kontrak waktu tertentu',
  'probation' => 'Masa percobaan',
  'internship' => 'Magang',
  'freelance' => 'Pekerja lepas',
  _ => 'Jenis lain',
};

String _contractStatus(String status) => switch (status) {
  'active' => 'Aktif',
  'completed' => 'Selesai',
  'terminated' => 'Diakhiri',
  _ => 'Status tidak dikenal',
};
