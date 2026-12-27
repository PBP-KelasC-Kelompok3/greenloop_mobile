import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'features/auth/services/auth_service.dart';
import 'features/mitra/data/mitra_dashboard_service.dart';
import 'features/mitra/data/mitra_pickup_service.dart';
import 'features/waste_reward/data/reward_service.dart';
import 'shared/format_labels.dart';
import 'shared/theme/greenloop_theme.dart';
import 'shared/theme/status_colors.dart';

/// Berat aktual pickup selesai per minggu kalender (Senin–Minggu) selama
/// 8 minggu terakhir. Indeks 7 adalah minggu ini, indeks 0 tujuh minggu lalu.
List<double> weeklyPickupWeights(
  Iterable<MitraPickupItem> pickups,
  DateTime now,
) {
  // Tanggal UTC menjaga selisih hari tetap bulat di zona waktu mana pun.
  DateTime mondayOf(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day - (date.weekday - 1));

  final weights = List<double>.filled(8, 0);
  final currentMonday = mondayOf(now);
  for (final pickup in pickups) {
    final weight = pickup.actualWeight;
    if (pickup.status != 'COMPLETED' || weight == null) continue;
    final weeksAgo =
        currentMonday.difference(mondayOf(pickup.pickupDate)).inDays ~/ 7;
    if (weeksAgo >= 0 && weeksAgo < 8) weights[7 - weeksAgo] += weight;
  }
  return weights;
}

class DashboardMitraPage extends StatefulWidget {
  const DashboardMitraPage({
    this.authService,
    this.onCreatePickup,
    this.onShowHistory,
    this.onShowReward,
    this.onShowShop,
    super.key,
  });

  final AuthService? authService;
  final VoidCallback? onCreatePickup;
  final VoidCallback? onShowHistory;
  final VoidCallback? onShowReward;
  final VoidCallback? onShowShop;

  @override
  State<DashboardMitraPage> createState() => _DashboardMitraPageState();
}

class _DashboardMitraPageState extends State<DashboardMitraPage> {
  late final MitraDashboardService _service;
  MitraDashboardSummary? _summary;
  List<double> _weeklyWeights = List<double>.filled(8, 0);
  MitraActivePickup? _displayPickup;
  int? _dismissedPickupId;
  bool _dismissalLoaded = false;
  bool _loading = true;
  String? _error;

  AuthService get _auth => widget.authService ?? defaultAuthService;

  @override
  void initState() {
    super.initState();
    _service = MitraDashboardService(_auth);
    _loadDismissedPickup();
    _load();
  }

  String get _dismissedPickupKey =>
      'mitra_cancelled_pickup_dismissed_${_auth.currentUser?.user.id ?? 0}';

