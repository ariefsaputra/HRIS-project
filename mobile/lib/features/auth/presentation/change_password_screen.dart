import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../providers/auth_providers.dart';
import 'password_failure.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/reveal.dart';

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _repeat = TextEditingController();
  bool _saving = false;
  bool _visible = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .changePassword(
            currentPassword: _current.text,
            newPassword: _new.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kata sandi berhasil diubah. Perangkat lain sudah dikeluarkan.',
          ),
        ),
      );
      Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = describePasswordFailure(
            error,
            invalidInput:
                'Kata sandi baru minimal 12 karakter dan berbeda dari yang '
                'lama.',
          );
        });
      }
    }
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String hint,
    String? Function(String value) validate,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      obscureText: !_visible,
      autofillHints: [hint],
      decoration: InputDecoration(labelText: label),
      validator: (value) => validate(value ?? ''),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Ubah Kata Sandi')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: revealAll([
                    const Center(
                      child: IconTile(AppIcons.lockOutline, size: 72),
                    ),
                    const SizedBox(height: 20),
                    _field(
                      _current,
                      'Kata sandi saat ini',
                      AutofillHints.password,
                      (value) => value.isEmpty
                          ? 'Kata sandi saat ini wajib diisi'
                          : null,
                    ),
                    _field(
                      _new,
                      'Kata sandi baru (minimal 12 karakter)',
                      AutofillHints.newPassword,
                      (value) => value.length < 12
                          ? 'Kata sandi minimal 12 karakter'
                          : value == _current.text
                          ? 'Pakai kata sandi yang berbeda dari yang lama'
                          : null,
                    ),
                    _field(
                      _repeat,
                      'Ulangi kata sandi baru',
                      AutofillHints.newPassword,
                      (value) => value != _new.text
                          ? 'Ulangi kata sandi yang sama'
                          : null,
                    ),
                    CheckboxListTile(
                      value: _visible,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text('Tampilkan kata sandi'),
                      onChanged: (value) =>
                          setState(() => _visible = value ?? false),
                    ),
                    if (_error case final error?) ...[
                      const SizedBox(height: 8),
                      InlineNotice.error(error),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                      child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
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
