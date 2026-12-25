import 'package:flutter/material.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/services.dart';

import '../../../shared/theme/greenloop_theme.dart';
import '../../auth/services/auth_service.dart';
import '../data/mitra_pickup_service.dart';
import 'mitra_edit_pickup_page.dart';

class MitraPickupHistoryPage extends StatefulWidget {
  const MitraPickupHistoryPage({
    this.authService,
    this.onBack,
    this.onCreatePickup,
    super.key,
  });

  final AuthService? authService;
  final VoidCallback? onBack;
  final VoidCallback? onCreatePickup;

  @override
  State<MitraPickupHistoryPage> createState() => _MitraPickupHistoryPageState();
}

class _MitraPickupHistoryPageState extends State<MitraPickupHistoryPage> {
  static const _filters = [
    'Semua',
    'Menunggu',
    'Dijadwalkan',
    'Selesai',
    'Dibatalkan',
  ];
  late final MitraPickupService _pickupService;
  final _searchController = TextEditingController();
  List<MitraPickupItem> _items = const [];
  String _selectedFilter = 'Semua';
  bool _loading = true;
  bool _certificateLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pickupService = MitraPickupService(
      widget.authService ?? defaultAuthService,
    );
    _loadHistory();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _pickupService.history();
      if (!mounted) return;
      setState(() => _items = items);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<MitraPickupItem> get _visibleItems {
    final query = _searchController.text.trim().toLowerCase();
    return _items
        .where((item) {
          final matchesStatus = switch (_selectedFilter) {
            'Menunggu' => item.status == 'PENDING',
            'Dijadwalkan' => const {
              'APPROVED',
              'SCHEDULED',
              'IN_PROGRESS',
            }.contains(item.status),
            'Selesai' => item.status == 'COMPLETED',
            'Dibatalkan' => item.status == 'CANCELLED',
            _ => true,
          };
          final matchesQuery =
              query.isEmpty ||
              item.code.toLowerCase().contains(query) ||
              item.wasteTypeLabel.toLowerCase().contains(query) ||
              item.notes.toLowerCase().contains(query);
          return matchesStatus && matchesQuery;
        })
        .toList(growable: false);
  }

