import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../features/auth/data/auth_models.dart';
import '../../features/auth/presentation/auth_pages.dart';
import '../../features/auth/services/auth_service.dart';
import '../../features/home/presentation/role_navigation_page.dart';
import '../../shared/theme/greenloop_theme.dart';
import '../widgets/gl_components.dart';
import '../widgets/greenloop_widgets.dart';

/// Navigation guard untuk membatasi akses widget atau halaman berdasarkan role user.
///
/// Jika user tidak memiliki role yang diizinkan, guard akan menampilkan
/// [UnauthorizedAccessPage] secara aman (fail-closed).
class RoleGuard extends StatelessWidget {
  const RoleGuard({
    required this.allowedRoles,
    required this.child,
    this.authService,
    this.fallback,
    super.key,
  });

  /// Guard khusus untuk role Admin.
  factory RoleGuard.admin({
    required Widget child,
    AuthService? authService,
    Widget? fallback,
    Key? key,
  }) =>
      RoleGuard(
        key: key,
        allowedRoles: const {UserRole.admin},
        authService: authService,
        fallback: fallback,
        child: child,
      );

  /// Guard khusus untuk role Mitra.
  factory RoleGuard.mitra({
    required Widget child,
    AuthService? authService,
    Widget? fallback,
    Key? key,
  }) =>
      RoleGuard(
        key: key,
        allowedRoles: const {UserRole.mitra},
        authService: authService,
        fallback: fallback,
        child: child,
      );

  /// Guard khusus untuk role Courier.
  factory RoleGuard.courier({
    required Widget child,
    AuthService? authService,
    Widget? fallback,
    Key? key,
  }) =>
      RoleGuard(
        key: key,
        allowedRoles: const {UserRole.courier},
        authService: authService,
        fallback: fallback,
        child: child,
      );

  /// Guard khusus untuk role Consumer.
  factory RoleGuard.consumer({
    required Widget child,
    AuthService? authService,
    Widget? fallback,
    Key? key,
  }) =>
      RoleGuard(
        key: key,
        allowedRoles: const {UserRole.consumer},
        authService: authService,
        fallback: fallback,
        child: child,
      );

  /// Guard khusus untuk role Consumer dan Mitra (misal: fitur e-commerce).
  factory RoleGuard.consumerOrMitra({
    required Widget child,
    AuthService? authService,
    Widget? fallback,
    Key? key,
  }) =>
      RoleGuard(
        key: key,
        allowedRoles: const {UserRole.consumer, UserRole.mitra},
        authService: authService,
        fallback: fallback,
        child: child,
      );

  final Set<UserRole> allowedRoles;
  final Widget child;
  final AuthService? authService;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final effectiveAuth = authService ?? defaultAuthService;
    final user = effectiveAuth.currentUser;
    final currentRole = user?.role;

    // Fail-closed: Jika user belum login atau role tidak termasuk dalam allowedRoles
    if (currentRole == null || !allowedRoles.contains(currentRole)) {
      return fallback ??
          UnauthorizedAccessPage(
            allowedRoles: allowedRoles,
            currentRole: currentRole,
            authService: effectiveAuth,
          );
    }

    return child;
  }
}

/// Halaman fallback yang ditampilkan ketika user mencoba membuka halaman role lain.
class UnauthorizedAccessPage extends StatelessWidget {
  const UnauthorizedAccessPage({
    required this.allowedRoles,
    this.currentRole,
    this.authService,
    super.key,
  });

  final Set<UserRole> allowedRoles;
  final UserRole? currentRole;
  final AuthService? authService;

