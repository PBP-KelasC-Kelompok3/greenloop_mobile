import 'package:flutter/material.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../shared/theme/greenloop_theme.dart';
import '../../auth/presentation/auth_pages.dart';
import '../../auth/services/auth_service.dart';
import '../data/admin_dummy.dart';
import 'admin_widgets.dart';
import 'admin_vouchers_page.dart';

class AdminProfilePage extends StatelessWidget {
  const AdminProfilePage({this.authService, this.onBack, super.key});

  final AuthService? authService;
  final VoidCallback? onBack;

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
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => WelcomePage(authService: auth, skipSessionCheck: true),
      ),
      (_) => false,
    );
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser?.user;
    final username = user?.username.trim().isNotEmpty == true
        ? user!.username
        : '—';
    final email = user?.email.trim().isNotEmpty == true ? user!.email : 'Email belum diisi';
    final name = user?.displayName.trim().isNotEmpty == true
        ? user!.displayName
        : 'Admin GreenLoop';

    return Scaffold(
      backgroundColor: GreenLoopColors.background,
      appBar: AppBar(
        toolbarHeight: 60,
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: onBack ?? () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back, size: 19),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Profil Admin', style: TextStyle(fontSize: 16)),
            Text(
              'Akun yang mengelola GreenLoop',
              style: TextStyle(
                fontSize: 10,
                color: GreenLoopColors.muted,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            decoration: _profileCard(),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: GreenLoopColors.green900,
                    shape: BoxShape.circle,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Center(
                        child: Icon(
                          LucideIcons.shieldCheck,
                          size: 23,
                          color: GreenLoopColors.lime,
                        ),
                      ),
                      const Positioned(
                        right: -6,
                        top: -5,
                        child: AdminFloatingEmoji(emoji: '\u{2728}', size: 14),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: GreenLoopColors.muted,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: GreenLoopColors.lime,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Administrator',
                    style: TextStyle(
                      fontSize: 10,
                      color: GreenLoopColors.forest2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: _profileCard(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Informasi Akun',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                const Divider(height: 1, color: GreenLoopColors.border),
                _accountLine('Username', username),
                _accountLine('Email', email),
                _accountLine('Peran', 'Administrator'),
                _accountLine('Area Pilot', AdminDummy.pilotArea),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: _profileCard(),
            child: Column(
              children: [
                _ProfileAction(
                  icon: LucideIcons.ticket,
                  label: 'Voucher Reward',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AdminVouchersPage(authService: _auth),
                    ),
                  ),
                ),
                const Divider(
                  height: 1,
                  indent: 42,
                  color: GreenLoopColors.border,
                ),
                _ProfileAction(
                  icon: LucideIcons.logOut,
                  label: 'Keluar',
                  danger: true,
                  onTap: () => _logout(context),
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

  static BoxDecoration _profileCard() => BoxDecoration(
    color: Colors.white,
    border: Border.all(color: GreenLoopColors.border),
    borderRadius: BorderRadius.circular(13),
  );

  static Widget _accountLine(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 7),
    child: Row(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: GreenLoopColors.muted),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _ProfileAction extends StatelessWidget {
  const _ProfileAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 9),
      onTap: onTap,
      leading: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: danger ? GreenLoopColors.red : GreenLoopColors.green100,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Icon(
          icon,
          size: 15,
          color: danger ? Colors.white : GreenLoopColors.forest2,
        ),
      ),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: danger ? GreenLoopColors.red : GreenLoopColors.ink,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right,
        size: 16,
        color: danger ? GreenLoopColors.red : GreenLoopColors.muted,
      ),
    ),
  );
}