  Future<void> _openCertificate() async {
    setState(() => _certificateLoading = true);
    try {
      final data = await rootBundle.load('assets/certificates/Certificate.pdf');
      final savedPath = await FileSaver.instance.saveAs(
        name: 'Sertifikat_Penjemputan_GreenLoop',
        bytes: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
      if (mounted) {
        _message(
          savedPath == null
              ? 'Penyimpanan sertifikat dibatalkan.'
              : 'Sertifikat berhasil disimpan.',
        );
      }
    } catch (error) {
      if (mounted) _message('Sertifikat gagal diunduh: $error');
    } finally {
      if (mounted) setState(() => _certificateLoading = false);
    }
  }

  Future<void> _reschedule(MitraPickupItem item) async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => MitraEditPickupPage(
          item: item,
          service: _pickupService,
          isDemo:
              (widget.authService ?? defaultAuthService).currentUser?.isDemo ??
              false,
        ),
      ),
    );
    if (!mounted || result == null) return;
    _message(
      result == 'deleted'
          ? 'Pengajuan berhasil dihapus.'
          : 'Pengajuan penjemputan berhasil diperbarui.',
    );
    await _loadHistory();
  }

  Future<void> _cancelPickup(MitraPickupItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Batalkan pengajuan?'),
        content: Text('Pengajuan ${item.code} akan dibatalkan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Kembali'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _pickupService.cancel(item.id);
      if (!mounted) return;
      _message('Pengajuan berhasil dibatalkan.');
      await _loadHistory();
    } catch (error) {
      if (mounted) _message('Pengajuan gagal dibatalkan: $error');
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final completed = _items.where((item) => item.status == 'COMPLETED').length;
    final completedWeight = _items
        .where((item) => item.status == 'COMPLETED')
        .fold<double>(
          0,
          (sum, item) => sum + (item.actualWeight ?? item.estimatedWeight),
        );

    return Scaffold(
      backgroundColor: GreenLoopColors.surface,
      appBar: AppBar(
        backgroundColor: GreenLoopColors.surface,
        leading: IconButton(
          onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text(
          'Riwayat Penjemputan',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            onPressed: _loading ? null : _loadHistory,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadHistory,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
          children: [
            Text(
              _loading
                  ? 'Memuat riwayat...'
                  : '${_items.length} pengajuan · ${completedWeight.toStringAsFixed(0)} kg terverifikasi',
              style: const TextStyle(
                fontSize: 11,
                color: GreenLoopColors.muted,
              ),
            ),
            if (completed >= 10) ...[
              const SizedBox(height: 12),
              _CertificateBanner(
                loading: _certificateLoading,
                onTap: _certificateLoading ? null : _openCertificate,
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Cari ID, jenis limbah, atau catatan',
                prefixIcon: const Icon(Icons.search, size: 19),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close, size: 17),
                      ),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
              ),
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final filter in _filters) ...[
                    ChoiceChip(
                      label: Text(filter),
                      selected: _selectedFilter == filter,
                      onSelected: (_) =>
                          setState(() => _selectedFilter = filter),
                      selectedColor: GreenLoopColors.circleGreen,
                      labelStyle: TextStyle(
                        fontSize: 10,
                        color: _selectedFilter == filter
                            ? Colors.white
                            : GreenLoopColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                      side: BorderSide(
                        color: _selectedFilter == filter
                            ? GreenLoopColors.circleGreen
                            : GreenLoopColors.border,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(38),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _HistoryMessage(
                icon: Icons.cloud_off_outlined,
                title: 'Riwayat tidak dapat dimuat',
                message: _error!,
                actionLabel: 'Coba lagi',
                onAction: _loadHistory,
              )
            else if (_visibleItems.isEmpty)
              _HistoryMessage(
                icon: Icons.receipt_long_outlined,
                title: _items.isEmpty
                    ? 'Belum ada pengajuan'
                    : 'Pengajuan tidak ditemukan',
                message: _items.isEmpty
                    ? 'Pengajuan yang berhasil dikirim akan muncul di sini bersama statusnya.'
                    : 'Coba ubah kata pencarian atau filter status.',
                actionLabel: _items.isEmpty ? 'Ajukan Penjemputan' : null,
                onAction: widget.onCreatePickup,
              )
            else
              for (final item in _visibleItems) ...[
                _PickupHistoryCard(
                  item: item,
                  onReschedule: item.status == 'PENDING'
                      ? () => _reschedule(item)
                      : null,
                  onCancel: item.status == 'PENDING'
                      ? () => _cancelPickup(item)
                      : null,
                  onReapply: item.status == 'CANCELLED'
                      ? widget.onCreatePickup
                      : null,
                ),
                const SizedBox(height: 9),
              ],
          ],
        ),
      ),
    );
  }
}

class _CertificateBanner extends StatelessWidget {
  const _CertificateBanner({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFEAF5EC),
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        child: Row(
          children: [
            const Icon(
              Icons.workspace_premium_outlined,
              color: GreenLoopColors.circleGreen,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sertifikat Penjemputan',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '10+ penjemputan selesai · ketuk untuk mengunduh',
                    style: TextStyle(fontSize: 9, color: GreenLoopColors.muted),
                  ),
                ],
              ),
            ),
            if (loading)
              const SizedBox(
                width: 17,
                height: 17,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              const Icon(
                Icons.download_outlined,
                size: 19,
                color: GreenLoopColors.circleGreen,
              ),
          ],
        ),
      ),
    ),
  );
}

class _PickupHistoryCard extends StatelessWidget {
  const _PickupHistoryCard({
    required this.item,
    this.onReschedule,
    this.onCancel,
    this.onReapply,
  });