  Future<void> _loadDismissedPickup() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final dismissedId = prefs.getInt(_dismissedPickupKey);
      if (!mounted) return;
      setState(() {
        _dismissedPickupId = dismissedId;
        _dismissalLoaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _dismissalLoaded = true);
    }
  }

  Future<void> _dismissPickup(int pickupId) async {
    setState(() => _dismissedPickupId = pickupId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_dismissedPickupKey, pickupId);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = await _service.fetch();
      MitraActivePickup? latestPickup;
      var weeklyWeights = List<double>.filled(8, 0);
      try {
        final pickups = await MitraPickupService(_auth).history();
        if (pickups.isNotEmpty) {
          final latest = pickups.reduce((a, b) => a.id >= b.id ? a : b);
          latestPickup = MitraActivePickup.fromHistory(latest);
        }
        weeklyWeights = weeklyPickupWeights(pickups, DateTime.now());
      } catch (_) {
        // Keep dashboard data usable if the pickup-history request fails.
      }
      if (!mounted) return;
      final activePickup = summary.activePickup;
      final displayedPickup = activePickup == null
          ? latestPickup
          : latestPickup == null || activePickup.id >= latestPickup.id
          ? activePickup
          : latestPickup;
      setState(() {
        _summary = summary;
        _weeklyWeights = weeklyWeights;
        // The cancellation notice needs the latest pickup, active or not.
        _displayPickup = displayedPickup;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _auth.currentUser;
    final mitra = profile?.mitraProfile;
    final businessName = mitra?.businessName?.trim().isNotEmpty == true
        ? mitra!.businessName!.trim()
        : (profile?.user.displayName ?? 'Mitra');
    final location = [
      mitra?.kecamatan,
      mitra?.kota,
    ].where((part) => part?.trim().isNotEmpty == true).join(', ');

    return Scaffold(
      backgroundColor: GreenLoopColors.surface,
      appBar: AppBar(
        backgroundColor: GreenLoopColors.surface,
        titleSpacing: 18,
        title: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: GreenLoopColors.circleGreen,
              child: Text(
                _initials(businessName),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Halo, $businessName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      const _MitraHelloEmoji(),
                    ],
                  ),
                  Text(
                    [
                      'Mitra',
                      if (location.isNotEmpty) location,
                      if (profile?.isDemo ?? false) 'Mode Demo Aktif',
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: GreenLoopColors.muted,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Riwayat penjemputan',
              onPressed: widget.onShowHistory,
              icon: const Icon(Icons.history_rounded),
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                side: const BorderSide(color: GreenLoopColors.border),
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (_error != null) ...[
              _DashboardErrorCard(message: _error!, onRetry: _load),
              const SizedBox(height: 10),
            ],
            _PointsCard(summary: _summary, loading: _loading),
            if (_dismissalLoaded &&
                _displayPickup?.status == 'CANCELLED' &&
                _dismissedPickupId != _displayPickup?.id) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEFED),
                  border: Border.all(color: const Color(0xFFF0B5B0)),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.event_busy_rounded,
                      color: Color(0xFFB83F3A),
                      size: 19,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Stack(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 30),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Penjemputan ${_displayPickup!.code} dibatalkan',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _displayPickup!.cancellationReason.isEmpty
                                      ? 'Jadwal penjemputan terlewat. Silakan ajukan ulang.'
                                      : _displayPickup!.cancellationReason,
                                  style: const TextStyle(
                                    color: Color(0xFF8C4540),
                                    fontSize: 10,
                                    height: 1.4,
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () {
                                    _dismissPickup(_displayPickup!.id);
                                    widget.onCreatePickup?.call();
                                  },
                                  icon: const Icon(
                                    Icons.replay_rounded,
                                    size: 15,
                                  ),
                                  label: const Text('Ajukan ulang'),
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            top: -7,
                            right: -7,
                            child: Tooltip(
                              message: 'Tutup notifikasi',
                              child: Material(
                                color: const Color(0xFFFFDEDA),
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () =>
                                      _dismissPickup(_displayPickup!.id),
                                  child: const SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 17,
                                      color: Color(0xFF8C4540),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                _QuickAction(
                  icon: Icons.local_shipping_outlined,
                  label: 'Ajukan',
                  onTap: widget.onCreatePickup,
                ),
                _QuickAction(
                  icon: Icons.receipt_long_outlined,
                  label: 'Riwayat',
                  onTap: widget.onShowHistory,
                ),
                _QuickAction(
                  icon: Icons.card_giftcard_outlined,
                  label: 'Tukar Poin',
                  onTap: widget.onShowReward,
                ),
                _QuickAction(
                  icon: Icons.shopping_cart_outlined,
                  label: 'Belanja',
                  onTap: widget.onShowShop,
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Penjemputan Aktif',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                TextButton(
                  onPressed: widget.onShowHistory,
                  child: const Text('Lihat riwayat'),
                ),
              ],
            ),
            _ActivePickupCard(
              // Yang sudah selesai atau ditolak ada di riwayat.
              pickup: switch (_displayPickup?.status) {
                'COMPLETED' || 'REJECTED' || 'CANCELLED' => null,
                _ => _displayPickup,
              },
              loading: _loading,
              onTap: widget.onShowHistory,
            ),
            const SizedBox(height: 18),
            _WeeklyWasteChart(weights: _weeklyWeights, loading: _loading),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Dampak Kamu',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE7E5),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.circle, size: 6, color: Color(0xFFE35B55)),
                      SizedBox(width: 5),
                      Text(
                        'LIVE',
                        style: TextStyle(
                          fontSize: 9,
                          color: GreenLoopColors.red,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _ImpactCard(
                  icon: Icons.recycling_outlined,
                  label: 'Limbah',
                  value: _loading || _summary == null
                      ? '—'
                      : '${_formatNumber(_summary!.totalWasteKg)} kg',
                ),
                _ImpactCard(
                  icon: Icons.water_drop_outlined,
                  label: 'CO2e dicegah',
                  value: _loading || _summary == null
                      ? '—'
                      : '${_formatNumber(_summary!.co2SavedKg)} kg',
                ),
                _ImpactCard(
                  icon: Icons.local_shipping_outlined,
                  label: 'Penjemputan',
                  value: _loading || _summary == null
                      ? '—'
                      : '${_summary!.completedPickups}',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _loading ? 'Memuat ringkasan data terverifikasi…' : 'Dampak dihitung dari berat aktual penjemputan yang selesai.',
              style: const TextStyle(
                fontSize: 11,
                color: GreenLoopColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _initials(String value) {
    final words = value.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return 'M';
    return words.take(2).map((word) => word[0].toUpperCase()).join();
  }
}

class _PointsCard extends StatelessWidget {
  const _PointsCard({required this.summary, required this.loading});

  final MitraDashboardSummary? summary;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final tiers = rewardTierThresholds.entries.toList();
    final progress = summary == null
        ? 0.0
        : (summary!.levelProgress.clamp(0, 100) / 100).toDouble();
    final pointsToNext = summary == null
        ? 0
        : (summary!.targetPoints - summary!.lifetimePoints).clamp(0, 1 << 30);
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF123A20), Color(0xFF0D321B)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x24123A20),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: 5,
            top: 5,
            child: Container(
              width: 84,
              height: 84,
              decoration: const BoxDecoration(
                color: Color(0x401D6035),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Saldo tersedia',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    constraints: const BoxConstraints(maxWidth: 112),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: GreenLoopColors.leaf,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      loading
                          ? 'Memuat'
                          : 'Level ${summary?.currentTier ?? '—'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: GreenLoopColors.deepForest,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: Text(
                        loading
                            ? '…'
                            : summary == null
                            ? 'Belum tersedia'
                            : _formatInteger(summary!.points),
                        maxLines: 1,
                        style: const TextStyle(
                          color: GreenLoopColors.leaf,
                          fontSize: 25,
                          height: 1,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  if (!loading && summary != null) ...[
                    const SizedBox(width: 5),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 2),
                      child: Text(
                        'poin',
                        style: TextStyle(color: Colors.white, fontSize: 10),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      loading
                          ? 'Mengambil progres level…'
                          : summary == null
                          ? 'Progres level belum tersedia.'
                          : pointsToNext == 0
                          ? 'Level tertinggi tercapai'
                          : '$pointsToNext poin lagi ke ${summary!.nextTier}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  if (summary != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      '${_formatInteger(summary!.lifetimePoints)} / '
                      '${_formatInteger(summary!.targetPoints)} terkumpul',
                      maxLines: 1,
                      style: const TextStyle(
                        color: GreenLoopColors.leaf,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
              if (summary != null) ...[
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      GreenLoopColors.leaf,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    for (var i = 0; i < tiers.length; i++)
                      Expanded(
                        child: Text(
                          // Selalu dua baris supaya keempat level sejajar.
                          '${tiers[i].key}\n${_formatInteger(tiers[i].value)}',
                          textAlign: i == 0
                              ? TextAlign.start
                              : i == tiers.length - 1
                              ? TextAlign.end
                              : TextAlign.center,
                          style: TextStyle(
                            color: tiers[i].key == summary!.currentTier
                                ? GreenLoopColors.leaf
                                : Colors.white70,
                            fontSize: 8,
                            fontWeight: tiers[i].key == summary!.currentTier
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _MitraHelloEmoji extends StatefulWidget {
  const _MitraHelloEmoji();

  @override
  State<_MitraHelloEmoji> createState() => _MitraHelloEmojiState();
}

class _MitraHelloEmojiState extends State<_MitraHelloEmoji>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0, end: .05), weight: 25),
      TweenSequenceItem(tween: Tween(begin: .05, end: -.025), weight: 30),
      TweenSequenceItem(tween: Tween(begin: -.025, end: .033), weight: 25),
      TweenSequenceItem(tween: Tween(begin: .033, end: 0), weight: 20),
    ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
    child: const Text('\u{1F44B}', style: TextStyle(fontSize: 15)),
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: switch (label) {
                  'Ajukan' => const Color(0xFFE8F2FF),
                  'Riwayat' => const Color(0xFFFFF0E2),
                  'Tukar Poin' => const Color(0xFFF0EAFE),
                  _ => const Color(0xFFE6F5ED),
                },
                border: Border.all(color: GreenLoopColors.border),
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0C183B28),
                    blurRadius: 9,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(
                icon,
                color: switch (label) {
                  'Ajukan' => const Color(0xFF4786C4),
                  'Riwayat' => const Color(0xFFD17D36),
                  'Tukar Poin' => const Color(0xFF7562B4),
                  _ => GreenLoopColors.circleGreen,
                },
                size: 22,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    ),
  );
}

class _WeeklyWasteChart extends StatelessWidget {
  const _WeeklyWasteChart({required this.weights, required this.loading});

  final List<double> weights;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final maxWeight = weights.fold<double>(0, (max, value) => value > max ? value : max);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: GreenLoopColors.border),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: Color(0x08183B28), blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: const Color(0xFFE8F4E9), borderRadius: BorderRadius.circular(11)),
              child: const Icon(Icons.bar_chart_rounded, color: GreenLoopColors.circleGreen, size: 20),
            ),
            const SizedBox(width: 10),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Setoran 8 Minggu', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              SizedBox(height: 2),
              Text('Berat aktual, Senin–Minggu', style: TextStyle(fontSize: 10, color: GreenLoopColors.muted)),
            ])),
            const Icon(Icons.eco_outlined, size: 18, color: Color(0xFF85B68D)),
          ]),
          const SizedBox(height: 18),
          SizedBox(
            height: 122,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: List.generate(8, (index) {
                final value = weights[index];
                final ratio = maxWeight == 0 ? 0.0 : (value / maxWeight).clamp(0.0, 1.0);
                final current = index == 7;
                return Expanded(child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text(loading ? '·' : _formatNumber(value), style: TextStyle(fontSize: 8, color: current ? GreenLoopColors.circleGreen : GreenLoopColors.muted, fontWeight: current ? FontWeight.w700 : FontWeight.w500)),
                    const SizedBox(height: 5),
                    Expanded(child: Align(alignment: Alignment.bottomCenter, child: Container(
                      width: 14,
                      height: 82 * (loading ? 0.04 : (ratio == 0 ? 0.035 : ratio)),
                      decoration: BoxDecoration(
                        color: current ? GreenLoopColors.circleGreen : const Color(0xFFA8D4AE),
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ))),
                    const SizedBox(height: 7),
                    Text('M${index + 1}', style: TextStyle(fontSize: 9, color: current ? GreenLoopColors.circleGreen : GreenLoopColors.muted, fontWeight: current ? FontWeight.w700 : FontWeight.w500)),
                  ]),
                ));
              }),
            ),
          ),
          const SizedBox(height: 5),
          const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('7 minggu lalu', style: TextStyle(fontSize: 9, color: GreenLoopColors.muted)),
            Text('Minggu ini', style: TextStyle(fontSize: 9, color: GreenLoopColors.circleGreen, fontWeight: FontWeight.w600)),
          ]),
        ],
      ),
    );
  }
}

