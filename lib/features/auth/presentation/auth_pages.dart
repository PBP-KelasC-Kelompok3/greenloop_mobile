import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/network/api_client.dart';
import '../../../core/widgets/gl_components.dart';
import '../../../core/widgets/greenloop_widgets.dart';
import '../../../shared/dummy/dummy_data.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../../consumer/presentation/consumer_shop_pages.dart';
import '../../home/presentation/demo_login.dart';
import '../../home/presentation/role_navigation_page.dart';
import '../../impact/data/live_impact_service.dart';
import '../data/auth_models.dart';
import '../services/auth_service.dart';
import 'courier_pending_page.dart';

/// Consistent feedback for every screen that exits an authenticated flow.
String logoutResultMessage(LogoutResult result) {
  if (result.browserManagedCookie) {
    return result.serverSucceeded
        ? 'Logout berhasil. Cookie HttpOnly dikelola oleh browser.'
        : 'Server logout gagal; cookie HttpOnly dikelola browser dan belum dikonfirmasi terhapus.';
  }

  if (result.status == LogoutStatus.storageFailure) {
    return result.serverSucceeded
        ? 'Server logout berhasil, tetapi sesi tersimpan gagal dihapus dari perangkat.'
        : 'Server logout dan penghapusan sesi tersimpan gagal; sesi mungkin pulih saat aplikasi dibuka lagi.';
  }

  return result.serverSucceeded
      ? 'Logout berhasil. Sesi lokal dihapus dari perangkat.'
      : 'Sesi lokal dihapus, tetapi server belum mengonfirmasi logout.';
}

const logoutUnconfirmedMessage =
    'Logout tidak dapat dikonfirmasi. Periksa koneksi dan coba lagi.';

enum PublicRegistrationRole { consumer, mitra, courier }

extension PublicRegistrationRoleLabel on PublicRegistrationRole {
  String get label => switch (this) {
    PublicRegistrationRole.consumer => 'Konsumen',
    PublicRegistrationRole.mitra => 'Mitra B2B',
    PublicRegistrationRole.courier => 'Kurir',
  };

  /// Label pendek untuk tombol "Daftar sebagai ...".
  String get shortLabel => switch (this) {
    PublicRegistrationRole.consumer => 'Konsumen',
    PublicRegistrationRole.mitra => 'Mitra',
    PublicRegistrationRole.courier => 'Kurir',
  };

  String get description => switch (this) {
    PublicRegistrationRole.consumer => 'Belanja sabun',
    PublicRegistrationRole.mitra => 'Kafe / hotel',
    PublicRegistrationRole.courier => 'Jemput limbah',
  };

  IconData get icon => switch (this) {
    PublicRegistrationRole.consumer => LucideIcons.shoppingCart,
    PublicRegistrationRole.mitra => LucideIcons.building2,
    PublicRegistrationRole.courier => LucideIcons.truck,
  };

  String get backendValue => switch (this) {
    PublicRegistrationRole.consumer => 'consumer',
    PublicRegistrationRole.mitra => 'mitra',
    PublicRegistrationRole.courier => 'courier',
  };
}

TextStyle _text(
  double size,
  FontWeight weight, {
  Color color = GreenLoopColors.textInk,
  double height = 1.5,
}) => GreenLoopTypography.style(size, weight, color: color, height: height);

const _authWideLayoutBreakpoint = 720.0;

// =====================================================
// WELCOME / ONBOARDING - M01
// =====================================================

class WelcomePage extends StatefulWidget {
  const WelcomePage({
    this.authService,
    this.skipSessionCheck = false,
    super.key,
  });

  final AuthService? authService;
  final bool skipSessionCheck;

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  AuthService get _effectiveAuth => widget.authService ?? defaultAuthService;
  bool _sessionUnavailable = false;
  bool _sessionCleanupFailed = false;
  bool _sessionCheckInProgress = false;
  LiveImpactData? _impactData;
  bool _impactLoading = true;
  String? _impactError;

  @override
  void initState() {
    super.initState();
    _loadImpact();
    if (!widget.skipSessionCheck) {
      _restoreSession();
    }
  }

  Future<void> _loadImpact() async {
    setState(() {
      _impactLoading = true;
      _impactError = null;
    });
    try {
      final data = await LiveImpactService(apiClient: _effectiveAuth.apiClient)
          .fetch();
      if (!mounted) return;
      setState(() {
        _impactData = data;
        _impactLoading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _impactError = error.message;
        _impactLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _impactError = 'Statistik dampak belum dapat dimuat.';
        _impactLoading = false;
      });
    }
  }

