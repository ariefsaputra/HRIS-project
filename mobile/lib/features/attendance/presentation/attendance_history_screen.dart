import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/load_failure.dart';
import '../data/attendance_history_repository.dart';
import 'attendance_correction_form_screen.dart';
import 'attendance_punch_info.dart';
import 'attendance_today_text.dart';

class AttendanceHistoryScreen extends StatefulWidget {
  final String tenantId;
  final AttendanceHistoryRepository repository;
  final VoidCallback? onBack;

  const AttendanceHistoryScreen({
    super.key,
    required this.tenantId,
    required this.repository,
    this.onBack,
  });

  @override
  State<AttendanceHistoryScreen> createState() =>
      _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState extends State<AttendanceHistoryScreen> {
  late Future<AttendanceHistoryPage> _history;
  AttendanceHistoryRecord? _selectedRecord;

  @override
  void initState() {
    super.initState();
    _load(1);
  }

  void _load(int page) {
    _history = widget.repository.history(widget.tenantId, page);
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedRecord != null) {
      return _AttendanceDetailScreen(
        tenantId: widget.tenantId,
        repository: widget.repository,
        record: _selectedRecord!,
        onBack: () => setState(() => _selectedRecord = null),
      );
    }
    return PopScope(
      canPop: widget.onBack == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onBack?.call();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Riwayat Absensi'),
          leading: widget.onBack == null
              ? null
              : BackButton(onPressed: widget.onBack),
        ),
        body: FutureBuilder<AttendanceHistoryPage>(
          future: _history,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Riwayat absensi tidak dapat dimuat.'),
                    TextButton(
                      onPressed: () => setState(() => _load(1)),
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              );
            }
            final history = snapshot.requireData;
            return Column(
              children: [
                Expanded(
                  child: history.records.isEmpty
                      ? const Center(child: Text('Belum ada riwayat absensi.'))
                      : ListView.builder(
                          itemCount: history.records.length,
                          itemBuilder: (context, index) {
                            final record = history.records[index];
                            return ListTile(
                              title: Text(record.workDate),
                              subtitle: Text(
                                '${record.shiftName ?? 'Shift tidak tersedia'} · ${attendanceRecordStatus(record.status)}',
                              ),
                              trailing: const Icon(
                                AppIcons.chevronRightRounded,
                              ),
                              onTap: () =>
                                  setState(() => _selectedRecord = record),
                            );
                          },
                        ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(
                      onPressed: history.page > 1
                          ? () => setState(() => _load(history.page - 1))
                          : null,
                      child: const Text('Sebelumnya'),
                    ),
                    Text('${history.page} / ${history.lastPage}'),
                    TextButton(
                      onPressed: history.page < history.lastPage
                          ? () => setState(() => _load(history.page + 1))
                          : null,
                      child: const Text('Berikutnya'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

String _time(String? value) => value == null ? '-' : attendanceLocalTime(value);

class _AttendanceDetailScreen extends StatefulWidget {
  final String tenantId;
  final AttendanceHistoryRepository repository;
  final AttendanceHistoryRecord record;
  final VoidCallback onBack;

  const _AttendanceDetailScreen({
    required this.tenantId,
    required this.repository,
    required this.record,
    required this.onBack,
  });

  @override
  State<_AttendanceDetailScreen> createState() =>
      _AttendanceDetailScreenState();
}

class _AttendanceDetailScreenState extends State<_AttendanceDetailScreen> {
  Future<Uint8List>? _photo;
  MemoryImage? _image;

  @override
  void dispose() {
    _image?.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Detail Absensi'),
          leading: BackButton(onPressed: widget.onBack),
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Tanggal kerja: ${record.workDate} (${record.timezone})'),
            Text('Status: ${attendanceRecordStatus(record.status)}'),
            Text('Shift: ${record.shiftName ?? '-'}'),
            Text('Lokasi: ${record.locationName ?? '-'}'),
            Text('Masuk: ${_time(record.clockedInAt)}'),
            Text('Pulang: ${_time(record.clockedOutAt)}'),
            const Text(
              'Jam ditampilkan dalam zona waktu perangkat Anda.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
            if (record.status == 'missing_clock_out' &&
                record.clockedInAt != null)
              _CorrectionSection(
                tenantId: widget.tenantId,
                repository: widget.repository,
                record: record,
              ),
            if (record.photoEventId != null) ...[
              TextButton(
                onPressed: () => setState(() {
                  _image?.evict();
                  _image = null;
                  _photo = widget.repository.photo(
                    widget.tenantId,
                    record.id,
                    record.photoEventId!,
                  );
                }),
                child: const Text('Lihat foto absensi terakhir'),
              ),
              if (_photo != null)
                FutureBuilder<Uint8List>(
                  future: _photo,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return const Text('Foto absensi tidak dapat dimuat.');
                    }
                    _image = MemoryImage(snapshot.requireData);
                    return Image(
                      image: _image!,
                      errorBuilder: (_, _, _) {
                        return const Text(
                          'Foto absensi tidak dapat ditampilkan.',
                        );
                      },
                    );
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CorrectionSection extends StatefulWidget {
  final String tenantId;
  final AttendanceHistoryRepository repository;
  final AttendanceHistoryRecord record;

  const _CorrectionSection({
    required this.tenantId,
    required this.repository,
    required this.record,
  });

  @override
  State<_CorrectionSection> createState() => _CorrectionSectionState();
}

class _CorrectionSectionState extends State<_CorrectionSection> {
  late Future<AttendanceCorrectionStatus?> _latest;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _latest = widget.repository.latestCorrection(
      widget.tenantId,
      widget.record.id,
    );
  }

  Future<void> _request() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AttendanceCorrectionFormScreen(
          tenantId: widget.tenantId,
          repository: widget.repository,
          record: widget.record,
        ),
      ),
    );
    if (!mounted || sent != true) return;
    setState(_load);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Pengajuan koreksi terkirim.')),
    );
  }

  static String _describe(AttendanceCorrectionStatus request) {
    final time = attendanceLocalTime(request.proposedClockOut);
    return switch (request.status) {
      'pending' => 'Koreksi menunggu persetujuan. Pulang diajukan: $time',
      'approved' ||
      'superseded' => 'Absensi ini sudah dikoreksi. Muat ulang riwayat.',
      'rejected' =>
        'Koreksi ditolak: ${request.decisionReason ?? 'tanpa alasan'}',
      _ => 'Pengajuan koreksi terakhir dibatalkan.',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: FutureBuilder<AttendanceCorrectionStatus?>(
        future: _latest,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return LoadFailure(
              message: 'Status koreksi tidak dapat dimuat.',
              onRetry: () => setState(_load),
            );
          }
          final request = snapshot.data;
          final canRequest =
              request == null ||
              const ['rejected', 'cancelled'].contains(request.status);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (request != null) Text(_describe(request)),
              if (canRequest) ...[
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _request,
                  child: const Text('Ajukan koreksi jam pulang'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
