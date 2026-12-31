import 'package:flutter/material.dart';

import '../../../shared/theme/greenloop_theme.dart';
import '../../auth/presentation/auth_pages.dart';
import '../../auth/services/auth_service.dart';
import '../data/admin_management_service.dart';
import '../data/admin_pickup_service.dart';
import 'admin_profile_page.dart';
import 'admin_vouchers_page.dart';
import 'admin_widgets.dart';

/// Dashboard Admin utama yang terhubung dengan data operasional.
class AdminOverviewPage extends StatefulWidget {
  const AdminOverviewPage({
    this.authService,
    this.onWaste,
    this.onCouriers,
    this.onCatalog,
    this.onOrders,
    this.onProfile,
    super.key,
  });

  final AuthService? authService;
  final VoidCallback? onWaste;
  final VoidCallback? onCouriers;
  final VoidCallback? onCatalog;
  final VoidCallback? onOrders;
  final VoidCallback? onProfile;

  @override
  State<AdminOverviewPage> createState() => _AdminOverviewPageState();
}

class _AdminOverviewPageState extends State<AdminOverviewPage> {
  int? _pendingPickups;
  int? _waitingCouriers;
  int? _newCouriers;
  int? _paidOrders;
  bool _loading = true;

  AuthService get _auth => widget.authService ?? defaultAuthService;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final management = AdminManagementService(_auth);
    final pickupService = AdminPickupService(_auth);
    final results = await Future.wait<Object?>([
      _safe(() => pickupService.list()),
      _safe(() => management.couriers()),
      _safe(() => management.orders()),
    ]);
    if (!mounted) return;