  Future<void> _restoreSession() async {
    if (_sessionCheckInProgress) return;
    setState(() => _sessionCheckInProgress = true);
    try {
      final result = await _effectiveAuth.checkSession(
        force: _sessionUnavailable || _sessionCleanupFailed,
      );
      if (!mounted) return;
      if (result.isAuthenticated && result.profile != null) {
        final navigator = Navigator.of(context);
        navigator.pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => RoleNavigationPage(
              role: result.profile!.role,
              authService: _effectiveAuth,
            ),
          ),
        );
      } else {
        setState(() {
          _sessionUnavailable = result.status == SessionCheckStatus.unavailable;
          _sessionCleanupFailed =
              result.status == SessionCheckStatus.storageCleanupFailed;
        });
      }
    } finally {
      if (mounted) setState(() => _sessionCheckInProgress = false);
    }
  }

  void _openRegister() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RegisterPage(
          authService: _effectiveAuth,
          initialRole: PublicRegistrationRole.mitra,
        ),
      ),
    );
  }

  void _openLogin() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LoginPage(authService: _effectiveAuth),
      ),
    );
  }

  void _openCatalog() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PublicCatalogPage(authService: _effectiveAuth),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final isDesktop = width >= GLResponsiveBreakpoints.desktop;
      final isTablet = width >= GLResponsiveBreakpoints.tablet && !isDesktop;
      final content = _welcomeHeroContent(
        isDesktop: isDesktop,
        isMobile: !isTablet && !isDesktop,
      );

      if (isDesktop) {
        return Scaffold(
          backgroundColor: GreenLoopColors.surface,
          body: SafeArea(
            child: SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1360),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Column(
                      children: [
                        _WelcomeNavigation(
                          onHome: () => _scrollTo(_homeSectionKey),
                          onImpact: () => _scrollTo(_impactSectionKey),
                          onHowItWorks: () => _scrollTo(_howItWorksKey),
                          onCatalog: _openCatalog,
                          onLogin: _openLogin,
                          onRegister: _openRegister,
                        ),
                        Container(
                          key: _homeSectionKey,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 64,
                            vertical: 52,
                          ),
                          decoration: BoxDecoration(
                            color: GreenLoopColors.green900,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            children: [
                              Expanded(flex: 11, child: content),
                              const SizedBox(width: 36),
                              const Expanded(flex: 9, child: _OnboardingHero()),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        _WelcomeRoleCards(key: _howItWorksKey),
                        const SizedBox(height: 48),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      return Scaffold(
        backgroundColor: GreenLoopColors.green900,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isTablet ? 900 : 430),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  isTablet ? 32 : 24,
                  isTablet ? 28 : 12,
                  isTablet ? 32 : 24,
                  24,
                ),
                child: isTablet
                    ? Column(
                        children: [
                          Row(
                            children: [
                              const Expanded(child: _OnboardingHero()),
                              const SizedBox(width: 24),
                              Expanded(child: content),
                            ],
                          ),
                          const SizedBox(height: 24),
                          _WelcomeRoleCards(key: _howItWorksKey),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _OnboardingHero(),
                          const SizedBox(height: 14),
                          content,
                        ],
                      ),
              ),
            ),
          ),
        ),
      );
    },
  );

  final _impactSectionKey = GlobalKey();
  final _homeSectionKey = GlobalKey();
  final _howItWorksKey = GlobalKey();

  void _scrollTo(GlobalKey key) {
    final targetContext = key.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  Widget _welcomeHeroContent({
    required bool isDesktop,
    required bool isMobile,
  }) {
    final textColor = Colors.white;
    final data = _impactData;
    final stats = <(String, String)>[
      (
        _impactLoading
            ? '...'
            : data == null
            ? '—'
            : '${formatImpactNumber(data.totalWasteKg)} kg',
        'limbah diselamatkan',
      ),
      (
        _impactLoading
            ? '...'
            : data == null
            ? '—'
            : '${data.partnerCount}',
        'mitra aktif',
      ),
      (
        _impactLoading
            ? '...'
            : data == null
            ? '—'
            : '${formatImpactNumber(data.carbonReductionKg)} kg',
        'CO2e dicegah',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_sessionUnavailable || _sessionCleanupFailed) ...[
          _WelcomeSessionNotice(
            message: _sessionCleanupFailed
                ? 'Sesi lama mungkin masih tersimpan di perangkat. Coba periksa lagi atau masuk kembali.'
                : 'Sesi belum dapat diperiksa. Periksa koneksi lalu coba lagi.',
            onRetry: _restoreSession,
          ),
          const SizedBox(height: 16),
        ],
        _PilotBadge(),
        const SizedBox(height: 16),
        Text(
          'Ubah Limbah Organik Jadi Sabun yang Bermakna',
          style: _text(
            isDesktop ? 46 : 34,
            FontWeight.w700,
            color: textColor,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'GreenLoop menghubungkan penjemputan limbah organik kafe & hotel '
          'dengan toko sabun eco-enzyme — satu platform, satu siklus tertutup.',
          style: _text(
            isDesktop ? 16 : 14,
            FontWeight.w400,
            color: const Color(0xFFD3E6D9),
          ),
        ),
        const SizedBox(height: 24),
        if (isMobile) ...[
          GreenLoopButton(
            label: 'Daftar Akun',
            light: true,
            onPressed: _openRegister,
          ),
          const SizedBox(height: 12),
          GreenLoopButton(
            label: 'Masuk',
            secondary: true,
            light: true,
            onPressed: _openLogin,
          ),
          const SizedBox(height: 12),
          Center(
            child: GestureDetector(
              onTap: _openCatalog,
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Mau belanja aja? '),
                    TextSpan(
                      text: 'Lihat Katalog',
                      style: _text(
                        12,
                        FontWeight.w600,
                        color: GreenLoopColors.lime,
                      ),
                    ),
                  ],
                ),
                style: _text(12, FontWeight.w400, color: Colors.white),
              ),
            ),
          ),
        ] else ...[
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _WelcomeAction(
                label: 'Belanja Produk',
                primary: true,
                onPressed: _openCatalog,
              ),
              _WelcomeAction(
                label: 'Jadwalkan Penjemputan',
                onPressed: _openRegister,
              ),
            ],
          ),
        ],
        const SizedBox(height: 30),
        Wrap(
          key: _impactSectionKey,
          spacing: 24,
          runSpacing: 16,
          children: [
            for (final (value, label) in stats)
              _ImpactStat(value: value, label: label),
          ],
        ),
        if (_impactError != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  _impactError!,
                  style: _text(12, FontWeight.w400, color: Colors.white70),
                ),
              ),
              TextButton(
                onPressed: _loadImpact,
                style: TextButton.styleFrom(
                  foregroundColor: GreenLoopColors.lime,
                ),
                child: const Text('Muat ulang'),
              ),
            ],
          ),
        ],
        if (!isDesktop && !isMobile) ...[
          const SizedBox(height: 20),
          GreenLoopButton(
            label: 'Masuk',
            secondary: true,
            light: true,
            onPressed: _openLogin,
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: _openRegister,
              style: TextButton.styleFrom(
                foregroundColor: GreenLoopColors.lime,
              ),
              child: const Text('Sudah bergabung? Daftar akun'),
            ),
          ),
        ],
      ],
    );
  }
}