  @override
  Widget build(BuildContext context) {
    final allowedNames = allowedRoles.map((r) => r.label).join(', ');
    final currentName = currentRole != null && currentRole != UserRole.unknown
        ? currentRole!.label
        : 'Tidak Teridentifikasi';

    return Scaffold(
      backgroundColor: GreenLoopColors.background,
      appBar: AppBar(
        title: const Text('Akses Ditolak'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(
                    color: GreenLoopColors.red100,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(
                      LucideIcons.shieldAlert,
                      size: 36,
                      color: GreenLoopColors.red,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Akses Dibatasi',
                  style: GreenLoopTypography.style(20, FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Halaman ini memerlukan hak akses role $allowedNames.\nPeran akun Anda saat ini: $currentName.',
                  textAlign: TextAlign.center,
                  style: GreenLoopTypography.style(
                    14,
                    FontWeight.w400,
                    color: GreenLoopColors.textMuted,
                  ),
                ),
                const SizedBox(height: 32),
                if (currentRole != null && currentRole != UserRole.unknown) ...[
                  SizedBox(
                    width: double.infinity,
                    child: GreenLoopButton(
                      label: 'Ke Dashboard Saya',
                      icon: LucideIcons.home,
                      onPressed: () {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute<void>(
                            builder: (_) => RoleNavigationPage(
                              role: currentRole!,
                              authService: authService,
                            ),
                          ),
                          (route) => false,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                SizedBox(
                  width: double.infinity,
                  child: GreenLoopButton(
                    label: 'Kembali',
                    secondary: true,
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      } else if (currentRole != null &&
                          currentRole != UserRole.unknown) {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute<void>(
                            builder: (_) => RoleNavigationPage(
                              role: currentRole!,
                              authService: authService,
                            ),
                          ),
                          (route) => false,
                        );
                      } else {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                WelcomePage(authService: authService),
                          ),
                          (route) => false,
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Halaman fallback fail-closed saat role tidak dikenal atau respons backend
/// mengembalikan role yang tidak terdaftar di sistem.
class UnknownRolePage extends StatefulWidget {
  const UnknownRolePage({this.authService, super.key});

  final AuthService? authService;

  @override
  State<UnknownRolePage> createState() => _UnknownRolePageState();
}

class _UnknownRolePageState extends State<UnknownRolePage> {
  bool _isRefreshing = false;
  String? _errorMessage;

  AuthService get _effectiveAuth => widget.authService ?? defaultAuthService;

  Future<void> _refreshSession() async {
    if (_isRefreshing) return;
    setState(() {
      _isRefreshing = true;
      _errorMessage = null;
    });

    try {
      final updatedProfile = await _effectiveAuth.fetchProfile();
      if (!mounted) return;

      if (updatedProfile.role != UserRole.unknown) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (_) => RoleNavigationPage(
              role: updatedProfile.role,
              authService: _effectiveAuth,
            ),
          ),
          (route) => false,
        );
      } else {
        setState(() {
          _errorMessage =
              'Peran akun masih belum dikenali oleh backend. Hubungi admin sistem.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal memuat ulang sesi: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Future<void> _logout() async {
    await _effectiveAuth.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => WelcomePage(authService: _effectiveAuth),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GreenLoopColors.background,
      appBar: AppBar(
        title: const Text('Status Akun'),
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(
                    color: GreenLoopColors.amber100,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(
                      LucideIcons.userX,
                      size: 36,
                      color: GreenLoopColors.amber,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Peran Pengguna Tidak Dikenal',
                  style: GreenLoopTypography.style(20, FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  'Akun Anda belum memiliki peran sistem yang valid atau sesi Anda memerlukan sinkronisasi ulang. Sesuai kebijakan keamanan, akses ke fitur sistem ditutup sampai peran terverifikasi.',
                  textAlign: TextAlign.center,
                  style: GreenLoopTypography.style(
                    14,
                    FontWeight.w400,
                    color: GreenLoopColors.textMuted,
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: GreenLoopColors.red100,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: GreenLoopTypography.style(
                        12,
                        FontWeight.w500,
                        color: GreenLoopColors.red,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: GreenLoopButton(
                    label: _isRefreshing ? 'Memperbarui...' : 'Perbarui Sesi',
                    icon: LucideIcons.refreshCw,
                    isLoading: _isRefreshing,
                    onPressed: _refreshSession,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: GreenLoopButton(
                    label: 'Keluar Akun',
                    secondary: true,
                    icon: LucideIcons.logOut,
                    onPressed: _logout,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

