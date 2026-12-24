import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/employee_creation_repository.dart';

enum EmployeeAddMethod {
  single('Tambah satu'),
  batch('Upload batch');

  final String title;
  const EmployeeAddMethod(this.title);
}

class EmployeeAddScreen extends StatefulWidget {
  final EmployeeAddMethod method;
  final TenantModel tenant;
  final PreferredSizeWidget appBar;
  final Widget bottomNavigationBar;
  final EmployeeCreationRepository? repository;

  const EmployeeAddScreen({
    super.key,
    required this.method,
    required this.tenant,
    required this.appBar,
    required this.bottomNavigationBar,
    this.repository,
  });

  @override
  State<EmployeeAddScreen> createState() => _EmployeeAddScreenState();
}

class _EmployeeAddScreenState extends State<EmployeeAddScreen> {
  bool _submitting = false;

  @override
  Widget build(BuildContext context) {
    final isSingle = widget.method == EmployeeAddMethod.single;
    final canCreate = isSingle && widget.repository != null;
    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        appBar: widget.appBar,
        bottomNavigationBar: AbsorbPointer(
          absorbing: _submitting,
          child: widget.bottomNavigationBar,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isSingle ? 'Tambah karyawan' : 'Upload karyawan',
                    style: const TextStyle(
                      fontFamily: AppTypography.headingFont,
                      color: AppColors.textPrimary,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    isSingle
                        ? 'Tambahkan satu karyawan ke ${widget.tenant.name}.'
                        : 'Tambahkan beberapa karyawan ke ${widget.tenant.name}.',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDF6F0),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          AppIcons.infoOutlineRounded,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            canCreate
                                ? 'Undangan email ditahan sampai tujuan tautan siap. '
                                      'Penambahan ini belum membuat akun karyawan.'
                                : 'Pratinjau saja. Penambahan karyawan belum terhubung '
                                      'ke sistem dan belum dapat digunakan.',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 12,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: isSingle
                        ? canCreate
                              ? _SingleEmployeeForm(
                                  tenant: widget.tenant,
                                  repository: widget.repository!,
                                  onSubmittingChanged: (value) =>
                                      setState(() => _submitting = value),
                                )
                              : const _SinglePreview()
                        : const _BatchPreview(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SingleEmployeeForm extends StatefulWidget {
  final TenantModel tenant;
  final EmployeeCreationRepository repository;
  final ValueChanged<bool> onSubmittingChanged;

  const _SingleEmployeeForm({
    required this.tenant,
    required this.repository,
    required this.onSubmittingChanged,
  });

  @override
  State<_SingleEmployeeForm> createState() => _SingleEmployeeFormState();
}

class _SingleEmployeeFormState extends State<_SingleEmployeeForm> {
  final _formKey = GlobalKey<FormState>();
  final _number = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _joinDate = TextEditingController();
  bool _loading = false;
  bool _saved = false;
  bool _uncertain = false;
  String? _error;

  @override
  void dispose() {
    _number.dispose();
    _name.dispose();
    _email.dispose();
    _joinDate.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading ||
        _saved ||
        _uncertain ||
        !_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    widget.onSubmittingChanged(true);
    try {
      await widget.repository.create(
        tenantId: widget.tenant.id,
        employeeNumber: _number.text.trim(),
        firstName: _name.text.trim(),
        email: _email.text.trim(),
        joinDate: _joinDate.text.trim(),
      );
      if (mounted) setState(() => _saved = true);
    } on DioException catch (error) {
      if (!mounted) return;
      final status = error.response?.statusCode;
      final rejected =
          status != null && [400, 401, 403, 404, 422, 429].contains(status);
      setState(() {
        _uncertain = !rejected;
        _error = switch (status) {
          401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
          403 => 'Anda tidak memiliki izin menambah karyawan.',
          422 => 'Data ditolak. Periksa kembali isian dan nomor karyawan.',
          429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
          400 || 404 => 'Tenant tidak tersedia. Periksa kembali akses Anda.',
          _ =>
            'Hasil penyimpanan belum diketahui. Jangan kirim ulang; '
                'periksa daftar karyawan. Jika tidak ditemukan, hubungi '
                'administrator sebelum mengirim ulang.',
        };
      });
    } on FormatException {
      if (mounted) {
        setState(() {
          _uncertain = true;
          _error =
              'Respons penyimpanan tidak valid. Jangan kirim ulang; '
              'periksa daftar karyawan. Jika tidak ditemukan, hubungi '
              'administrator sebelum mengirim ulang.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
        widget.onSubmittingChanged(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final editable = !_loading && !_saved && !_uncertain;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionTitle('Data karyawan'),
          const SizedBox(height: 16),
          TextFormField(
            controller: _number,
            enabled: editable,
            decoration: const InputDecoration(labelText: 'Nomor karyawan'),
            validator: (value) {
              final number = value?.trim() ?? '';
              if (!RegExp(r'^[A-Za-z0-9._/-]{1,50}$').hasMatch(number)) {
                return 'Masukkan nomor 1–50 karakter: huruf, angka, . _ / atau -.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _name,
            enabled: editable,
            decoration: const InputDecoration(labelText: 'Nama depan'),
            validator: (value) {
              final name = value?.trim() ?? '';
              if (name.isEmpty || name.length > 255) {
                return 'Nama depan wajib diisi, maksimal 255 karakter.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _email,
            enabled: editable,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email karyawan'),
            validator: (value) {
              final email = value?.trim() ?? '';
              if (email.length > 255 ||
                  !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
                return 'Masukkan email yang valid.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _joinDate,
            enabled: editable,
            keyboardType: TextInputType.datetime,
            decoration: const InputDecoration(
              labelText: 'Tanggal bergabung',
              hintText: 'YYYY-MM-DD',
            ),
            validator: (value) {
              final text = value?.trim() ?? '';
              final date = DateTime.tryParse(text);
              if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text) ||
                  date == null ||
                  date.toIso8601String().substring(0, 10) != text) {
                return 'Masukkan tanggal valid dengan format YYYY-MM-DD.';
              }
              return null;
            },
          ),
          const SizedBox(height: 20),
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 12),
          ],
          if (_saved)
            const Text(
              'Karyawan tersimpan. Undangan belum dibuat atau dikirim; '
              'tujuan tautan harus disiapkan terlebih dahulu.',
              style: TextStyle(color: AppColors.primary),
            )
          else
            FilledButton(
              onPressed: editable ? _submit : null,
              child: Text(_loading ? 'Menyimpan...' : 'Simpan karyawan'),
            ),
        ],
      ),
    );
  }
}

class _SinglePreview extends StatelessWidget {
  const _SinglePreview();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle('Data karyawan'),
        SizedBox(height: 6),
        _Description(
          'Kolom dan persyaratan akan disesuaikan setelah kontrak sistem diverifikasi.',
        ),
        SizedBox(height: 20),
        TextField(
          enabled: false,
          decoration: InputDecoration(labelText: 'Nama karyawan'),
        ),
        SizedBox(height: 14),
        TextField(
          enabled: false,
          decoration: InputDecoration(labelText: 'Email'),
        ),
        SizedBox(height: 20),
        FilledButton(onPressed: null, child: Text('Simpan karyawan')),
      ],
    );
  }
}

class _BatchPreview extends StatelessWidget {
  const _BatchPreview();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Impor data karyawan'),
        const SizedBox(height: 6),
        const _Description(
          'Format berkas dan template akan tersedia setelah kontrak sistem diverifikasi.',
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: const Column(
            children: [
              Icon(
                AppIcons.uploadFileOutlined,
                color: AppColors.primary,
                size: 32,
              ),
              SizedBox(height: 10),
              Text(
                'Belum ada berkas dipilih',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 6),
              _Description('Pemilihan berkas belum tersedia.'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: null,
          icon: const Icon(AppIcons.downloadOutlined),
          label: const Text('Unduh template'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: null,
          icon: const Icon(AppIcons.attachFileRounded),
          label: const Text('Pilih berkas'),
        ),
        const SizedBox(height: 10),
        const FilledButton(onPressed: null, child: Text('Upload karyawan')),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontFamily: AppTypography.headingFont,
        color: AppColors.textPrimary,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _Description extends StatelessWidget {
  final String text;
  const _Description(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 12,
        height: 1.5,
      ),
    );
  }
}