class _ImpactCard extends StatelessWidget {
  const _ImpactCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: GreenLoopColors.border),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 27,
            height: 27,
            decoration: BoxDecoration(
              color: switch (label) {
                'Limbah' => const Color(0xFFE5F2E3),
                'CO2e dicegah' => const Color(0xFFE4F0FC),
                _ => const Color(0xFFFFF0D9),
              },
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: GreenLoopColors.circleGreen),
          ),
          const SizedBox(height: 9),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 9, color: GreenLoopColors.muted),
          ),
        ],
      ),
    ),
  );
}

class _ActivePickupCard extends StatelessWidget {
  const _ActivePickupCard({
    required this.pickup,
    required this.loading,
    this.onTap,
  });

  final MitraActivePickup? pickup;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: GreenLoopColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: loading
          ? const Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 12),
                Text(
                  'Memuat penjemputan…',
                  style: TextStyle(color: GreenLoopColors.muted, fontSize: 12),
                ),
              ],
            )
          : pickup == null
          ? const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.inbox_outlined, color: GreenLoopColors.circleGreen),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Belum ada penjemputan aktif',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Pengajuan yang menunggu atau sedang diproses akan tampil di sini.',
                        style: TextStyle(
                          color: GreenLoopColors.muted,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${pickup!.code} · ${pickup!.wasteTypeLabel}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    _PickupStatusPill(
                      label: pickup!.statusLabel,
                      status: pickup!.status,
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  '${dateLabel(pickup!.pickupDate)} · ${slotLabel(pickup!.timeSlot)} WIB · ${_formatNumber(pickup!.estimatedWeight)} kg',
                  style: const TextStyle(
                    color: GreenLoopColors.muted,
                    fontSize: 11,
                  ),
                ),
                if (pickup!.courierName != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Kurir: ${pickup!.courierName}',
                    style: const TextStyle(
                      color: GreenLoopColors.forest2,
                      fontSize: 11,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _DashboardPickupProgress(pickup: pickup!),
              ],
            ),
    );

    if (loading || pickup == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: content,
    );
  }
}

