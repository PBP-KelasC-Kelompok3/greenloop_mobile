import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/navigation/role_guard.dart';
import '../../../core/widgets/gl_components.dart';
import '../../../core/widgets/greenloop_widgets.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../../admin/presentation/admin_catalog_page.dart';
import '../../admin/presentation/admin_courier_page.dart';
import '../../admin/presentation/admin_overview_page.dart';
import '../../admin/presentation/admin_orders_page.dart';
import '../../admin/presentation/admin_profile_page.dart';
import '../../auth/services/auth_service.dart';
import '../../auth/presentation/courier_pending_page.dart';
import '../../admin/presentation/admin_dashboard_page.dart';
import '../../consumer/presentation/consumer_shop_pages.dart';
import '../../consumer/presentation/consumer_profile_page.dart';
import '../../courier/data/courier_service.dart';
import '../../courier/presentation/courier_page.dart';
import '../../courier/presentation/courier_secondary_pages.dart';
import '../../mitra/presentation/mitra_pickup_history_page.dart';
import '../../mitra/presentation/mitra_pickup_page.dart';
import '../../mitra/presentation/mitra_shop_page.dart';
import '../../profile/presentation/profile_pages.dart';
import '../../waste_reward/presentation/waste_reward_page.dart';
import '../../../dashboard_mitra_page.dart';
import '../../auth/data/auth_models.dart' show UserProfile;
import '../../auth/presentation/auth_pages.dart' show WelcomePage;

/// Tab bar mana yang dipakai tiap role (komponen "Mobile / Tab Bar ..." di
/// Figma). Mengembalikan null jika role tidak dikenal (fail-closed).
GLTabRole? tabRoleFor(UserRole role) => switch (role) {
  UserRole.mitra => GLTabRole.mitra,
  UserRole.courier => GLTabRole.kurir,
  UserRole.admin => GLTabRole.admin,
  UserRole.consumer => GLTabRole.konsumen,
  UserRole.unknown => null,
};

/// Shell untuk user yang sudah login, dengan tab bar bawah sesuai role.
class RoleNavigationPage extends StatefulWidget {
  const RoleNavigationPage({
    required this.role,
    this.authService,
    this.initialIndex = 0,
    super.key,
  });

  final UserRole role;
  final AuthService? authService;
  final int initialIndex;

  @override
  State<RoleNavigationPage> createState() => _RoleNavigationPageState();
}

class _RoleNavigationPageState extends State<RoleNavigationPage> {
  late int _selectedIndex = widget.initialIndex;
  bool _showMitraHistory = false;
  bool _showAdminProfile = false;

  GLTabRole? get _tabRole => tabRoleFor(widget.role);

  List<GLTabItem> get _tabs =>
      _tabRole != null ? glTabsByRole[_tabRole!]! : const [];

  void _selectTab(int index) => setState(() {
    _selectedIndex = index;
    _showAdminProfile = false;
  });

  void _selectTabLabel(String label) =>
      _selectTab(_tabs.indexWhere((tab) => tab.label == label));

  void _closeMitraHistory() => setState(() {
    _showMitraHistory = false;
    if (_tabs[_selectedIndex].label == 'Jemput') {
      _selectedIndex = 0;
    }
  });

  /// Tombol Kembali Android mengikuti panah kembali di halaman; dari tab lain
  /// ia ke tab pertama dulu, dan baru dari sana keluar aplikasi.
  void _handleSystemBack() {
    if (_showMitraHistory) {
      _closeMitraHistory();
    } else if (_showAdminProfile) {
      setState(() => _showAdminProfile = false);
    } else {
      _selectTab(0);
    }
  }

