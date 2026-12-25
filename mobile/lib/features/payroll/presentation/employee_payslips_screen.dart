import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/network/private_file_link.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/utils/rupiah.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/employee_payslip_repository.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/reveal.dart';

class EmployeePayslipsScreen extends StatefulWidget {
  final TenantModel tenant;
  final EmployeePayslipRepository repository;
  final OpenLink? openLink;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;

  const EmployeePayslipsScreen({
    super.key,
    required this.tenant,
    required this.repository,
    this.openLink,
    this.appBar,
    this.bottomNavigationBar,
  });

  @override
  State<EmployeePayslipsScreen> createState() => _EmployeePayslipsScreenState();
}

class _EmployeePayslipsScreenState extends State<EmployeePayslipsScreen> {
  late Future<EmployeePayslipPage> _result;
  int _page = 1;
  String? _openingId;

  @override
  void initState() {
    super.initState();
    _load(1);
  }

  void _load(int page) {
    _page = page;
    _result = widget.repository.list(widget.tenant.id, page);
  }

  Future<void> _open(EmployeePayslip payslip) async {
    if (_openingId != null) return;
    setState(() => _openingId = payslip.id);
    final opened = await openPrivateFile(
      () => widget.repository.pdfLink(widget.tenant.id, payslip.id),
      openLink: widget.openLink,
    );
    if (!mounted) return;
    setState(() => _openingId = null);
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Slip gaji tidak dapat dibuka.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SelfServiceRequestScaffold(
      title: 'Slip Gaji',
      description:
          'Slip yang sudah diterbitkan perusahaan. Ketuk satu bulan untuk '
          'melihat rinciannya. PDF dibuka lewat peramban ponsel.',
      appBar: widget.appBar,
      bottomNavigationBar: widget.bottomNavigationBar,
      children: [
        FutureBuilder<EmployeePayslipPage>(
          future: _result,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const AppSkeleton();
            }
            if (snapshot.hasError) {
              return LoadFailure(
                message: 'Slip gaji tidak dapat dimuat.',
                onRetry: () => setState(() => _load(_page)),
              );
            }
            final result = snapshot.requireData;
            if (result.payslips.isEmpty) {
              return const EmptyState(
                'Belum ada slip gaji yang diterbitkan.',
                icon: AppIcons.requestQuoteOutlined,
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, payslip) in result.payslips.indexed)
                  Reveal(index: index, child: _card(payslip)),
                if (result.lastPage > 1)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: result.page > 1
                            ? () => setState(() => _load(result.page - 1))
                            : null,
                        child: const Text('Sebelumnya'),
                      ),
                      TextButton(
                        onPressed: result.page < result.lastPage
                            ? () => setState(() => _load(result.page + 1))
                            : null,
                        child: const Text('Berikutnya'),
                      ),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _card(EmployeePayslip payslip) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        key: PageStorageKey(payslip.id),
        shape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: const IconTile.gold(AppIcons.requestQuoteOutlined),
        title: Text(
          formatMonth(payslip.period),
          style: AppTypography.cardTitle,
        ),
        subtitle: Text('Gaji bersih ${formatRupiah(payslip.netAmount)}'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          _line(
            'Hari kerja dibayar',
            '${payslip.paidWorkdays} dari ${payslip.totalWorkdays}',
          ),
          _line('Gaji pokok', formatRupiah(payslip.baseAmount)),
          for (final item in payslip.allowances)
            _line(item.name, formatRupiah(item.amount)),
          if (payslip.overtimeAmount != '0.00')
            _line('Upah lembur', formatRupiah(payslip.overtimeAmount)),
          _line('Gaji kotor', formatRupiah(payslip.grossAmount), bold: true),
          const Divider(height: 20, color: AppColors.border),
          // Potongan negatif adalah pajak yang dikembalikan kepada karyawan.
          for (final item in payslip.deductions)
            item.amount.startsWith('-')
                ? _line(
                    '${item.name} (pengembalian)',
                    formatRupiah(item.amount.substring(1)),
                  )
                : _line(item.name, '-${formatRupiah(item.amount)}'),
          _line('Total potongan', formatRupiah(payslip.deductionAmount)),
          _line('Gaji bersih', formatRupiah(payslip.netAmount), bold: true),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _openingId == null ? () => _open(payslip) : null,
            icon: const Icon(AppIcons.downloadOutlined),
            label: Text(_openingId == payslip.id ? 'Membuka...' : 'Buka PDF'),
          ),
        ],
      ),
    );
  }

  Widget _line(String label, String value, {bool bold = false}) {
    final style = TextStyle(
      fontSize: 13,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 12),
          Text(value, style: style),
        ],
      ),
    );
  }
}