class _DashboardPickupProgress extends StatelessWidget {
  const _DashboardPickupProgress({required this.pickup});

  final MitraActivePickup pickup;

  int get _completedSteps => switch (pickup.status) {
    'COMPLETED' => 4,
    'IN_PROGRESS' || 'SCHEDULED' => 2,
    'APPROVED' => (pickup.courierName?.trim().isNotEmpty ?? false) ? 2 : 1,
    _ => 0,
  };

  bool get _stopped =>
      pickup.status == 'REJECTED' || pickup.status == 'CANCELLED';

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
      Icons.check,
    ];
    final completed = _completedSteps;

    return Container(
      padding: const EdgeInsets.fromLTRB(9, 10, 9, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F8F3),
        borderRadius: BorderRadius.circular(12),
      ),
      // Tinggi mengikuti label: di ponsel teks minimal 12 px dan bisa dua baris.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final lineInset = constraints.maxWidth / 8 + 10;
          return Stack(
            children: [
              Positioned(
                left: lineInset,
                right: lineInset,
                top: 9,
                child: Row(
                  children: [
                    for (var index = 0; index < labels.length - 1; index++)
                      Expanded(
                        child: Container(
                          height: 2,
                          color: index < completed
                              ? GreenLoopColors.circleGreen
                              : GreenLoopColors.border,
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
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _stopped && index == 0
                                  ? GreenLoopColors.red100
                                  : index < completed
                                  ? GreenLoopColors.circleGreen
                                  : index == completed && !_stopped
                                  ? const Color(0xFFDCEFE0)
                                  : Colors.white,
                              border: index == completed && !_stopped
                                  ? Border.all(
                                      color: GreenLoopColors.circleGreen,
                                      width: 1.4,
                                    )
                                  : null,
                            ),
                            child: Icon(
                              _stopped && index == 0
                                  ? Icons.close
                                  : index < completed
                                  ? Icons.check
                                  : icons[index],
                              size: 11,
                              color: _stopped && index == 0
                                  ? GreenLoopColors.red
                                  : index < completed
                                  ? Colors.white
                                  : index == completed
                                  ? GreenLoopColors.circleGreen
                                  : GreenLoopColors.muted,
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
                              fontWeight: index == completed && !_stopped
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: index < completed
                                  ? GreenLoopColors.forest2
                                  : index == completed && !_stopped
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
      ),
    );
  }
}

class _PickupStatusPill extends StatelessWidget {
  const _PickupStatusPill({required this.label, required this.status});

  final String label;
  final String status;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: statusTone(status).background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: statusTone(status).foreground,
        fontSize: 9,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _DashboardErrorCard extends StatelessWidget {
  const _DashboardErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: GreenLoopColors.border),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      children: [
        const Icon(Icons.cloud_off_outlined, color: GreenLoopColors.forest2),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'Dashboard gagal dimuat: $message',
            style: const TextStyle(fontSize: 11, color: GreenLoopColors.muted),
          ),
        ),
        IconButton(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          tooltip: 'Coba lagi',
        ),
      ],
    ),
  );
}

String _formatNumber(double value) => decimalLabel(value);

String _formatInteger(int value) => value.toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => '.',
);