class _PilotBadge extends StatelessWidget {
  const _PilotBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: GreenLoopColors.lime,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          LucideIcons.mapPin,
          size: 14,
          color: GreenLoopColors.green900,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Pilot Project · Kota Depok',
            softWrap: true,
            style: _text(12, FontWeight.w600, color: GreenLoopColors.green900),
          ),
        ),
      ],
    ),
  );
}

class _WelcomeAction extends StatelessWidget {
  const _WelcomeAction({
    required this.label,
    required this.onPressed,
    this.primary = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onPressed,
    icon: Icon(
      primary ? LucideIcons.shoppingCart : LucideIcons.calendarDays,
      size: 18,
    ),
    label: Text(label),
    style: FilledButton.styleFrom(
      foregroundColor: primary ? GreenLoopColors.green900 : Colors.white,
      backgroundColor: primary
          ? GreenLoopColors.lime
          : GreenLoopColors.green900,
      minimumSize: const Size(0, 52),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

class _WelcomeSessionNotice extends StatelessWidget {
  const _WelcomeSessionNotice({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            message,
            style: _text(12, FontWeight.w500, color: Colors.white),
          ),
        ),
        TextButton(
          onPressed: onRetry,
          style: TextButton.styleFrom(foregroundColor: GreenLoopColors.lime),
          child: const Text('Coba lagi'),
        ),
      ],
    ),
  );
}

class _WelcomeNavigation extends StatelessWidget {
  const _WelcomeNavigation({
    required this.onHome,
    required this.onImpact,
    required this.onHowItWorks,
    required this.onCatalog,
    required this.onLogin,
    required this.onRegister,
  });

  final VoidCallback onHome;
  final VoidCallback onImpact;
  final VoidCallback onHowItWorks;
  final VoidCallback onCatalog;
  final VoidCallback onLogin;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 1200;
      final destinations = <(String, VoidCallback)>[
        ('Beranda', onHome),
        ('Dampak', onImpact),
        ('Cara Kerja', onHowItWorks),
        ('Katalog', onCatalog),
      ];
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Row(
          children: [
            GreenLoopLogo(width: compact ? 150 : 192),
            const Spacer(),
            if (compact)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: onHowItWorks,
                    child: const Text('Cara Kerja'),
                  ),
                  PopupMenuButton<VoidCallback>(
                    tooltip: 'Navigasi',
                    icon: const Icon(Icons.menu_rounded),
                    onSelected: (navigate) => navigate(),
                    itemBuilder: (context) => [
                      for (final destination in destinations.where(
                        (item) => item.$1 != 'Cara Kerja',
                      ))
                        PopupMenuItem(
                          value: destination.$2,
                          child: Text(destination.$1),
                        ),
                    ],
                  ),
                ],
              )
            else ...[
              for (final (label, navigate) in destinations)
                TextButton(onPressed: navigate, child: Text(label)),
            ],
            if (compact) const SizedBox(width: 4),
            OutlinedButton(onPressed: onLogin, child: const Text('Masuk')),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: onRegister,
              style: FilledButton.styleFrom(
                backgroundColor: GreenLoopColors.forest2,
                foregroundColor: Colors.white,
              ),
              child: const Text('Daftar'),
            ),
          ],
        ),
      );
    },
  );
}

class _WelcomeRoleCards extends StatelessWidget {
  const _WelcomeRoleCards({super.key});

  static const _roles = <(IconData, String, String)>[
    (
      LucideIcons.building2,
      'Mitra B2B (Kafe & Hotel)',
      'Jadwalkan pikap limbah dan kumpulkan Waste Points.',
    ),
    (
      LucideIcons.truck,
      'Kurir Lapangan',
      'Jalankan penjemputan dan catat berat limbah.',
    ),
    (
      LucideIcons.shoppingCart,
      'Konsumen Urban',
      'Belanja produk eco-enzyme dan lihat dampak nyatanya.',
    ),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final cards = [
        for (final (icon, title, description) in _roles)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: GreenLoopColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: GreenLoopColors.green700, size: 24),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: _text(
                    15,
                    FontWeight.w700,
                    color: GreenLoopColors.green900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: _text(
                    13,
                    FontWeight.w400,
                    color: GreenLoopColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
      ];

      if (constraints.maxWidth < 700) {
        return Column(
          children: [
            for (var i = 0; i < _roles.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: cards[i]),
            ],
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(width: 16),
            Expanded(child: cards[i]),
          ],
        ],
      );
    },
  );
}

class _WebsiteAuthBrandPanel extends StatelessWidget {
  const _WebsiteAuthBrandPanel({
    required this.title,
    required this.description,
    this.checklist = const [],
    this.compact = false,
  });