  Widget _selectedPage() {
    if (_tabRole == GLTabRole.kurir &&
        widget.authService != null &&
        widget.authService?.currentUser?.courierProfile?.isApproved != true) {
      final user = widget.authService?.currentUser;
      return CourierPendingPage(
        authService: widget.authService,
        name: user?.user.displayName,
        email: user?.user.email,
        plateNumber: user?.courierProfile?.plateNumber,
        vehicleType: user?.courierProfile?.vehicleType,
      );
    }

    if (_tabRole == GLTabRole.admin && _showAdminProfile) {
      return AdminProfilePage(
        authService: widget.authService,
        onBack: () => setState(() => _showAdminProfile = false),
      );
    }

    // Riwayat penjemputan Mitra (halaman Filza) tampil penuh tanpa tab bar.
    if (_tabRole == GLTabRole.mitra && _showMitraHistory) {
      return MitraPickupHistoryPage(
        authService: widget.authService,
        onBack: _closeMitraHistory,
        onCreatePickup: () => setState(() {
          _showMitraHistory = false;
          _selectedIndex = _tabs.indexWhere((t) => t.label == 'Jemput');
        }),
      );
    }

    final label = _tabs[_selectedIndex].label;

    switch ((_tabRole, label)) {
      // --- Mitra (halaman Filza + Waste & Reward) ---------------------------
      case (GLTabRole.mitra, 'Beranda'):
        return DashboardMitraPage(
          authService: widget.authService,
          onCreatePickup: () => _selectTabLabel('Jemput'),
          onShowReward: () => _selectTabLabel('Reward'),
          onShowShop: () => _selectTabLabel('Belanja'),
          onShowHistory: () => setState(() => _showMitraHistory = true),
        );
      case (GLTabRole.mitra, 'Jemput'):
        return MitraPickupPage(
          authService: widget.authService,
          onBack: () => _selectTabLabel('Beranda'),
          onSubmitted: (_) => setState(() => _showMitraHistory = true),
        );
      case (GLTabRole.mitra, 'Reward'):
        return WasteRewardPage(
          authService: widget.authService,
          onOpenCatalog: () => _selectTabLabel('Belanja'),
        );
      case (GLTabRole.mitra, 'Belanja'):
        return MitraShopPage(authService: widget.authService);

      // --- Konsumen (katalog, keranjang, pesanan memakai halaman Filza) -----
      case (GLTabRole.konsumen, 'Katalog'):
        return ConsumerCatalogPage(authService: widget.authService);
      case (GLTabRole.konsumen, 'Keranjang'):
        return ConsumerCartPage(authService: widget.authService);
      case (GLTabRole.konsumen, 'Pesanan'):
        return ConsumerOrdersPage(authService: widget.authService);
      case (GLTabRole.konsumen, 'Beranda'):
        return ConsumerDashboardPage(
          authService: widget.authService,
          onOpenCatalog: () => _selectTabLabel('Katalog'),
          onOpenOrders: () => _selectTabLabel('Pesanan'),
        );
      case (GLTabRole.konsumen, 'Profil'):
        return ConsumerProfilePage(
          authService: widget.authService,
          onOpenOrders: () => _selectTabLabel('Pesanan'),
          onOpenCart: () => _selectTabLabel('Keranjang'),
          onOpenCatalog: () => _selectTabLabel('Katalog'),
        );

      // --- Kurir (halaman Rafata) -------------------------------------------
      case (GLTabRole.kurir, 'Dashboard'):
        return CourierDashboardPage(
          authService: widget.authService,
          onOpenRoute: () => _selectTabLabel('Rute'),
          onOpenHistory: () => _selectTabLabel('Riwayat'),
        );
      case (GLTabRole.kurir, 'Rute'):
        return CourierDashboardPage(
          authService: widget.authService,
          mode: CourierPageMode.route,
        );
      case (GLTabRole.kurir, 'Rekap'):
        return CourierDashboardPage(
          authService: widget.authService,
          mode: CourierPageMode.recap,
        );
      case (GLTabRole.kurir, 'Riwayat'):
        final authService = widget.authService;
        if (authService == null) {
          return const Center(child: Text('Sesi kurir tidak tersedia.'));
        }
        return CourierHistoryPage(
          service: CourierService(
            authService.apiClient,
            authService.currentUser?.courierProfile,
            authService: authService,
          ),
        );
      case (GLTabRole.kurir, 'Profil'):
        return CourierDashboardPage(
          authService: widget.authService,
          mode: CourierPageMode.profile,
        );

      // --- Admin: satu shell, memakai halaman yang terhubung ke backend -----
      case (GLTabRole.admin, 'Beranda'):
        return AdminOverviewPage(
          authService: widget.authService,
          onWaste: () => _selectTabLabel('Pikap'),
          onCouriers: () => _selectTabLabel('Kurir'),
          onCatalog: () => _selectTabLabel('Produk'),
          onOrders: () => _selectTabLabel('Pesanan'),
          onProfile: () => setState(() => _showAdminProfile = true),
        );
      case (GLTabRole.admin, 'Pikap'):
        return AdminDashboardPage(authService: widget.authService);
      case (GLTabRole.admin, 'Kurir'):
        return AdminCourierPage(authService: widget.authService);
      case (GLTabRole.admin, 'Produk'):
        return AdminCatalogPage(authService: widget.authService);
      case (GLTabRole.admin, 'Pesanan'):
        return const AdminOrdersPage();

      // --- Umum -------------------------------------------------------------
      case (_, 'Profil'):
        return ProfilePage(role: widget.role, authService: widget.authService);
      case (_, 'Beranda' || 'Dashboard'):
        return AuthenticatedHomePage(role: widget.role);
      default:
        return ModulePlaceholderPage(
          title: label,
          module: _moduleFor(label),
          icon: _tabs[_selectedIndex].icon,
        );
    }
  }

