import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/widgets/gl_components.dart';
import '../../../core/widgets/greenloop_widgets.dart';
import '../../../shared/format_labels.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../data/admin_reward_service.dart';
import '../../auth/services/auth_service.dart';
import 'admin_widgets.dart';

/// M35 · Voucher Reward (Admin), dibuka dari Profil Admin.
class AdminVouchersPage extends StatefulWidget {
  const AdminVouchersPage({this.authService, super.key});

  final AuthService? authService;

  @override
  State<AdminVouchersPage> createState() => _AdminVouchersPageState();
}

class _AdminVouchersPageState extends State<AdminVouchersPage> {
  AuthService get _auth => widget.authService ?? defaultAuthService;
  late final AdminRewardService _service = AdminRewardService(_auth);
  List<AdminRewardVoucher> _vouchers = const [];
  final _search = TextEditingController();
  bool _showArchived = false;
  bool _loading = true;
  String? _error;
  final Set<int> _busyIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _service.listVouchers();
      if (!mounted) return;
      setState(() {
        _vouchers = rows;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _openForm([AdminRewardVoucher? voucher]) async {
    final saved = await Navigator.of(context).push<AdminRewardVoucher>(
      MaterialPageRoute(builder: (_) => AdminVoucherFormPage(voucher: voucher)),
    );
    if (saved == null || !mounted) return;
    try {
      await _service.saveVoucher(saved);
      if (!mounted) return;
      _message(
        voucher == null ? 'Voucher ditambahkan.' : 'Voucher diperbarui.',
      );
      await _load();
    } catch (error) {
      if (mounted) _message('Gagal menyimpan voucher: $error');
    }
  }

  Future<void> _toggleArchive(AdminRewardVoucher voucher) async {
    final id = voucher.id;
    if (id == null || _busyIds.contains(id)) return;
    setState(() => _busyIds.add(id));
    try {
      if (voucher.isActive) {
        await _service.archiveVoucher(id);
      } else {
        await _service.saveVoucher(
          AdminRewardVoucher(
            id: id,
            code: voucher.code,
            title: voucher.title,
            kind: voucher.kind,
            valueLabel: voucher.valueLabel,
            audience: voucher.audience,
            minTier: voucher.minTier,
            pointsCost: voucher.pointsCost,
            description: voucher.description,
            minimumSubtotal: voucher.minimumSubtotal,
            validDays: voucher.validDays,
            sortOrder: voucher.sortOrder,
            isActive: true,
          ),
        );
      }
      if (!mounted) return;
      _message(
        voucher.isActive ? 'Voucher diarsipkan.' : 'Voucher diaktifkan.',
      );
      await _load();
    } catch (error) {
      if (mounted) _message('Gagal mengubah status voucher: $error');
    } finally {
      if (mounted) setState(() => _busyIds.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _vouchers.where((v) => v.isActive).length;
    final archived = _vouchers.length - active;
    final query = _search.text.trim().toLowerCase();
    final shown = _vouchers
        .where((v) => v.isActive != _showArchived)
        .where((v) => query.isEmpty || v.title.toLowerCase().contains(query))
        .toList();

    return Scaffold(
      backgroundColor: GreenLoopColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GLScreenHeader(
              title: '\u{1F39F} Voucher Reward',
              subtitle: '$active aktif · $archived diarsipkan',
              showBack: true,
              trailing: AdminSolidIconButton(
                icon: LucideIcons.plus,
                tooltip: 'Tambah voucher',
                onTap: () => _openForm(),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: adminText(
                                12,
                                FontWeight.w400,
                                color: GreenLoopColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextButton.icon(
                              onPressed: _load,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Coba lagi'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                        children: [
                          AdminSearchField(
                            controller: _search,
                            hint: 'Cari voucher...',
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          GLSegmentedControl(
                            labels: const ['Aktif', 'Diarsipkan'],
                            selectedIndex: _showArchived ? 1 : 0,
                            onSelected: (i) =>
                                setState(() => _showArchived = i == 1),
                          ),
                          const SizedBox(height: 12),
                          if (shown.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Text(
                                'Belum ada voucher di sini.',
                                textAlign: TextAlign.center,
                                style: adminText(
                                  12,
                                  FontWeight.w400,
                                  color: GreenLoopColors.textMuted,
                                ),
                              ),
                            ),
                          for (final voucher in shown) ...[
                            _VoucherRow(
                              voucher: voucher,
                              onEdit: () => _openForm(voucher),
                              onArchive: () => _toggleArchive(voucher),
                              busy: _busyIds.contains(voucher.id),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ),
                    ),
            ),
            GLBottomActionBar(
              child: GreenLoopButton(
                label: 'Tambah Voucher',
                onPressed: () => _openForm(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VoucherRow extends StatelessWidget {
  const _VoucherRow({
    required this.voucher,
    required this.onEdit,
    required this.onArchive,
    required this.busy,
  });
  final AdminRewardVoucher voucher;
  final VoidCallback onEdit;
  final VoidCallback onArchive;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: adminCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const GLIconTile(
                icon: LucideIcons.ticket,
                size: 36,
                iconSize: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(voucherTitleLabel(voucher.title), style: adminText(13, FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      '${voucher.kind.summaryLabel} · ${voucher.audience.label} · '
                      '${voucher.minTier == VoucherMinTier.bronze ? '' : 'Level ${voucher.minTier.label} · '}'
                      '${voucher.audience == VoucherAudience.consumer
                          ? 'Min. belanja Rp ${thousands(voucher.minimumSubtotal)} · aktif sampai diarsipkan'
                          : voucher.audience == VoucherAudience.both
                          ? '${thousands(voucher.pointsCost)} poin Mitra · min. Rp ${thousands(voucher.minimumSubtotal)} · ${voucher.validDays} hari'
                          : '${thousands(voucher.pointsCost)} poin · ${voucher.validDays} hari'}',
                      style: adminText(
                        10,
                        FontWeight.w400,
                        color: GreenLoopColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              AdminSmallIconButton(
                icon: LucideIcons.pencil,
                tooltip: 'Ubah',
                onTap: busy ? () {} : onEdit,
              ),
              const SizedBox(width: 2),
              AdminSmallIconButton(
                icon: voucher.isActive
                    ? LucideIcons.archive
                    : LucideIcons.archiveRestore,
                tooltip: voucher.isActive ? 'Arsipkan' : 'Aktifkan lagi',
                color: GreenLoopColors.amber,
                onTap: busy ? () {} : onArchive,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  voucher.code,
                  style: adminText(
                    10,
                    FontWeight.w500,
                    color: GreenLoopColors.green700,
                  ),
                ),
              ),
              voucher.isActive
                  ? const TinyBadge(label: 'Aktif')
                  : const TinyBadge(
                      label: 'Diarsipkan',
                      background: GreenLoopColors.background,
                      foreground: GreenLoopColors.textMuted,
                    ),
            ],
          ),
        ],
      ),
    );
  }
}

/// M36 · Tambah Voucher (juga dipakai untuk ubah voucher).
class AdminVoucherFormPage extends StatefulWidget {
  const AdminVoucherFormPage({this.voucher, super.key});

  final AdminRewardVoucher? voucher;

  @override
  State<AdminVoucherFormPage> createState() => _AdminVoucherFormPageState();
}

class _AdminVoucherFormPageState extends State<AdminVoucherFormPage> {
  late final AdminRewardVoucher? _v = widget.voucher;
  late final _title = TextEditingController(text: _v?.title);
  late final _slug = TextEditingController(text: _v?.code);
  late final _value = TextEditingController(text: _v?.valueLabel);
  late final _cost = TextEditingController(
    text: _v == null ? '' : _v.pointsCost.toString(),
  );
  late final _minimum = TextEditingController(
    text: _v == null || _v.minimumSubtotal == 0
        ? ''
        : _v.minimumSubtotal.toString(),
  );
  late final _days = TextEditingController(text: '${_v?.validDays ?? 30} hari');
  late final _order = TextEditingController(text: _v?.sortOrder.toString());
  late final _description = TextEditingController(text: _v?.description);
  late VoucherKind _kind = _v?.kind ?? VoucherKind.discount;
  late VoucherAudience _audience = _v?.audience ?? VoucherAudience.mitra;
  late VoucherMinTier _minTier = _v?.minTier ?? VoucherMinTier.bronze;
  late bool _active = _v?.isActive ?? true;

  /// Slug ikut judul sampai admin mengubah slug sendiri.
  late bool _slugEdited = _v != null;

  @override
  void initState() {
    super.initState();
    _title.addListener(() {
      if (!_slugEdited) _slug.text = _slugify(_title.text);
    });
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _slug,
      _value,
      _cost,
      _minimum,
      _days,
      _order,
      _description,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _slugify(String text) => text
      .toLowerCase()
      .replaceAll(RegExp(r'rp\s?'), '')
      .replaceAll(RegExp(r'\.000\b'), 'k')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  int _number(TextEditingController c) =>
      int.tryParse(c.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  void _save() {
    final code = _slug.text.trim().toLowerCase();
    final days = _number(_days);
    if (_title.text.trim().isEmpty ||
        !RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(code) ||
        _value.text.trim().isEmpty ||
        (_audience != VoucherAudience.consumer && _number(_cost) <= 0) ||
        (_audience == VoucherAudience.consumer && _number(_cost) != 0) ||
        (_audience != VoucherAudience.mitra && _number(_minimum) <= 0) ||
        (_audience != VoucherAudience.mitra && _kind != VoucherKind.discount) ||
        days <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Periksa judul, kode, nilai, sasaran, minimal belanja/biaya poin, dan masa aktif.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pop(
      AdminRewardVoucher(
        id: _v?.id,
        title: _title.text.trim(),
        code: code,
        kind: _kind,
        audience: _audience,
        minTier: _minTier,
        valueLabel: _value.text.trim(),
        pointsCost: _number(_cost),
        minimumSubtotal: _number(_minimum),
        validDays: days,
        sortOrder: _number(_order),
        description: _description.text.trim(),
        isActive: _active,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GreenLoopColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GLScreenHeader(
              title: _v == null ? 'Tambah Voucher' : 'Ubah Voucher',
              subtitle: 'Isi data voucher, lalu simpan',
              showBack: true,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                children: [
                  AdminFormField(
                    label: 'Judul Voucher',
                    controller: _title,
                    hint: 'Diskon Rp 50.000',
                  ),
                  const SizedBox(height: 12),
                  Focus(
                    onFocusChange: (f) {
                      if (f) _slugEdited = true;
                    },
                    child: AdminFormField(
                      label: 'Kode voucher',
                      controller: _slug,
                      hint: 'diskon-50k',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('Jenis', style: adminText(13, FontWeight.w600)),
                  const SizedBox(height: 12),
                  GLSegmentedControl(
                    labels: [
                      for (final k
                          in (_audience == VoucherAudience.mitra
                              ? VoucherKind.values
                              : const [VoucherKind.discount]))
                        k.label,
                    ],
                    selectedIndex: _audience == VoucherAudience.mitra
                        ? _kind.index
                        : 0,
                    onSelected: (i) => setState(
                      () => _kind = (_audience == VoucherAudience.mitra
                          ? VoucherKind.values
                          : const [VoucherKind.discount])[i],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('Berlaku untuk', style: adminText(13, FontWeight.w600)),
                  const SizedBox(height: 8),
                  GLSegmentedControl(
                    labels: [
                      for (final audience in VoucherAudience.values)
                        audience.label,
                    ],
                    selectedIndex: _audience.index,
                    onSelected: (index) => setState(() {
                      _audience = VoucherAudience.values[index];
                      if (_audience != VoucherAudience.mitra) {
                        _kind = VoucherKind.discount;
                        _minTier = VoucherMinTier.bronze;
                        _cost.clear();
                      }
                    }),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    switch (_audience) {
                      VoucherAudience.mitra => 'Voucher tampil untuk Mitra.',
                      VoucherAudience.consumer =>
                        'Voucher ditujukan untuk Konsumen.',
                      VoucherAudience.both =>
                        'Voucher berlaku untuk Mitra dan Konsumen.',
                    },
                    style: adminText(
                      10,
                      FontWeight.w400,
                      color: GreenLoopColors.textMuted,
                    ),
                  ),
                  if (_audience == VoucherAudience.mitra) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Level minimal Mitra',
                      style: adminText(13, FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    GLSegmentedControl(
                      key: const Key('voucher-min-tier'),
                      labels: [
                        for (final tier in VoucherMinTier.values) tier.label,
                      ],
                      selectedIndex: _minTier.index,
                      onSelected: (index) => setState(
                        () => _minTier = VoucherMinTier.values[index],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AdminFormField(
                          label: 'Nilai potongan',
                          controller: _value,
                          hint: _audience == VoucherAudience.mitra
                              ? 'Rp 50.000 atau 15%'
                              : 'Rp 50.000',
                        ),
                      ),
                      if (_audience != VoucherAudience.consumer) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: AdminFormField(
                            label: 'Biaya Poin Mitra',
                            controller: _cost,
                            icon: LucideIcons.star,
                            keyboardType: TextInputType.number,
                            hint: '900',
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (_audience != VoucherAudience.mitra) ...[
                    const SizedBox(height: 12),
                    AdminFormField(
                      label: 'Minimal Belanja Konsumen (Rp)',
                      controller: _minimum,
                      icon: LucideIcons.shoppingBag,
                      keyboardType: TextInputType.number,
                      hint: '200000',
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Konsumen memakai kode ini di checkout tanpa Waste Points.',
                      style: adminText(
                        10,
                        FontWeight.w400,
                        color: GreenLoopColors.textMuted,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_audience != VoucherAudience.consumer) ...[
                        Expanded(
                          child: AdminFormField(
                            label: 'Masa Aktif Mitra',
                            controller: _days,
                            icon: LucideIcons.calendar,
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: AdminFormField(
                          label: 'Urutan',
                          controller: _order,
                          keyboardType: TextInputType.number,
                          hint: '5',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AdminFormField(
                    label: 'Deskripsi',
                    controller: _description,
                    hint: 'Potongan Rp 50.000 min. belanja Rp 200.000',
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: GreenLoopColors.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Aktifkan voucher',
                                style: adminText(13, FontWeight.w600),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Tampil sesuai sasaran voucher',
                                style: adminText(
                                  10,
                                  FontWeight.w400,
                                  color: GreenLoopColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _active,
                          onChanged: (v) => setState(() => _active = v),
                          activeThumbColor: Colors.white,
                          activeTrackColor: GreenLoopColors.green700,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            GLBottomActionBar(
              child: Row(
                children: [
                  Expanded(
                    child: GreenLoopButton(
                      label: 'Batal',
                      secondary: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GreenLoopButton(
                      label: 'Simpan Voucher',
                      onPressed: _save,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
