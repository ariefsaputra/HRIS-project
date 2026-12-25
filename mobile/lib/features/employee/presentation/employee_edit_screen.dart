import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

import '../../tenant/models/tenant_model.dart';
import '../data/employee_profile_repository.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/reveal.dart';

class EmployeeEditScreen extends StatefulWidget {
  final TenantModel tenant;
  final EmployeeProfile profile;
  final EmployeeProfileRepository repository;

  const EmployeeEditScreen({
    super.key,
    required this.tenant,
    required this.profile,
    required this.repository,
  });

  @override
  State<EmployeeEditScreen> createState() => _EmployeeEditScreenState();
}

class _EmployeeEditScreenState extends State<EmployeeEditScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _first;
  late final TextEditingController _last;
  late final TextEditingController _display;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  bool _loading = false;
  bool _allowPop = false;
  bool _uncertain = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _first = TextEditingController(text: widget.profile.firstName);
    _last = TextEditingController(text: widget.profile.lastName);
    _display = TextEditingController(text: widget.profile.displayName);
    _email = TextEditingController(text: widget.profile.employee.email);
    _phone = TextEditingController(text: widget.profile.phone);
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _display.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  String? _optional(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  Future<void> _save() async {
    if (_loading || _uncertain || !_form.currentState!.validate()) return;
    final profile = widget.profile;
    final changes = <String, String?>{};
    void addChanged(String key, String? value, String? original) {
      if (value != original) changes[key] = value;
    }

    addChanged('first_name', _first.text.trim(), profile.firstName);
    addChanged('last_name', _optional(_last), profile.lastName);
    addChanged('display_name', _optional(_display), profile.displayName);
    addChanged('email', _optional(_email), profile.employee.email);
    addChanged('phone', _optional(_phone), profile.phone);
    if (changes.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.repository.updateProfile(
        tenantId: widget.tenant.id,
        employeeId: profile.employee.id,
        changes: changes,
      );
      if (mounted) {
        setState(() => _allowPop = true);
        await WidgetsBinding.instance.endOfFrame;
        if (mounted) Navigator.of(context).pop();
      }
    } on DioException catch (error) {
      if (!mounted) return;
      final status = error.response?.statusCode;
      final rejected =
          status != null && [400, 401, 403, 404, 422, 429].contains(status);
      setState(() {
        _uncertain = !rejected;
        _error = switch (status) {
          401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
          403 => 'Anda tidak memiliki izin mengubah profil.',
          400 || 404 => 'Karyawan atau tenant tidak tersedia.',
          422 => 'Data ditolak. Periksa kembali isian.',
          429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
          _ =>
            'Hasil penyimpanan belum diketahui. Kembali ke profil dan periksa data sebelum mencoba lagi.',
        };
      });
    } on FormatException {
      if (mounted) {
        setState(() {
          _uncertain = true;
          _error =
              'Respons penyimpanan tidak valid. Kembali ke profil dan periksa data sebelum mencoba lagi.';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = !_loading && !_uncertain;
    String? validateName(String? value, {bool required = false}) {
      final text = value?.trim() ?? '';
      if ((required && text.isEmpty) || text.length > 255) {
        return required
            ? 'Nama depan wajib diisi, maksimal 255 karakter.'
            : 'Maksimal 255 karakter.';
      }
      return null;
    }

    return PopScope(
      canPop: !_loading || _allowPop,
      child: Scaffold(
        appBar: AppBar(title: const Text('Edit Profil')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: revealAll([
                    TextFormField(
                      controller: _first,
                      enabled: enabled,
                      decoration: const InputDecoration(
                        labelText: 'Nama depan',
                      ),
                      validator: (value) => validateName(value, required: true),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _last,
                      enabled: enabled,
                      decoration: const InputDecoration(
                        labelText: 'Nama belakang',
                      ),
                      validator: validateName,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _display,
                      enabled: enabled,
                      decoration: const InputDecoration(
                        labelText: 'Nama tampilan',
                      ),
                      validator: validateName,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _email,
                      enabled: enabled,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: (value) {
                        final email = value?.trim() ?? '';
                        if (email.isNotEmpty &&
                            (email.length > 255 ||
                                !RegExp(
                                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                ).hasMatch(email))) {
                          return 'Masukkan email yang valid.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _phone,
                      enabled: enabled,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'No. Telepon',
                      ),
                      validator: (value) => (value?.trim().length ?? 0) > 50
                          ? 'Maksimal 50 karakter.'
                          : null,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      InlineNotice.error(_error!),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: enabled ? _save : null,
                      child: _loading
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Simpan perubahan'),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
