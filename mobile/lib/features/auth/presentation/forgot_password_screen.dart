import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../providers/auth_providers.dart';
import 'password_failure.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/reveal.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending || !_formKey.currentState!.validate()) return;
    setState(() {
      _sending = true;
      _sent = false;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .requestPasswordReset(_email.text.trim());
      if (mounted) setState(() => _sent = true);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = describePasswordFailure(
            error,
            invalidInput: 'Periksa kembali alamat email Anda.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Lupa Kata Sandi')),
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
                      child: IconTile.gold(AppIcons.mailOutline, size: 72),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Isi email akun Anda. Kami akan mengirim tautan untuk '
                      'membuat kata sandi baru.',
                      textAlign: TextAlign.center,
                      style: TextStyle(height: 1.5),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      onFieldSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(AppIcons.mailOutline),
                      ),
                      validator: (value) =>
                          RegExp(
                            r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                          ).hasMatch((value ?? '').trim())
                          ? null
                          : 'Isi alamat email yang valid',
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _sending ? null : _send,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                      child: Text(_sending ? 'Mengirim...' : 'Kirim tautan'),
                    ),
                    const SizedBox(height: 20),
                    if (_sent)
                      const InlineNotice(
                        'Periksa email Anda. Jika email itu punya akun yang '
                        'aktif, tautannya segera sampai dan berlaku 60 menit.',
                        tone: NoticeTone.success,
                      ),
                    if (_error case final error?) InlineNotice.error(error),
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