  final MitraPickupItem item;
  final VoidCallback? onReschedule;
  final VoidCallback? onCancel;
  final VoidCallback? onReapply;

  @override
  Widget build(BuildContext context) {
    final color = switch (item.status) {
      'COMPLETED' => const Color(0xFF3C8C52),
      'APPROVED' || 'SCHEDULED' || 'IN_PROGRESS' => const Color(0xFF3887C8),
      'REJECTED' || 'CANCELLED' => const Color(0xFFD9534F),
      _ => const Color(0xFFCC861B),
    };
    final icon = switch (item.status) {
      'COMPLETED' => Icons.check,
      'APPROVED' ||
      'SCHEDULED' ||
      'IN_PROGRESS' => Icons.local_shipping_outlined,
      'REJECTED' || 'CANCELLED' => Icons.close,
      _ => Icons.hourglass_bottom_rounded,
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: GreenLoopColors.border),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.code,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        _StatusBadge(label: item.statusLabel, color: color),
                        if (item.status == 'COMPLETED' &&
                            item.actualWeight != null) ...[
                          const SizedBox(width: 6),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '+${item.pointsEarned}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF3C8C52),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Text(
                                'poin',
                                style: TextStyle(
                                  fontSize: 7,
                                  color: GreenLoopColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_formatDateLabel(item.pickupDate)} · ${_displaySlot(item.timeSlot)} WIB',
                      style: const TextStyle(
                        fontSize: 9,
                        color: GreenLoopColors.muted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${item.wasteTypeLabel} · ${item.estimatedWeight.toStringAsFixed(1)} kg',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Armada: ${item.vehicle}',
                      style: const TextStyle(
                        fontSize: 9,
                        color: GreenLoopColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _PickupProgress(item: item),
          if (item.status == 'CANCELLED') ...[
            const SizedBox(height: 9),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0EF),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(
                item.cancellationReason.isEmpty
                    ? 'Pickup ini dibatalkan. Silakan ajukan jadwal baru.'
                    : item.cancellationReason,
                style: const TextStyle(
                  color: Color(0xFFB83F3A),
                  fontSize: 10,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (onReapply != null) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onReapply,
                  icon: const Icon(Icons.replay_rounded, size: 16),
                  label: const Text('Ajukan ulang dengan jadwal baru'),
                  style: FilledButton.styleFrom(
                    backgroundColor: GreenLoopColors.circleGreen,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    textStyle: const TextStyle(
                      fontFamily: GreenLoopTypography.fontFamily,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ],
          if (item.status == 'PENDING') ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onReschedule,
                    icon: const Icon(Icons.edit_calendar_outlined, size: 14),
                    label: const Text('Ubah jadwal'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: GreenLoopColors.circleGreen,
                      backgroundColor: const Color(0xFFF2F7F0),
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(
                        fontFamily: GreenLoopTypography.fontFamily,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                      side: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onCancel,
                    icon: const Icon(Icons.delete_outline, size: 14),
                    label: const Text('Batalkan'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: GreenLoopColors.red,
                      backgroundColor: GreenLoopColors.red100,
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(
                        fontFamily: GreenLoopTypography.fontFamily,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                      side: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PickupProgress extends StatelessWidget {
  const _PickupProgress({required this.item});

  final MitraPickupItem item;

  int get _completedSteps => switch (item.status) {
    'COMPLETED' => 4,
    // IN_PROGRESS berarti foto sudah diverifikasi dan kurir sudah
    // ditugaskan; tahap penjemputan sedang berlangsung.
    'IN_PROGRESS' => 2,
    'SCHEDULED' => 2,
    'APPROVED' => (item.courierName?.trim().isNotEmpty ?? false) ? 2 : 1,
    _ => 0,
  };

  bool get _isStopped =>
      item.status == 'REJECTED' || item.status == 'CANCELLED';

  @override
  Widget build(BuildContext context) {
    const labels = [
      'Verifikasi foto',
      'Kurir ditugaskan',
      'Dijemput',
      'Selesai',
    ];
    const icons = [
      Icons.verified_outlined,
      Icons.local_shipping_outlined,
      Icons.recycling,
      Icons.task_alt_rounded,
    ];
    final completedSteps = _completedSteps;
    // Tinggi mengikuti label: di ponsel teks minimal 12 px dan bisa dua baris.
    return LayoutBuilder(
      builder: (context, constraints) {
        final lineInset = constraints.maxWidth / 8 + 10.5;
        return Stack(
          children: [
            Positioned(
              left: lineInset,
              right: lineInset,
              top: 11.5,
              child: Row(
                children: [
                  for (var index = 0; index < labels.length - 1; index++)
                    Expanded(
                      child: Container(
                        height: 2,
                        color: index < completedSteps
                            ? GreenLoopColors.circleGreen
                            : const Color(0xFFE3EAE2),
                      ),
                    ),
                ],
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var index = 0; index < labels.length; index++)
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          width: 25,
                          height: 25,
                          decoration: BoxDecoration(
                            color: _isStopped && index == 0
                                ? GreenLoopColors.red100
                                : index < completedSteps
                                ? GreenLoopColors.circleGreen
                                : index == completedSteps && !_isStopped
                                ? const Color(0xFFDCEFE0)
                                : const Color(0xFFF0F3EF),
                            borderRadius: BorderRadius.circular(9),
                            border: index == completedSteps && !_isStopped
                                ? Border.all(
                                    color: GreenLoopColors.circleGreen,
                                    width: 1.5,
                                  )
                                : null,
                          ),
                          child: _PickupStatusIcon(
                            icon: _isStopped && index == 0
                                ? Icons.close_rounded
                                : icons[index],
                            active: index == completedSteps && !_isStopped,
                            stopped: _isStopped && index == 0,
                            completed: index < completedSteps,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          labels[index],
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: TextStyle(
                            fontSize: 7,
                            height: 1.15,
                            fontWeight: index == completedSteps && !_isStopped
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: index < completedSteps
                                ? GreenLoopColors.forest2
                                : index == completedSteps && !_isStopped
                                ? GreenLoopColors.circleGreen
                                : GreenLoopColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _PickupStatusIcon extends StatelessWidget {
  const _PickupStatusIcon({
    required this.icon,
    required this.active,
    required this.stopped,
    required this.completed,
  });

  final IconData icon;
  final bool active;
  final bool stopped;
  final bool completed;

  @override
  Widget build(BuildContext context) => Icon(
    icon,
    size: 13,
    color: stopped
        ? GreenLoopColors.red
        : completed
        ? Colors.white
        : active
        ? GreenLoopColors.circleGreen
        : GreenLoopColors.muted,
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 8, color: color, fontWeight: FontWeight.w700),
    ),
  );
}

class _HistoryMessage extends StatelessWidget {
  const _HistoryMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: GreenLoopColors.border),
      borderRadius: BorderRadius.circular(17),
    ),
    child: Column(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
            color: GreenLoopColors.mint,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: GreenLoopColors.circleGreen),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 5),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 10,
            height: 1.45,
            color: GreenLoopColors.muted,
          ),
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onAction,
            icon: Icon(
              icon == Icons.cloud_off_outlined ? Icons.refresh : Icons.add,
              size: 16,
            ),
            label: Text(actionLabel!),
            style: OutlinedButton.styleFrom(
              foregroundColor: GreenLoopColors.circleGreen,
              side: const BorderSide(color: GreenLoopColors.circleGreen),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ],
    ),
  );
}

String _normaliseSlot(String slot) => slot.replaceAll(' WIB', '').trim();

String _displaySlot(String slot) => _normaliseSlot(slot).replaceAll(' - ', '–');

String _formatDateLabel(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${date.day} ${months[date.month - 1]}';
}