    final pickups = results[0] as List<AdminPickupItem>?;
    final couriers = results[1] as List<AdminCourierItem>?;
    final orders = results[2] as List<AdminShopOrder>?;
    setState(() {
      _pendingPickups = pickups
          ?.where((item) => item.status == 'PENDING')
          .length;
      _waitingCouriers = pickups
          ?.where((item) => item.status == 'APPROVED')
          .length;
      _newCouriers = couriers?.where((item) => !item.isApproved).length;
      _paidOrders = orders
          ?.where((order) => order.paymentStatus == 'PAID')
          .length;
      _loading = false;
    });
  }

  Future<List<T>?> _safe<T>(Future<List<T>> Function() request) async {
    try {
      return await request();
    } catch (_) {
      return null;
    }
  }

  Future<void> _logout() async {
    late final String message;
    try {
      message = logoutResultMessage(await _auth.logout());
    } catch (_) {
      message = logoutUnconfirmedMessage;
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => LoginPage(authService: _auth)),
      (_) => false,
    );
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  void _openProfile() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminProfilePage(
          authService: _auth,
          onBack: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  void _openVouchers() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminVouchersPage(authService: _auth),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final adminName = _auth.currentUser?.user.displayName.trim();
    final greetingName = adminName == null || adminName.isEmpty
        ? 'Admin GreenLoop'
        : adminName;

    return Scaffold(
      backgroundColor: GreenLoopColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 68,
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Beranda Admin', style: TextStyle(fontSize: 19)),
            const SizedBox(height: 2),
            Text(
              _auth.currentUser?.isDemo ?? false
                  ? 'Mode Demo Aktif'
                  : 'Area Layanan: Kota Depok',
              style: const TextStyle(
                fontSize: 12,
                color: GreenLoopColors.muted,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Perbarui ringkasan',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded, size: 21),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
          children: [
            _welcomeCard(name: greetingName, onVerify: widget.onWaste),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 760 ? 4 : 2;
                return GridView.count(
                  crossAxisCount: columns,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 9,
                  crossAxisSpacing: 9,
                  childAspectRatio: columns == 4 ? 1.65 : 1.38,
                  children: [
                    _DashboardMetric(
                      count: _pendingPickups,
                      loading: _loading,
                      label: 'Menunggu Verifikasi',
                      icon: Icons.photo_camera_outlined,
                      color: const Color(0xFFE9A73B),
                      onTap: widget.onWaste,
                    ),
                    _DashboardMetric(
                      count: _waitingCouriers,
                      loading: _loading,
                      label: 'Menunggu Kurir',
                      icon: Icons.local_shipping_outlined,
                      color: GreenLoopColors.blue,
                      onTap: widget.onWaste,
                    ),
                    _DashboardMetric(
                      count: _newCouriers,
                      loading: _loading,
                      label: 'Kurir Baru',
                      icon: Icons.person_outline_rounded,
                      color: GreenLoopColors.forest2,
                      onTap: widget.onCouriers,
                    ),
                    _DashboardMetric(
                      count: _paidOrders,
                      loading: _loading,
                      label: 'Pesanan Dibayar',
                      icon: Icons.format_list_bulleted_rounded,
                      color: GreenLoopColors.forest2,
                      onTap: widget.onOrders,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            const Padding(
              padding: EdgeInsets.only(left: 1, bottom: 7),
              child: Text(
                'Lainnya',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: GreenLoopColors.muted,
                ),
              ),
            ),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: GreenLoopColors.border),
              ),
              child: Column(
                children: [
                  _DashboardAction(
                    icon: Icons.confirmation_num_outlined,
                    title: 'Voucher Reward',
                    onTap: _openVouchers,
                  ),
                  const Divider(height: 1, indent: 48),
                  _DashboardAction(
                    icon: Icons.person_outline_rounded,
                    title: 'Profil Admin',
                    onTap: widget.onProfile ?? _openProfile,
                  ),
                  const Divider(height: 1, indent: 48),
                  _DashboardAction(
                    icon: Icons.logout_rounded,
                    title: 'Keluar',
                    danger: true,
                    onTap: _logout,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _welcomeCard({required String name, required VoidCallback? onVerify}) {
    final pending = _pendingPickups;
    final newCouriers = _newCouriers;
    final summary = _loading
        ? 'Memuat ringkasan operasional...'
        : pending == null || newCouriers == null
        ? 'Ringkasan belum dapat dimuat. Tarik layar ke bawah untuk mencoba lagi.'
        : pending == 0 && newCouriers == 0
        ? 'Semua foto limbah dan pendaftar kurir sudah diperiksa.'
        : pending == 0
        ? 'Ada $newCouriers pendaftar kurir baru.'
        : newCouriers == 0
        ? 'Ada $pending foto limbah menunggu verifikasi.'
        : 'Ada $pending foto limbah menunggu verifikasi dan $newCouriers pendaftar kurir baru.';

    // Tombol membuka halaman yang disebut di ringkasan.
    final courierFirst = pending == 0 && (newCouriers ?? 0) > 0;

    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: GreenLoopColors.deepForest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        // Hiasan boleh melewati padding; kartu yang memotong tepinya.
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -42,
            top: -60,
            child: Container(
              width: 142,
              height: 142,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: .055),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Halo, $name',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const AdminFloatingEmoji(emoji: '\u{1F44B}', size: 19),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                summary,
                style: const TextStyle(
                  color: Color(0xFFD8E6DA),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 34,
                child: FilledButton(
                  onPressed: courierFirst ? widget.onCouriers : onVerify,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    backgroundColor: GreenLoopColors.lime,
                    foregroundColor: GreenLoopColors.deepForest,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        courierFirst
                            ? 'Lihat Pendaftar'
                            : pending == 0
                            ? 'Lihat Penjemputan'
                            : 'Verifikasi Sekarang',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Icon(Icons.chevron_right, size: 17),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DashboardMetric extends StatelessWidget {
  const _DashboardMetric({
    required this.count,
    required this.loading,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final int? count;
  final bool loading;
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(13),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: GreenLoopColors.border),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 29,
              height: 29,
              decoration: BoxDecoration(
                color: color.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(icon, color: color.withValues(alpha: .42), size: 17),
                  AdminFloatingEmoji(
                    emoji: adminEmojiForStatus(label),
                    size: 14,
                    amplitude: 2,
                  ),
                ],
              ),
            ),
            const Spacer(),
            Text(
              loading ? '…' : count?.toString() ?? '—',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: GreenLoopColors.muted,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DashboardAction extends StatelessWidget {
  const _DashboardAction({
    required this.icon,
    required this.title,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: ListTile(
      dense: false,
      visualDensity: const VisualDensity(vertical: -2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      onTap: onTap,
      leading: Container(
        width: 29,
        height: 29,
        decoration: BoxDecoration(
          color: danger ? GreenLoopColors.red : GreenLoopColors.green100,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Icon(
          icon,
          size: 17,
          color: danger ? Colors.white : GreenLoopColors.forest2,
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: danger ? GreenLoopColors.red : GreenLoopColors.ink,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right,
        size: 17,
        color: danger ? GreenLoopColors.red : GreenLoopColors.muted,
      ),
    ),
  );
}
