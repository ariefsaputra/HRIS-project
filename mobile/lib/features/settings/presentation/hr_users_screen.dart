import 'package:material_ui/material_ui.dart';

import '../../../core/network/request_failure.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/hr_user_repository.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/page_parts.dart';
import '../../../core/widgets/reveal.dart';

/// Owner memberi dan mencabut akses HR.
class HrUsersScreen extends StatefulWidget {
  final TenantModel tenant;
  final HrUserRepository repository;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;

  const HrUsersScreen({
    super.key,
    required this.tenant,
    required this.repository,
    this.appBar,
    this.bottomNavigationBar,
  });

  @override
  State<HrUsersScreen> createState() => _HrUsersScreenState();
}

class _HrUsersScreenState extends State<HrUsersScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  late Future<(List<HrUser>, List<HrInvitation>)> _access;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _load() {
    _access = (
      widget.repository.users(widget.tenant.id),
      widget.repository.invitations(widget.tenant.id),
    ).wait;
  }

  Future<void> _change(Future<void> Function() request, String done) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await request();
    } catch (exception) {
      error = describeRequestFailure(
        exception,
        codes: const {
          'EMAIL_ALREADY_MEMBER':
              'Email ini sudah menjadi anggota perusahaan. Satu email hanya '
              'bisa punya satu peran.',
          'INVITATION_PENDING': 'Email ini sudah punya undangan yang menunggu.',
          'INVITATION_RESEND_COOLDOWN':
              'Tunggu satu menit sebelum mengirim ulang undangan ini.',
          'INVITATION_CLOSED': 'Undangan ini sudah tidak menunggu lagi.',
        },
        invalidInput: 'Email ditolak. Periksa kembali penulisannya.',
      );
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
      _load();
    });
    if (error == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
    }
  }

  Future<void> _invite() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    await _change(
      () => widget.repository.invite(widget.tenant.id, _email.text.trim()),
      'Undangan dibuat dan akan dikirim lewat email.',
    );
    if (mounted && _error == null) _email.clear();
  }

  Future<void> _revoke(HrUser user) async {
    final confirmed = await confirmAction(
      context,
      title: 'Cabut akses HR?',
      message: '${user.name} tidak bisa lagi membuka data perusahaan ini.',
      action: 'Cabut akses',
    );
    if (!confirmed || !mounted) return;
    await _change(
      () => widget.repository.revoke(widget.tenant.id, user.id),
      'Akses HR dicabut.',
    );
  }

  Future<void> _cancel(HrInvitation invitation) async {
    final confirmed = await confirmAction(
      context,
      title: 'Batalkan undangan?',
      message: 'Tautan yang dikirim ke ${invitation.email} tidak berlaku lagi.',
      action: 'Batalkan undangan',
    );
    if (!confirmed || !mounted) return;
    await _change(
      () => widget.repository.cancel(widget.tenant.id, invitation.id),
      'Undangan dibatalkan.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return SelfServiceRequestScaffold(
      title: 'Pengguna HR',
      description:
          'HR bisa melihat data karyawan, absensi, cuti, lembur, dan slip '
          'gaji, serta mengatur jadwal dan lokasi absensi. Persetujuan tetap '
          'di tangan owner.',
      appBar: widget.appBar,
      bottomNavigationBar: widget.bottomNavigationBar,
      children: [
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _email,
                  enabled: !_busy,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email HR',
                    prefixIcon: Icon(AppIcons.mailOutline),
                  ),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    return email.length > 255 ||
                            !RegExp(
                              r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                            ).hasMatch(email)
                        ? 'Masukkan email yang valid.'
                        : null;
                  },
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _busy ? null : _invite,
                  child: Text(_busy ? 'Memproses...' : 'Kirim undangan'),
                ),
              ],
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          InlineNotice.error(error),
        ],
        const SizedBox(height: 24),
        FutureBuilder<(List<HrUser>, List<HrInvitation>)>(
          future: _access,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const AppSkeleton();
            }
            if (snapshot.hasError) {
              return LoadFailure(
                message: 'Pengguna HR tidak dapat dimuat.',
                onRetry: () => setState(_load),
              );
            }
            final (users, invitations) = snapshot.requireData;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _section(
                  title: 'Pengguna aktif',
                  empty: 'Belum ada pengguna HR.',
                  items: [for (final user in users) _userTile(user)],
                ),
                const SizedBox(height: 20),
                _section(
                  title: 'Undangan menunggu',
                  empty: 'Tidak ada undangan yang menunggu.',
                  items: [
                    for (final invitation in invitations)
                      _invitationTile(invitation),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _userTile(HrUser user) => ListTile(
    leading: InitialAvatar(user.name),
    title: Text(user.name),
    subtitle: Text(
      '${user.email}${user.isActive ? '' : '\nAkun ini dinonaktifkan'}',
    ),
    trailing: TextButton(
      onPressed: _busy ? null : () => _revoke(user),
      child: const Text('Cabut'),
    ),
  );

  Widget _invitationTile(HrInvitation invitation) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ListTile(
        leading: const IconTile.gold(AppIcons.mailOutlineRounded, size: 40),
        title: Text(invitation.email),
        subtitle: Text(
          invitation.isExpired
              ? 'Kedaluwarsa'
              : '${invitation.emailSent ? 'Email terkirim' : 'Email dalam antrean'}'
                    ' · berlaku sampai ${formatReportDate(invitation.expiresAt)}',
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(left: 60, bottom: 8),
        child: Wrap(
          children: [
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _change(
                      () => widget.repository.resend(
                        widget.tenant.id,
                        invitation.id,
                      ),
                      'Undangan dikirim ulang.',
                    ),
              child: const Text('Kirim ulang'),
            ),
            TextButton(
              onPressed: _busy ? null : () => _cancel(invitation),
              child: const Text('Batalkan'),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _section({
    required String title,
    required String empty,
    required List<Widget> items,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(title),
      const SizedBox(height: 10),
      if (items.isEmpty)
        EmptyState(empty, icon: AppIcons.peopleOutlineRounded)
      else
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: revealAll(items)),
        ),
    ],
  );
}
