import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/widgets/gl_components.dart';
import '../../../shared/dummy/dummy_data.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../../auth/data/auth_models.dart';
import '../../auth/presentation/auth_pages.dart';
import '../../auth/presentation/delete_account_action.dart';
import '../../auth/services/auth_service.dart';
import '../../profile/presentation/profile_pages.dart';
import '../../waste_reward/presentation/widgets/reward_common.dart'
    show formatShortDate;

TextStyle _text(
  double size,
  FontWeight weight, {
  Color color = GreenLoopColors.textInk,
  double height = 1.5,
}) => GreenLoopTypography.style(size, weight, color: color, height: height);

/// M26 · Profil Konsumen.
///
/// Nama, username, dan email diambil dari user yang sedang login. Kalau
/// belum ada (mode demo), memakai contoh dari Figma.
class ConsumerProfilePage extends StatelessWidget {
  const ConsumerProfilePage({
    this.authService,
    this.onOpenOrders,
    this.onOpenCart,
    this.onOpenCatalog,
    super.key,
  });

  final AuthService? authService;
  final VoidCallback? onOpenOrders;
  final VoidCallback? onOpenCart;
  final VoidCallback? onOpenCatalog;

  AuthService get _auth => authService ?? defaultAuthService;

  Future<void> _logout(BuildContext context) async {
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
    return ValueListenableBuilder<UserProfile?>(
      valueListenable: _auth.currentUserNotifier,
      builder: (context, currentProfile, _) {
        final user = currentProfile?.user ?? _auth.currentUser?.user;
        final name = _or(user?.displayName, DummyData.consumerName);
        final email = _or(user?.email, DummyData.consumerEmail);
        final username = _or(user?.username, DummyData.consumerUsername);
        final joined = user?.dateJoined;
        final initials = user == null
            ? DummyData.consumerInitials
            : _initials(name);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const GLScreenHeader(title: 'Profil'),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 16),
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Container(
                      padding: const EdgeInsets.all(17),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            GreenLoopColors.deepForest,
                            GreenLoopColors.forest2,
                            Color(0xFF17735E),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            right: -32,
                            top: -48,
                            child: Container(
                              width: 125,
                              height: 125,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .06),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          Positioned(
                            right: 35,
                            bottom: -61,
                            child: Container(
                              width: 100,
                              height: 100,
                              decoration: BoxDecoration(
                                color: GreenLoopColors.leaf.withValues(
                                  alpha: .1,
                                ),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              Container(
                                width: 62,
                                height: 62,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .96),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: GreenLoopColors.leaf,
                                    width: 2,
                                  ),
                                ),
                                child: Text(
                                  initials,
                                  style: _text(
                                    19,
                                    FontWeight.w800,
                                    color: GreenLoopColors.deepForest,
                                    height: 1,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'PROFIL KONSUMEN',
                                      style: _text(
                                        9,
                                        FontWeight.w700,
                                        color: GreenLoopColors.leaf,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _text(
                                        17,
                                        FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _text(
                                        11,
                                        FontWeight.w400,
                                        color: Colors.white.withValues(
                                          alpha: .8,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: .14,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: .24,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        'Konsumen aktif',
                                        style: _text(
                                          9,
                                          FontWeight.w600,
                                          color: Colors.white,
                                          height: 1.2,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.verified_user_outlined,
                                color: GreenLoopColors.leaf.withValues(
                                  alpha: .9,
                                ),
                                size: 21,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  GLCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const GLIconTile(
                              icon: LucideIcons.userRound,
                              tone: GLTone.blue,
                              size: 34,
                              iconSize: 16,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Informasi Akun',
                                style: _text(14, FontWeight.w700),
                              ),
                            ),
                            TextButton.icon(
                              key: const Key('consumer-edit-profile-button'),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => EditProfilePage(
                                      role: UserRole.consumer,
                                      authService: _auth,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(LucideIcons.pencil, size: 13),
                              label: const Text('Edit'),
                              style: TextButton.styleFrom(
                                foregroundColor: GreenLoopColors.forest2,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 6,
                                ),
                                backgroundColor: GreenLoopColors.green50,
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Divider(
                          height: 16,
                          thickness: 1,
                          color: GreenLoopColors.cardBorder,
                        ),
                        for (final (icon, label, value, tone) in [
                          (
                            LucideIcons.atSign,
                            'Username',
                            username,
                            GLTone.green,
                          ),
                          (
                            LucideIcons.mail,
                            'Email',
                            email,
                            GLTone.blue,
                          ),
                          (
                            LucideIcons.shieldCheck,
                            'Peran',
                            'Konsumen',
                            GLTone.lime,
                          ),
                          if (joined != null)
                            (
                              LucideIcons.calendarDays,
                              'Bergabung',
                              formatShortDate(joined, withYear: true),
                              GLTone.amber,
                            ),
                        ]) ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 9),
                            child: Row(
                              children: [
                                GLIconTile(
                                  icon: icon,
                                  tone: tone,
                                  size: 28,
                                  iconSize: 13,
                                ),
                                const SizedBox(width: 9),
                                Text(
                                  label,
                                  style: _text(
                                    11,
                                    FontWeight.w400,
                                    color: GreenLoopColors.textMuted,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    value,
                                    textAlign: TextAlign.end,
                                    overflow: TextOverflow.ellipsis,
                                    style: _text(11, FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
                    child: Row(
                      children: [
                        Text(
                          'Akses cepat',
                          style: _text(14, FontWeight.w700),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 28,
                          height: 3,
                          decoration: BoxDecoration(
                            color: GreenLoopColors.leaf,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _MenuCard(
                    items: [
                      _MenuItem(
                        LucideIcons.list,
                        'Pesanan Saya',
                        'Lihat status dan riwayat pesanan',
                        GLTone.green,
                        onOpenOrders,
                      ),
                      _MenuItem(
                        LucideIcons.shoppingCart,
                        'Keranjang',
                        'Lanjutkan belanja produk pilihanmu',
                        GLTone.amber,
                        onOpenCart,
                      ),
                      _MenuItem(
                        LucideIcons.box,
                        'Katalog Produk',
                        'Temukan produk ramah lingkungan',
                        GLTone.blue,
                        onOpenCatalog,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.fromLTRB(13, 12, 13, 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF8F6),
                      border: Border.all(color: const Color(0xFFF1D6D1)),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const GLIconTile(
                              icon: LucideIcons.shieldAlert,
                              tone: GLTone.red,
                              size: 30,
                              iconSize: 14,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Pengaturan akun',
                                    style: _text(12, FontWeight.w700),
                                  ),
                                  Text(
                                    'Hapus akun jika tidak dipakai lagi',
                                    style: _text(
                                      10,
                                      FontWeight.w400,
                                      color: GreenLoopColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        DeleteAccountAction(authService: _auth),
                      ],
                    ),
                  ),
                ],
              ),
                ),
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _logout(context),
                      icon: const Icon(LucideIcons.logOut, size: 16),
                      label: Text(
                        'Keluar dari akun',
                        style: _text(
                          13,
                          FontWeight.w600,
                          color: GreenLoopColors.red,
                          height: 1.2,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: GreenLoopColors.red,
                        backgroundColor: GreenLoopColors.red100.withValues(
                          alpha: .55,
                        ),
                        side: const BorderSide(
                          color: Color(0xFFEBC9C4),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                        minimumSize: const Size(double.infinity, 48),
                      ),
                    ),
                  ),
                ),
            ),
              ),
            ),
          ],
        );
      },
    );
  }
}

String _or(String? value, String fallback) =>
    value == null || value.trim().isEmpty ? fallback : value;

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  final letters = parts.take(2).map((p) => p.isEmpty ? '' : p[0]).join();
  return letters.toUpperCase();
}

class _MenuItem {
  const _MenuItem(
    this.icon,
    this.label,
    this.description,
    this.tone,
    this.onTap,
  );

  final IconData icon;
  final String label;
  final String description;
  final GLTone tone;
  final VoidCallback? onTap;
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.items});

  final List<_MenuItem> items;

  @override
  Widget build(BuildContext context) {
    return GLCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: GreenLoopColors.cardBorder,
              ),
            InkWell(
              onTap: items[i].onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    GLIconTile(
                      icon: items[i].icon,
                      tone: items[i].tone,
                      size: 38,
                      iconSize: 17,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            items[i].label,
                            style: _text(12, FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            items[i].description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _text(
                              9,
                              FontWeight.w400,
                              color: GreenLoopColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      LucideIcons.chevronRight,
                      size: 16,
                      color: GreenLoopColors.textInk,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
