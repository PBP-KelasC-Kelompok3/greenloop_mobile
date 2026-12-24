import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/network/api_client.dart';
import '../../../core/widgets/gl_components.dart';
import '../../../core/widgets/greenloop_widgets.dart';
import '../../../shared/dummy/dummy_data.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../../home/presentation/role_navigation_page.dart';
import '../../waste_reward/presentation/widgets/reward_common.dart'
    show formatShortDate;
import '../services/auth_service.dart';
import 'auth_pages.dart';

/// M15 · Kurir Menunggu Verifikasi.
///
/// Tampil setelah kurir mendaftar atau saat login sebelum disetujui admin.
/// Mengambil status persetujuan terbaru langsung dari backend (`GET /api/auth/profile/`).
class CourierPendingPage extends StatefulWidget {
  const CourierPendingPage({
    this.authService,
    this.name,
    this.email,
    this.plateNumber,
    this.vehicleType,
    super.key,
  });

  final AuthService? authService;
  final String? name;
  final String? email;
  final String? plateNumber;
  final String? vehicleType;

  @override
  State<CourierPendingPage> createState() => _CourierPendingPageState();
}

class _CourierPendingPageState extends State<CourierPendingPage> {
  bool _checking = false;
  bool _loggingOut = false;
  String? _statusMessage;

  AuthService get _auth => widget.authService ?? defaultAuthService;

  String _or(String? value, String fallback) =>
      value == null || value.trim().isEmpty ? fallback : value.trim();

  Future<void> _checkApproval() async {
    if (_checking || _loggingOut) return;
    setState(() {
      _checking = true;
      _statusMessage = null;
    });
    try {
      final profile = await _auth.fetchProfile();
      if (!mounted) return;
      if (profile.courierProfile?.isApproved == true) {
        Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (_) =>
                RoleNavigationPage(role: profile.role, authService: _auth),
          ),
          (_) => false,
        );
        return;
      }
      setState(() {
        _statusMessage = 'Akun kurir masih menunggu persetujuan admin.';
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Akun kurir masih menunggu persetujuan admin.'),
          ),
        );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _statusMessage = error.message);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      const msg =
          'Gagal memeriksa status persetujuan. Periksa koneksi lalu coba lagi.';
      setState(() => _statusMessage = msg);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _logout(BuildContext context) async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    final auth = _auth;
    late final String message;
    try {
      message = logoutResultMessage(await auth.logout());
    } catch (_) {
      message = logoutUnconfirmedMessage;
    }
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => WelcomePage(authService: auth, skipSessionCheck: true),
      ),
      (_) => false,
    );
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    final registeredAt = user?.user.dateJoined;
    final rows = [
      (
        'Nama',
        _or(widget.name ?? user?.user.displayName, DummyData.courier.name),
      ),
      (
        'Email',
        _or(widget.email ?? user?.user.email, 'budi.kurir@greenloop.id'),
      ),
      (
        'No. Plat',
        _or(
          widget.plateNumber ?? user?.courierProfile?.plateNumber,
          DummyData.courier.plateNumber,
        ),
      ),
      (
        'Jenis Kendaraan',
        _or(
          widget.vehicleType ?? user?.courierProfile?.vehicleType,
          DummyData.courier.vehicleType,
        ),
      ),
      if (registeredAt != null)
        ('Didaftarkan', formatShortDate(registeredAt, withYear: true)),
    ];

    return Scaffold(
      backgroundColor: GreenLoopColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 60, 20, 16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 76,
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        Container(
                          width: 112,
                          height: 112,
                          decoration: const BoxDecoration(
                            color: GreenLoopColors.green100,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            LucideIcons.hourglass,
                            size: 52,
                            color: GreenLoopColors.green700,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Akun Kurir Sedang Diverifikasi',
                          textAlign: TextAlign.center,
                          style: GreenLoopTypography.style(
                            20,
                            FontWeight.w700,
                            color: GreenLoopColors.green900,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Admin GreenLoop sedang memeriksa data kendaraanmu. Kamu '
                          'bisa mulai menerima tugas penjemputan setelah akun disetujui.',
                          textAlign: TextAlign.center,
                          style: GreenLoopTypography.style(
                            13,
                            FontWeight.w400,
                            color: GreenLoopColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 20),
                        GLCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Data Pendaftaran',
                                      style: GreenLoopTypography.style(
                                        14,
                                        FontWeight.w600,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: GreenLoopColors.amber,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          LucideIcons.clock,
                                          size: 12,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Menunggu Verifikasi',
                                          style: GreenLoopTypography.style(
                                            11,
                                            FontWeight.w600,
                                            color: Colors.white,
                                            height: 1.3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const Divider(
                                height: 1,
                                color: GreenLoopColors.cardBorder,
                              ),
                              for (final (label, value) in rows) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Text(
                                      label,
                                      style: GreenLoopTypography.style(
                                        12,
                                        FontWeight.w400,
                                        color: GreenLoopColors.textMuted,
                                        height: 1.3,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        value,
                                        textAlign: TextAlign.right,
                                        style: GreenLoopTypography.style(
                                          12,
                                          FontWeight.w600,
                                          height: 1.3,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: GreenLoopColors.green100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                LucideIcons.info,
                                size: 18,
                                color: GreenLoopColors.green700,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Kami akan kirim notifikasi begitu admin menyetujui '
                                  'akunmu. Biasanya 1×24 jam.',
                                  style: GreenLoopTypography.style(
                                    12,
                                    FontWeight.w400,
                                    color: GreenLoopColors.green700,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        const SizedBox(height: 16),
                        if (_statusMessage != null) ...[
                          Text(
                            _statusMessage!,
                            textAlign: TextAlign.center,
                            style: GreenLoopTypography.style(
                              12,
                              FontWeight.w500,
                              color: GreenLoopColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        GreenLoopButton(
                          label: _checking
                              ? 'Memeriksa Status...'
                              : 'Cek Status Persetujuan',
                          onPressed: _checking ? null : _checkApproval,
                        ),
                        const SizedBox(height: 10),
                        GreenLoopButton(
                          label: 'Keluar',
                          secondary: true,
                          onPressed: _loggingOut
                              ? null
                              : () => _logout(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