  /// Nama modul (dan pemiliknya) untuk tab yang belum punya halaman.
  String _moduleFor(String label) => switch (label) {
    'Jemput' || 'Pikap' => 'Mitra & Pickup Scheduling',
    'Belanja' || 'Katalog' || 'Keranjang' || 'Pesanan' => 'E-Commerce',
    'Rute' || 'Rekap' => 'Courier & Route',
    _ => 'GreenLoop',
  };

  @override
  Widget build(BuildContext context) {
    final auth = widget.authService;
    if (auth == null) {
      return _buildShell(context, null);
    }
    return ValueListenableBuilder<UserProfile?>(
      valueListenable: auth.currentUserNotifier,
      builder: (context, currentUser, _) {
        if (currentUser == null) {
          return WelcomePage(authService: auth, skipSessionCheck: true);
        }
        return _buildShell(context, currentUser);
      },
    );
  }

  Widget _buildShell(BuildContext context, UserProfile? listenedUser) {
    // Fail-closed untuk role yang tidak dikenal: tidak boleh masuk ke Consumer shell
    if (widget.role == UserRole.unknown || _tabRole == null) {
      return UnknownRolePage(authService: widget.authService);
    }

    // Navigation guard: Cegah user membuka shell role lain yang bukan haknya
    final currentUser = widget.authService == null ? null : listenedUser;
    if (currentUser != null &&
        currentUser.role != UserRole.unknown &&
        currentUser.role != widget.role) {
      return UnauthorizedAccessPage(
        allowedRoles: {widget.role},
        currentRole: currentUser.role,
        authService: widget.authService,
      );
    }

    return PopScope(
      canPop:
          _selectedIndex == 0 && !_showMitraHistory && !_showAdminProfile,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleSystemBack();
      },
      child: _buildTabs(),
    );
  }

  Widget _buildTabs() {
    // Ajukan Penjemputan dan Riwayat (halaman Filza) punya tombol kembali
    // sendiri dan tampil tanpa tab bar, seperti di main.
    if (_tabRole == GLTabRole.mitra &&
        (_showMitraHistory || _tabs[_selectedIndex].label == 'Jemput')) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final page = _selectedPage();
          if (constraints.maxWidth < GLResponsiveBreakpoints.tablet) {
            return page;
          }
          return ColoredBox(
            color: GreenLoopColors.background,
            child: SizedBox.expand(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: page,
                ),
              ),
            ),
          );
        },
      );
    }
    if (_tabRole == GLTabRole.kurir &&
        widget.authService != null &&
        widget.authService?.currentUser?.courierProfile?.isApproved != true) {
      return _selectedPage();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMitra = _tabRole == GLTabRole.mitra;
        final isConsumer = _tabRole == GLTabRole.konsumen;
        final isAdmin = _tabRole == GLTabRole.admin;
        final isWide =
            constraints.maxWidth >= GLResponsiveBreakpoints.tablet;
        final consumerContentWidth = switch (_tabs[_selectedIndex].label) {
          'Katalog' => 1240.0,
          'Pesanan' => 1020.0,
          'Profil' => 920.0,
          'Keranjang' => 980.0,
          _ => 1040.0,
        };
        final adminContentWidth = switch (_tabs[_selectedIndex].label) {
          'Produk' => 1240.0,
          'Kurir' => 1080.0,
          'Pikap' || 'Pesanan' => 1020.0,
          _ => 1040.0,
        };
        final contentMaxWidth = isMitra
            ? 1120.0
            : isConsumer
            ? consumerContentWidth
            : isAdmin
            ? adminContentWidth
            : 1100.0;
        final useSideNavigation =
            constraints.maxWidth >= GLResponsiveBreakpoints.desktop &&
            _tabRole != GLTabRole.kurir;
        final selectedPage = SafeArea(
          bottom: false,
          child: _selectedPage(),
        );
        final pageBody = isWide && _tabRole != GLTabRole.kurir
            ? SizedBox.expand(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: contentMaxWidth),
                    child: selectedPage,
                  ),
                ),
              )
            : selectedPage;
        final tabBar = GLTabBar(
          role: _tabRole!,
          currentIndex: _selectedIndex,
          onTap: _selectTab,
        );
        return Scaffold(
          backgroundColor: GreenLoopColors.background,
          body: useSideNavigation
              ? Row(
                  children: [
                    GLRoleNavigationRail(
                      role: _tabRole!,
                      currentIndex: _selectedIndex,
                      onTap: _selectTab,
                    ),
                    Expanded(
                      child: SizedBox.expand(
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: contentMaxWidth,
                            ),
                            child: SafeArea(
                              bottom: false,
                              child: _selectedPage(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : pageBody,
          bottomNavigationBar: useSideNavigation
              ? null
              : isWide && _tabRole != GLTabRole.kurir
              ? ColoredBox(
                  color: Colors.white,
                  child: Align(
                    alignment: Alignment.center,
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: tabBar,
                    ),
                  ),
                )
              : tabBar,
        );
      },
    );
  }
}