  final String title;
  final String description;
  final List<String> checklist;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        color: GreenLoopColors.green900,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Row(
              children: [
                const GreenLoopLogo(light: true, width: 150),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: _text(
                          19,
                          FontWeight.w700,
                          color: Colors.white,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: _text(
                          12,
                          FontWeight.w400,
                          color: const Color(0xFFD3E6D9),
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

    return Container(
      width: double.infinity,
      height: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: (MediaQuery.sizeOf(context).width * .045).clamp(32, 64),
        vertical: 48,
      ),
      decoration: const BoxDecoration(
        color: GreenLoopColors.green900,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [GreenLoopColors.green900, GreenLoopColors.forest2],
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: -150,
            right: -180,
            child: Container(
              width: 420,
              height: 420,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: .04),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GreenLoopLogo(light: true, width: 210),
              const Spacer(),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: _text(
                        36,
                        FontWeight.w700,
                        color: Colors.white,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      description,
                      style: _text(
                        15,
                        FontWeight.w400,
                        color: const Color(0xFFD3E6D9),
                      ),
                    ),
                    if (checklist.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      for (final item in checklist) ...[
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.circleCheck,
                              size: 20,
                              color: GreenLoopColors.lime,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item,
                                style: _text(
                                  14,
                                  FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                    ],
                  ],
                ),
              ),
              const Spacer(),
              Text(
                '© GreenLoop · PBP Kelompok 3',
                style: _text(12, FontWeight.w400, color: Colors.white70),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ilustrasi hero M01: lingkaran hijau, kemasan sabun, dan dua kartu
/// melayang (+176 poin, Pikap terjadwal).
class _OnboardingHero extends StatelessWidget {
  const _OnboardingHero();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final visualWidth = constraints.maxWidth.clamp(1.0, 342.0);
        final scale = visualWidth / 342;
        return SizedBox(
          width: visualWidth,
          height: 250 * scale,
          child: FittedBox(
            fit: BoxFit.contain,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 342,
              height: 250,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 48,
                    top: 2,
                    child: Container(
                      width: 246,
                      height: 246,
                      decoration: const BoxDecoration(
                        color: GreenLoopColors.green700,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const Positioned(left: 81, top: 35, child: _SoapPackage()),
                  const Positioned(
                    left: 200,
                    top: 14,
                    child: _FloatingInfoCard(
                      icon: LucideIcons.gift,
                      tone: GLTone.amber,
                      title: '+176 poin',
                      subtitle: '35,2 kg disetor',
                      titleBold: true,
                    ),
                  ),
                  const Positioned(
                    left: 0,
                    top: 176,
                    child: _FloatingInfoCard(
                      icon: LucideIcons.truck,
                      tone: GLTone.green,
                      title: 'Pikap terjadwal',
                      subtitle: '08:00 - 10:00 WIB',
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SoapPackage extends StatelessWidget {
  const _SoapPackage();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 180,
      height: 180,
      decoration: const BoxDecoration(
        color: GreenLoopColors.lime,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 90,
        height: 121.5,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7.2),
          gradient: const LinearGradient(
            colors: [Color(0xFFC2C7C7), Color(0xFFF7F7F7), Color(0xFFB2B8B8)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A123B21),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(9, 36.5, 9, 18),
        child: Container(
          decoration: BoxDecoration(
            color: GreenLoopColors.green700,
            borderRadius: BorderRadius.circular(3),
          ),
          padding: const EdgeInsets.only(top: 5.7),
          child: Column(
            children: [
              Container(
                width: 12.6,
                height: 12.6,
                decoration: const BoxDecoration(
                  color: GreenLoopColors.lime,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Sabun Cuci\nPiring',
                textAlign: TextAlign.center,
                style: _text(
                  8,
                  FontWeight.w600,
                  color: Colors.white,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingInfoCard extends StatelessWidget {
  const _FloatingInfoCard({
    required this.icon,
    required this.tone,
    required this.title,
    required this.subtitle,
    this.titleBold = false,
  });

  final IconData icon;
  final GLTone tone;
  final String title;
  final String subtitle;
  final bool titleBold;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A123B21),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GLIconTile(icon: icon, tone: tone),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: titleBold
                    ? _text(
                        13,
                        FontWeight.w700,
                        color: GreenLoopColors.green900,
                        height: 1.3,
                      )
                    : _text(12, FontWeight.w600, height: 1.3),
              ),
              Text(
                subtitle,
                style: _text(
                  10,
                  FontWeight.w400,
                  color: GreenLoopColors.textMuted,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ImpactStat extends StatelessWidget {
  const _ImpactStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: _text(
          18,
          FontWeight.w700,
          color: GreenLoopColors.lime,
          height: 1.3,
        ),
      ),
      Text(
        label,
        style: _text(10, FontWeight.w400, color: Colors.white, height: 1.3),
      ),
    ],
  );
}

/// Katalog publik dari link "Lihat Katalog" di M01. Tamu bisa melihat produk;
/// membeli dan menyimpan favorit meminta masuk atau daftar dulu.
class PublicCatalogPage extends StatelessWidget {
  const PublicCatalogPage({this.authService, super.key});

  final AuthService? authService;

  Future<void> _askLogin(BuildContext context) async {
    final page = await showModalBottomSheet<Widget>(
      context: context,
      backgroundColor: GreenLoopColors.surface,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Masuk dulu, yuk', style: _text(18, FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                'Kamu perlu akun untuk belanja dan menyimpan produk favorit.',
                style: _text(
                  13,
                  FontWeight.w400,
                  color: GreenLoopColors.textMuted,
                ),
              ),
              const SizedBox(height: 18),
              GreenLoopButton(
                label: 'Masuk',
                onPressed: () => Navigator.pop(
                  sheetContext,
                  LoginPage(authService: authService),
                ),
              ),
              const SizedBox(height: 10),
              GreenLoopButton(
                label: 'Daftar Akun',
                secondary: true,
                onPressed: () => Navigator.pop(
                  sheetContext,
                  RegisterPage(authService: authService),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (page == null || !context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) => ConsumerCatalogPage(
    authService: authService,
    onLoginRequired: () => _askLogin(context),
  );
}

// =====================================================
// LOGIN - M02
// =====================================================

class LoginPage extends StatefulWidget {
  const LoginPage({this.authService, super.key});

  final AuthService? authService;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();

  bool _passwordVisible = false;
  bool _isLoading = false;
  bool _bootstrapRetryPending = false;
  String? _errorMessage;

  AuthService get _effectiveAuth => widget.authService ?? defaultAuthService;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();

    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      try {
        final profile = await _effectiveAuth.login(
          username: _username.text.trim(),
          password: _password.text,
        );

        if (!mounted) return;

        _openAuthenticatedHome(profile);
      } on SessionBootstrapException {
        if (!mounted) return;
        setState(() {
          _bootstrapRetryPending = true;
          _errorMessage = 'Login berhasil, tetapi persiapan sesi belum selesai. Coba ulangi persiapan sesi; login tidak akan dikirim ulang.';
        });
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() {
          _errorMessage = e.message;
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      } catch (e) {
        if (!mounted) return;
        final msg = 'Terjadi kesalahan saat masuk: $e';
        setState(() {
          _errorMessage = msg;
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  void _openAuthenticatedHome(UserProfile profile) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) =>
            RoleNavigationPage(role: profile.role, authService: _effectiveAuth),
      ),
      (route) => false,
    );
  }

  Future<void> _retrySessionBootstrap() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      final profile = await _effectiveAuth.retrySessionBootstrap();
      if (mounted) _openAuthenticatedHome(profile);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Autentikasi sudah berhasil, tetapi persiapan sesi masih gagal. Periksa koneksi lalu coba lagi.';
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final isDesktop = constraints.maxWidth >= GLResponsiveBreakpoints.desktop;
      final isTablet =
          constraints.maxWidth >= GLResponsiveBreakpoints.tablet && !isDesktop;
      final form = Align(
        alignment: isTablet ? Alignment.topCenter : Alignment.center,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isDesktop
                ? 640
                : isTablet
                ? 620
                : 480,
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              isDesktop
                  ? 40
                  : isTablet
                  ? 32
                  : 24,
              isDesktop ? 40 : 28,
              isDesktop
                  ? 40
                  : isTablet
                  ? 32
                  : 24,
              24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isTablet) ...[
                  const GreenLoopLogo(width: 163),
                  const SizedBox(height: 18),
                ],

                Text(
                  'Masuk ke GreenLoop',
                  style: _text(
                    26,
                    FontWeight.w700,
                    color: GreenLoopColors.green900,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Satu akun untuk Mitra, Kurir, Konsumen, dan Admin. '
                  'Halaman tujuan menyesuaikan peran akunmu.',
                  style: _text(
                    13,
                    FontWeight.w400,
                    color: GreenLoopColors.textMuted,
                  ),
                ),
                const SizedBox(height: 18),

                if (_errorMessage != null) ...[
                  _ErrorBanner(message: _errorMessage!),
                  if (_bootstrapRetryPending)
                    TextButton(
                      key: const Key('login-retry-session-bootstrap'),
                      onPressed: _isLoading ? null : _retrySessionBootstrap,
                      child: const Text('Coba siapkan sesi lagi'),
                    ),
                  const SizedBox(height: 18),
                ],

                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const GLFieldLabel('Username'),
                      TextFormField(
                        key: const Key('login-email'),
                        controller: _username,
                        keyboardType: TextInputType.text,
                        style: _fieldTextStyle,
                        decoration: const InputDecoration(
                          hintText: 'Masukkan username',
                          prefixIcon: Icon(LucideIcons.user, size: 18),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Username wajib diisi.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),

                      const GLFieldLabel('Kata sandi'),
                      TextFormField(
                        key: const Key('login-password'),
                        controller: _password,
                        obscureText: !_passwordVisible,
                        style: _fieldTextStyle,
                        decoration: InputDecoration(
                          hintText: 'Masukkan kata sandi',
                          prefixIcon: const Icon(LucideIcons.lock, size: 18),
                          suffixIcon: IconButton(
                            tooltip: _passwordVisible
                                ? 'Sembunyikan kata sandi'
                                : 'Tampilkan kata sandi',
                            onPressed: () {
                              setState(() {
                                _passwordVisible = !_passwordVisible;
                              });
                            },
                            icon: Icon(
                              _passwordVisible
                                  ? LucideIcons.eyeOff
                                  : LucideIcons.eye,
                              size: 18,
                            ),
                          ),
                        ),
                        validator: requiredField,
                      ),
                      const SizedBox(height: 18),

                      GreenLoopButton(
                        label: 'Masuk',
                        isLoading: _isLoading,
                        onPressed: _isLoading ? null : _submit,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                Row(
                  children: [
                    const Expanded(
                      child: Divider(color: GreenLoopColors.cardBorder),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'belum punya akun?',
                        style: _text(
                          12,
                          FontWeight.w400,
                          color: GreenLoopColors.textMuted,
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Divider(color: GreenLoopColors.cardBorder),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                GreenLoopButton(
                  label: 'Daftar Akun Baru',
                  secondary: true,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RegisterPage(
                          authService: _effectiveAuth,
                          initialRole: PublicRegistrationRole.mitra,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 18),

                const _RoleDestinationCard(),
                const SizedBox(height: 8),
                const Center(child: DemoLoginButton()),
              ],
            ),
          ),
        ),
      );
      return Scaffold(
        backgroundColor: GreenLoopColors.surface,
        body: SafeArea(
          child: isDesktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Expanded(
                      flex: 44,
                      child: _WebsiteAuthBrandPanel(
                        title: 'Setiap setoran limbah, satu langkah menuju kota yang lebih hijau.',
                        description: 'Satu akun untuk semua peran: belanja produk, jadwalkan penjemputan, atau jalankan rute kurir.',
                      ),
                    ),
                    Expanded(flex: 56, child: form),
                  ],
                )
              : isTablet
              ? Column(
                  children: [
                    const _WebsiteAuthBrandPanel(
                      compact: true,
                      title: 'Setiap akun membantu menutup siklus limbah.',
                      description: 'Masuk untuk melanjutkan ke ruang GreenLoop sesuai peranmu.',
                    ),
                    Expanded(child: form),
                  ],
                )
              : form,
        ),
      );
    },
  );
}

TextStyle get _fieldTextStyle => _text(14, FontWeight.w500, height: 1.3);

/// Kartu "Setelah masuk, kamu diarahkan ke:" di M02.
class _RoleDestinationCard extends StatelessWidget {
  const _RoleDestinationCard();

  static const _rows = [
    (LucideIcons.shield, 'Admin', 'Kelola katalog dan operasional'),
    (LucideIcons.building2, 'Mitra B2B', 'Dashboard Mitra & penjemputan'),
    (LucideIcons.truck, 'Kurir', 'Dashboard Kurir (perlu verifikasi admin)'),
    (LucideIcons.shoppingCart, 'Konsumen', 'Katalog & pesanan'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GreenLoopColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Setelah masuk, kamu diarahkan ke:',
            style: _text(12, FontWeight.w600, height: 1.3),
          ),
          for (final (icon, title, subtitle) in _rows) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F8EF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 15, color: GreenLoopColors.green700),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: _text(12, FontWeight.w600, height: 1.3),
                      ),
                      Text(
                        subtitle,
                        style: _text(
                          10,
                          FontWeight.w400,
                          color: GreenLoopColors.textMuted,
                          height: 1.3,
                        ),
                      ),
                    ],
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

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GreenLoopColors.red100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: GreenLoopColors.red.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            LucideIcons.circleAlert,
            color: GreenLoopColors.red,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: _text(
                13,
                FontWeight.w500,
                color: GreenLoopColors.red,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kotak info kecil berwarna (catatan API Wilayah, peringatan verifikasi
/// kurir).
class _NoteBox extends StatelessWidget {
  const _NoteBox({required this.text, this.tone = GLTone.green});

  final String text;
  final GLTone tone;

  @override
  Widget build(BuildContext context) {
    final background = tone == GLTone.green
        ? const Color(0xFFF3F8EF)
        : tone.background;
    final foreground = tone == GLTone.amber
        ? GreenLoopColors.textInk
        : tone.foreground;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.info, size: 14, color: tone.foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: _text(10, FontWeight.w500, color: foreground, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================
// REGISTER - M03 (Mitra) & M03b (Kurir)
// =====================================================

class RegisterPage extends StatefulWidget {
  const RegisterPage({
    this.authService,
    this.initialRole = PublicRegistrationRole.consumer,
    super.key,
  });

  final AuthService? authService;
  final PublicRegistrationRole initialRole;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();

  final Map<String, TextEditingController> _controllers = {
    for (final key in [
      'username',
      'email',
      'password1',
      'password2',
      'business_name',
      'pic_name',
      'phone_number',
      'kelurahan',
      'address_detail',
      'full_name',
      'plate_number',
      'kecamatan',
      'provinsi',
    ])
      key: TextEditingController(),
    'kota': TextEditingController(text: 'Kota Depok'),
  };

  bool get _inDepok => const {
    'depok',
    'kota depok',
  }.contains(_c('kota').text.trim().toLowerCase());

  late PublicRegistrationRole _role;
  String? _businessType;
  String? _kecamatan;
  String _vehicleType = DummyData.armadaOptions.last; // Pickup Bak (Figma)
  bool _passwordVisible = false;
  bool _isLoading = false;
  bool _bootstrapRetryPending = false;
  String? _errorMessage;

  static const _businessTypes = ['Kafe / Coffee Shop', 'Restoran', 'Hotel'];

  AuthService get _effectiveAuth => widget.authService ?? defaultAuthService;

  @override
  void initState() {
    super.initState();
    _role = widget.initialRole;
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _c(String key) => _controllers[key]!;

  String _normalizeBusinessType(String val) {
    final lower = val.toLowerCase().trim();
    if (lower.contains('kafe') || lower == 'cafe') return 'cafe';
    if (lower.contains('restoran') || lower == 'restaurant') {
      return 'restaurant';
    }
    if (lower.contains('hotel')) return 'hotel';
    return lower;
  }

  String _normalizeVehicleType(String val) {
    final lower = val.toLowerCase().trim();
    if (lower.contains('motor')) return 'motor';
    if (lower.contains('mobil') || lower.contains('pickup')) return 'mobil';
    return lower;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();

    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      try {
        final payload = <String, dynamic>{
          'username': _c('username').text.trim(),
          'email': _c('email').text.trim(),
          'password1': _c('password1').text,
          'password2': _c('password2').text,
          'role': _role.backendValue,
        };

        if (_role == PublicRegistrationRole.mitra) {
          payload['business_name'] = _c('business_name').text.trim();
          payload['business_type'] = _normalizeBusinessType(
            _businessType ?? '',
          );
          payload['pic_name'] = _c('pic_name').text.trim();
          payload['phone_number'] = _c('phone_number').text.trim();
          payload['provinsi'] = _inDepok
              ? 'Jawa Barat'
              : _c('provinsi').text.trim();
          payload['kota'] = _inDepok ? 'Depok' : _c('kota').text.trim();
          payload['kecamatan'] = _inDepok
              ? _kecamatan ?? ''
              : _c('kecamatan').text.trim();
          payload['kelurahan'] = _c('kelurahan').text.trim();
          payload['address_detail'] = _c('address_detail').text.trim();
        } else if (_role == PublicRegistrationRole.courier) {
          payload['full_name'] = _c('full_name').text.trim();
          payload['plate_number'] = _c('plate_number').text
              .trim()
              .toUpperCase();
          payload['vehicle_type'] = _normalizeVehicleType(_vehicleType);
        }

        final profile = await _effectiveAuth.register(data: payload);

        if (!mounted) return;

        _openRegisteredHome(profile);
      } on SessionBootstrapException {
        if (!mounted) return;
        setState(() {
          _bootstrapRetryPending = true;
          _errorMessage = 'Pendaftaran berhasil, tetapi persiapan sesi belum selesai. Coba ulangi persiapan sesi; pendaftaran tidak akan dikirim ulang.';
        });
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() {
          _errorMessage = e.message;
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      } catch (e) {
        if (!mounted) return;
        final msg = 'Terjadi kesalahan saat mendaftar: $e';
        setState(() {
          _errorMessage = msg;
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  void _openRegisteredHome(UserProfile profile) {
    // Kurir baru harus disetujui admin dulu (M15).
    final Widget destination = _role == PublicRegistrationRole.courier
        ? CourierPendingPage(
            authService: _effectiveAuth,
            name: _c('full_name').text.trim(),
            email: _c('email').text.trim(),
            plateNumber: _c('plate_number').text.trim().toUpperCase(),
            vehicleType: _vehicleType,
          )
        : RoleNavigationPage(role: profile.role, authService: _effectiveAuth);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => destination),
      (route) => false,
    );
  }

  Future<void> _retrySessionBootstrap() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      final profile = await _effectiveAuth.retrySessionBootstrap();
      if (mounted) _openRegisteredHome(profile);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Pendaftaran sudah berhasil, tetapi persiapan sesi masih gagal. Periksa koneksi lalu coba lagi.';
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- Builder field -------------------------------------------------------

  Widget _field(
    String key,
    String label, {
    String? hint,
    IconData? icon,
    TextInputType? keyboardType,
    bool obscure = false,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GLFieldLabel(label),
        TextFormField(
          key: Key('register-$key'),
          controller: _c(key),
          keyboardType: keyboardType,
          obscureText: obscure && !_passwordVisible,
          style: _fieldTextStyle,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: icon == null ? null : Icon(icon, size: 18),
            suffixIcon: obscure && key == 'password1'
                ? IconButton(
                    tooltip: _passwordVisible
                        ? 'Sembunyikan kata sandi'
                        : 'Tampilkan kata sandi',
                    onPressed: () =>
                        setState(() => _passwordVisible = !_passwordVisible),
                    icon: Icon(
                      _passwordVisible ? LucideIcons.eyeOff : LucideIcons.eye,
                      size: 18,
                    ),
                  )
                : null,
          ),
          validator: validator ?? requiredField,
        ),
      ],
    );
  }

  Widget _dropdown({
    required String keyName,
    required String label,
    required List<String> options,
    required String? value,
    required ValueChanged<String?> onChanged,
    String hint = 'Pilih',
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GLFieldLabel(label),
        DropdownButtonFormField<String>(
          key: Key('register-$keyName'),
          initialValue: value,
          isExpanded: true,
          icon: const Icon(LucideIcons.chevronDown, size: 18),
          style: _fieldTextStyle,
          decoration: InputDecoration(hintText: hint),
          items: [
            for (final option in options)
              DropdownMenuItem(
                value: option,
                child: Text(option, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: onChanged,
          validator: (v) => v == null ? 'Pilih $label.' : null,
        ),
      ],
    );
  }

  Widget _row(Widget left, Widget right) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < _authWideLayoutBreakpoint) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [left, const SizedBox(height: 12), right],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: left),
          const SizedBox(width: 12),
          Expanded(child: right),
        ],
      );
    },
  );

  Widget _section({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GreenLoopColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: GreenLoopColors.green900),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  title,
                  style: _text(
                    13,
                    FontWeight.w700,
                    color: GreenLoopColors.green900,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
          for (final child in children) ...[const SizedBox(height: 10), child],
        ],
      ),
    );
  }

  String? _validatePasswordConfirm(String? value) {
    final required = requiredField(value);
    if (required != null) return required;
    if (value != _c('password1').text) return 'Kata sandi tidak sama.';
    return null;
  }

  List<Widget> _accountFields() => [
    _row(
      _field('username', 'Username', hint: 'kafesenja'),
      _field(
        'email',
        'Email',
        hint: 'kafe@senja.id',
        keyboardType: TextInputType.emailAddress,
      ),
    ),
    _row(
      _field('password1', 'Kata sandi', obscure: true),
      _field(
        'password2',
        'Ulangi sandi',
        obscure: true,
        validator: _validatePasswordConfirm,
      ),
    ),
  ];

  List<Widget> _roleFields() {
    switch (_role) {
      case PublicRegistrationRole.consumer:
        return const [];

      case PublicRegistrationRole.mitra:
        return [
          _section(
            icon: LucideIcons.building2,
            title: 'Data Usaha (khusus Mitra)',
            children: [
              _row(
                _field(
                  'business_name',
                  'Nama usaha',
                  hint: 'Kafe Senja Margonda',
                ),
                _dropdown(
                  keyName: 'business_type',
                  label: 'Jenis usaha',
                  options: _businessTypes,
                  value: _businessType,
                  onChanged: (v) => setState(() => _businessType = v),
                ),
              ),
              _row(
                _field('pic_name', 'Penanggung jawab', hint: 'Nadia Putri'),
                _field(
                  'phone_number',
                  'No. WhatsApp',
                  hint: '0812-3456-7890',
                  keyboardType: TextInputType.phone,
                ),
              ),
              _row(
                _field('kota', 'Kota / Kabupaten', hint: 'Kota Depok'),
                ListenableBuilder(
                  listenable: _c('kota'),
                  builder: (context, _) => _inDepok
                      ? _dropdown(
                          keyName: 'kecamatan',
                          label: 'Kecamatan',
                          options: DummyData.kecamatanDepok,
                          value: _kecamatan,
                          onChanged: (v) => setState(() => _kecamatan = v),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _field('provinsi', 'Provinsi', hint: 'Jawa Barat'),
                            const SizedBox(height: 12),
                            _field('kecamatan', 'Kecamatan', hint: 'Coblong'),
                          ],
                        ),
                ),
              ),
              _row(
                _field('kelurahan', 'Kelurahan', hint: 'Pondok Cina'),
                _field(
                  'address_detail',
                  'Alamat lengkap',
                  hint: 'Jl. Margonda No. 21',
                ),
              ),
              const _NoteBox(
                text: 'Setelah mendaftar, atur titik penjemputan di peta pada Profil Mitra.',
              ),
            ],
          ),
        ];

      case PublicRegistrationRole.courier:
        return [
          _section(
            icon: LucideIcons.truck,
            title: 'Data Kendaraan (khusus Kurir)',
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const GLFieldLabel('Jenis armada'),
                  Row(
                    children: [
                      for (final option
                          in DummyData.armadaOptions.reversed) ...[
                        if (option != DummyData.armadaOptions.last)
                          const SizedBox(width: 10),
                        Expanded(
                          child: GLOptionTile(
                            label: option,
                            icon: LucideIcons.truck,
                            selected: _vehicleType == option,
                            centered: true,
                            onTap: () => setState(() => _vehicleType = option),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              _field('plate_number', 'Nomor polisi', hint: 'B 1234 KZT'),
            ],
          ),
          const _NoteBox(
            tone: GLTone.amber,
            text:
                'Akun kurir perlu disetujui admin dulu sebelum bisa menerima '
                'tugas penjemputan.',
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      const GLFieldLabel('Daftar sebagai'),
      LayoutBuilder(
        builder: (context, constraints) {
          final options = [
            for (final role in PublicRegistrationRole.values)
              GLOptionTile(
                key: Key('register-role-${role.backendValue}'),
                label: role.label,
                subtitle: role.description,
                icon: role.icon,
                vertical: true,
                selected: _role == role,
                onTap: () => setState(() => _role = role),
              ),
          ];
          if (constraints.maxWidth < _authWideLayoutBreakpoint) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < options.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  options[i],
                ],
              ],
            );
          }
          return Row(
            children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: options[i]),
              ],
            ],
          );
        },
      ),
      if (_errorMessage != null) ...[
        _ErrorBanner(message: _errorMessage!),
        if (_bootstrapRetryPending)
          TextButton(
            key: const Key('register-retry-session-bootstrap'),
            onPressed: _isLoading ? null : _retrySessionBootstrap,
            child: const Text('Coba siapkan sesi lagi'),
          ),
      ],
      if (_role == PublicRegistrationRole.courier)
        _field(
          'full_name',
          'Nama lengkap',
          hint: 'Budi Santoso',
          icon: LucideIcons.user,
        ),
      ..._accountFields(),
      ..._roleFields(),
    ];

    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= GLResponsiveBreakpoints.desktop;
    final isTablet = width >= GLResponsiveBreakpoints.tablet && !isDesktop;
    final submitButton = GreenLoopButton(
      key: const Key('register-submit'),
      label: 'Daftar sebagai ${_role.shortLabel}',
      isLoading: _isLoading,
      onPressed: _isLoading ? null : _submit,
    );
    final formList = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView.separated(
          key: const Key('register-form-list'),
          padding: EdgeInsets.fromLTRB(
            isDesktop
                ? 28
                : isTablet
                ? 28
                : 20,
            0,
            isDesktop
                ? 28
                : isTablet
                ? 28
                : 20,
            16,
          ),
          itemCount: children.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, i) => children[i],
        ),
      ),
    );

    return Scaffold(
      backgroundColor: GreenLoopColors.surface,
      body: SafeArea(
        bottom: false,
        child: Form(
          key: _formKey,
          child: isDesktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Expanded(
                      flex: 34,
                      child: _WebsiteAuthBrandPanel(
                        title: 'Gabung jadi Mitra GreenLoop',
                        description: 'Jadwalkan penjemputan limbah dan putar kembali manfaatnya melalui produk ramah lingkungan.',
                        checklist: [
                          'Penjemputan limbah terjadwal',
                          'Waste Points dari setoran terverifikasi',
                          'Poin dapat ditukar menjadi voucher',
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 66,
                      child: Column(
                        children: [
                          const GLScreenHeader(
                            title: 'Daftar Akun',
                            subtitle: 'Langkah 1 dari 1 · pilih peranmu',
                            showBack: true,
                          ),
                          Expanded(child: formList),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(28, 8, 28, 20),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 600,
                                ),
                                child: submitButton,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    if (isTablet)
                      const _WebsiteAuthBrandPanel(
                        compact: true,
                        title: 'Bergabung dalam siklus GreenLoop.',
                        description: 'Pilih peran, buat akun, dan mulai berkontribusi sesuai kebutuhanmu.',
                      ),
                    const GLScreenHeader(
                      title: 'Daftar Akun',
                      subtitle: 'Langkah 1 dari 1 · pilih peranmu',
                      showBack: true,
                    ),
                    Expanded(child: formList),
                  ],
                ),
        ),
      ),
      bottomNavigationBar: isDesktop
          ? null
          : GLBottomActionBar(child: submitButton),
    );
  }
}