class AuthenticatedHomePage extends StatelessWidget {
  const AuthenticatedHomePage({required this.role, super.key});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GreenLoopColors.surface,
      appBar: AppBar(title: const GreenLoopLogo(width: 165)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Beranda',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Ruang ${role.label} di GreenLoop',
                style: const TextStyle(
                  color: GreenLoopColors.muted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: GreenLoopColors.deepForest,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.insights_outlined,
                      color: GreenLoopColors.leaf,
                      size: 28,
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Live Impact',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Data dashboard akan ditampilkan setelah API terintegrasi.',
                      style: TextStyle(
                        color: Color(0xFFD8E6DA),
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Halaman sementara untuk tab yang layarnya belum dibangun.
class ModulePlaceholderPage extends StatelessWidget {
  const ModulePlaceholderPage({
    required this.title,
    required this.module,
    this.icon = LucideIcons.hourglass,
    this.showBack = false,
    super.key,
  });

  final String title;
  final String module;
  final IconData icon;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GLScreenHeader(
          title: title,
          subtitle: 'Modul $module',
          showBack: showBack,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GLCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                GLIconTile(icon: icon, size: 56, iconSize: 26),
                const SizedBox(height: 12),
                Text(
                  'Halaman $title sedang dibangun',
                  textAlign: TextAlign.center,
                  style: GreenLoopTypography.style(15, FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tampilan mengikuti Figma GreenLoop Mobile dan akan '
                  'dihubungkan ke API oleh pemilik modul.',
                  textAlign: TextAlign.center,
                  style: GreenLoopTypography.style(
                    12,
                    FontWeight.w400,
                    color: GreenLoopColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
