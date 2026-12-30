import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_client.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../../../shared/format_labels.dart';
import '../../../shared/widgets/cancel_order_dialog.dart';
import '../../../shared/widgets/payment_celebration_dialog.dart';
import '../../../core/widgets/delivery_address_picker.dart';
import '../../auth/services/auth_service.dart';
import '../../mitra/data/mitra_shop_service.dart';
import '../../mitra/presentation/mitra_orders_page.dart';
import '../../waste_reward/data/reward_service.dart'
    show rewardWholesaleMinItems;
import '../../../shared/theme/status_colors.dart';

class ConsumerDashboardPage extends StatefulWidget {
  const ConsumerDashboardPage({
    required this.authService,
    required this.onOpenCatalog,
    required this.onOpenOrders,
    super.key,
  });

  final AuthService? authService;
  final VoidCallback onOpenCatalog;
  final VoidCallback onOpenOrders;

  @override
  State<ConsumerDashboardPage> createState() => _ConsumerDashboardPageState();
}

class _ConsumerDashboardPageState extends State<ConsumerDashboardPage> {
  late final _service = MitraShopService(
    widget.authService ?? defaultAuthService,
  );
  List<ShopOrder> _orders = const [];
  List<ShopReview> _reviews = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await _service.orders();
      if (!mounted) return;
      setState(() => _orders = orders);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
      return;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    try {
      final reviews = await _service.publicReviews();
      if (mounted) setState(() => _reviews = reviews);
    } catch (_) {
      // The dashboard remains useful when the public review feed is offline.
      if (mounted) setState(() => _reviews = const []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userName = widget.authService?.currentUser?.user.displayName.trim();
    final greeting = userName == null || userName.isEmpty
        ? 'Halo, GreenLooper!'
        : 'Halo, $userName!';
    final openOrders = _orders
        .where(
          (order) =>
              !{'DELIVERED', 'PICKED_UP', 'CANCELLED'}.contains(order.status),
        )
        .toList(growable: false);
    final readyToReview = _orders.where((order) => order.canReview).toList();
    final recentOrders = _orders.take(2).toList(growable: false);

    return Scaffold(
      backgroundColor: GreenLoopColors.surface,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [Text('Beranda')],
        ),
        // Sejajar dengan tepi kartu di bawahnya.
        actionsPadding: const EdgeInsets.only(right: 10),
        actions: [
          IconButton.filledTonal(
            onPressed: _load,
            style: IconButton.styleFrom(
              foregroundColor: GreenLoopColors.forest2,
              backgroundColor: const Color(0xFFE6F3E8),
            ),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 520),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) => Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, 10 * (1 - value)),
                  child: child,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          greeting,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: GreenLoopColors.textInk,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Belanja lebih bijak, hidupkan kembali sumber daya.',
                          style: TextStyle(
                            color: GreenLoopColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const _ConsumerWaveEmoji(),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF123A20),
                    Color(0xFF145B42),
                    Color(0xFF14745D),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x24123A20),
                    blurRadius: 20,
                    offset: Offset(0, 9),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Stack(
                  children: [
                    Positioned(
                      right: -48,
                      top: -66,
                      child: Container(
                        width: 170,
                        height: 170,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .055),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 24,
                      bottom: -66,
                      child: Container(
                        width: 130,
                        height: 130,
                        decoration: BoxDecoration(
                          color: const Color(0xFFB6E07A).withValues(alpha: .08),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'PILIHAN RAMAH LINGKUNGAN',
                                  style: TextStyle(
                                    color: GreenLoopColors.leaf,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: .45,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                const Text(
                                  'Kebutuhan bersih, dampak lebih baik.',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    height: 1.28,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 11),
                                TextButton.icon(
                                  onPressed: widget.onOpenCatalog,
                                  style: TextButton.styleFrom(
                                    foregroundColor: GreenLoopColors.deepForest,
                                    backgroundColor: GreenLoopColors.leaf,
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 9,
                                    ),
                                    shape: const StadiumBorder(),
                                  ),
                                  icon: const Icon(
                                    Icons.shopping_bag_outlined,
                                    size: 15,
                                  ),
                                  label: const Text(
                                    'Jelajahi katalog',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: const Color(0xFF55C590)
                                  .withValues(alpha: .19),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: .1),
                              ),
                            ),
                            child: const Icon(
                              Icons.eco_outlined,
                              color: GreenLoopColors.leaf,
                              size: 37,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(25),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 10),
                      Text(
                        'Memuat pesanan...',
                        style: TextStyle(
                          fontSize: 11,
                          color: GreenLoopColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (_error != null)
              _DashboardNotice(
                icon: Icons.cloud_off_outlined,
                title: 'Ringkasan belum tersedia',
                body: _error!,
                action: TextButton(
                  onPressed: _load,
                  child: const Text('Coba lagi'),
                ),
              )
            else ...[
              Row(
                children: [
                  _ConsumerStat(
                    icon: Icons.local_shipping_outlined,
                    value: '${openOrders.length}',
                    label: 'Pesanan berjalan',
                    tint: const Color(0xFFEAF3FC),
                    iconTint: const Color(0xFF4587C6),
                  ),
                  const SizedBox(width: 9),
                  _ConsumerStat(
                    icon: Icons.rate_review_outlined,
                    value: '${readyToReview.length}',
                    label: 'Menunggu ulasan',
                    tint: const Color(0xFFFFF2E7),
                    iconTint: const Color(0xFFE39A3B),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _consumerSectionHeading(
                '\u{1F4E6}',
                'Pesanan terbaru',
                action: 'Semua pesanan',
                onTap: widget.onOpenOrders,
              ),
              const SizedBox(height: 9),
              if (recentOrders.isEmpty)
                _DashboardNotice(
                  icon: Icons.shopping_bag_outlined,
                  title: 'Belum ada pesanan',
                  body: 'Pesananmu akan muncul di sini setelah checkout.',
                  action: TextButton(
                    onPressed: widget.onOpenCatalog,
                    // Tulisan sejajar dengan teks di atasnya.
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      minimumSize: const Size(0, 40),
                    ),
                    child: const Text('Mulai belanja'),
                  ),
                )
              else
                for (final order in recentOrders)
                  _ConsumerDashboardOrder(
                    order: order,
                    onTap: widget.onOpenOrders,
                  ),
              const SizedBox(height: 18),
              _consumerSectionHeading('\u{1F4AC}', 'Cerita dari konsumen'),
              const SizedBox(height: 9),
              if (_reviews.isEmpty)
                const _DashboardNotice(
                  icon: Icons.star_outline_rounded,
                  title: 'Ulasan konsumen segera hadir',
                  body: 'Setelah pesanan diterima, bagikan pengalamanmu. Ulasan yang dikirim akan tampil di sini untuk semua konsumen.',
                )
              else
                for (final review in _reviews.take(5))
                  _PublicReviewCard(review: review),
              if (readyToReview.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Ada ${readyToReview.length} pesanan yang sudah diterima dan siap kamu ulas.',
                  style: const TextStyle(
                    fontSize: 11,
                    color: GreenLoopColors.muted,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _ConsumerWaveEmoji extends StatefulWidget {
  const _ConsumerWaveEmoji();

  @override
  State<_ConsumerWaveEmoji> createState() => _ConsumerWaveEmojiState();
}

class _ConsumerWaveEmojiState extends State<_ConsumerWaveEmoji>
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
    child: const Text('\u{1F44B}', style: TextStyle(fontSize: 23)),
  );
}

class _ConsumerStat extends StatelessWidget {
  const _ConsumerStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.tint,
    required this.iconTint,
  });
  final IconData icon;
  final String value;
  final String label;
  final Color tint;
  final Color iconTint;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: tint,
        border: Border.all(color: iconTint.withValues(alpha: .17)),
        borderRadius: BorderRadius.circular(19),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A193225),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .8),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: iconTint, size: 19),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  label,
                  maxLines: 2,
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
    ),
  );
}

class _ConsumerDashboardOrder extends StatelessWidget {
  const _ConsumerDashboardOrder({required this.order, required this.onTap});
  final ShopOrder order;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final status = _orderStatus(order);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: status.$2.withValues(alpha: .2)),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A193225),
              blurRadius: 11,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: status.$2.withValues(alpha: .11),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                Icons.inventory_2_outlined,
                color: status.$2,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    orderCodeLabel(order.id),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      color: GreenLoopColors.textInk,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    order.items.take(2).map((item) => item.name).join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      color: GreenLoopColors.muted,
                    ),
                  ),
                  Text(
                    _money(order.amount),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: GreenLoopColors.forest2,
                    ),
                  ),
                ],
              ),
            ),
            _statusPill(status.$1, status.$2),
          ],
        ),
      ),
    );
  }
}

class _PublicReviewCard extends StatelessWidget {
  const _PublicReviewCard({required this.review, this.showProductNames = true});
  final ShopReview review;
  final bool showProductNames;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFEFB),
      border: Border.all(color: const Color(0xFFF0E8D6)),
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0A7A5B26),
          blurRadius: 11,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: GreenLoopColors.amber100,
              child: Text(
                review.reviewer.isEmpty
                    ? 'G'
                    : review.reviewer[0].toUpperCase(),
                style: const TextStyle(
                  color: GreenLoopColors.forest2,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    review.reviewer,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (showProductNames && review.productNames.isNotEmpty)
                    Text(
                      review.productNames.take(2).join(', '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9,
                        color: GreenLoopColors.muted,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              _date(review.createdAt),
              style: const TextStyle(fontSize: 9, color: GreenLoopColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: GreenLoopColors.amber100,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(
              5,
              (index) => Icon(
                index < review.rating
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: const Color(0xFFE5A72B),
                size: 16,
              ),
            ),
          ),
        ),
        if (review.comment.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            review.comment,
            style: const TextStyle(fontSize: 11, height: 1.4),
          ),
        ],
      ],
    ),
  );
}

class _DashboardNotice extends StatelessWidget {
  const _DashboardNotice({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });
  final IconData icon;
  final String title;
  final String body;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: _cardDecoration(),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 19,
          backgroundColor: GreenLoopColors.mint,
          child: Icon(icon, color: GreenLoopColors.forest2, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                body,
                style: const TextStyle(
                  fontSize: 10,
                  color: GreenLoopColors.muted,
                  height: 1.4,
                ),
              ),
              if (action != null)
                Align(alignment: Alignment.centerLeft, child: action!),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _consumerSectionHeading(
  String emoji,
  String title, {
  String? action,
  VoidCallback? onTap,
}) => Row(
  children: [
    Container(
      width: 31,
      height: 31,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E8),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Text(emoji, style: const TextStyle(fontSize: 16)),
    ),
    const SizedBox(width: 8),
    Expanded(
      child: Text(
        title,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    if (action != null)
      TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
        child: Text(action, style: const TextStyle(fontSize: 10)),
      ),
  ],
);

String _orderFilterEmoji(String filter) => switch (filter) {
  'Belum Bayar' => '\u{1F4B3}',
  'Diproses' => '\u{23F3}',
  'Dikirim' => '\u{1F69A}',
  'Terkirim' => '\u{1F4E6}',
  _ => '\u{1F6CD}',
};

Color _orderFilterColor(String filter) => switch (filter) {
  'Belum Bayar' => const Color(0xFF8A5300),
  'Diproses' => const Color(0xFF1D5FA8),
  'Dikirim' => const Color(0xFF1D5FA8),
  'Terkirim' => const Color(0xFF1B6A3C),
  _ => GreenLoopColors.forest2,
};

/// Consumer-facing commerce screens. Catalog/cart/order data are loaded from
/// the same authenticated Django endpoints used by the Mitra shop.
class ConsumerCatalogPage extends StatefulWidget {
  const ConsumerCatalogPage({
    required this.authService,
    this.mitraCheckout = false,
    this.onLoginRequired,
    super.key,
  });
  final AuthService? authService;
  final bool mitraCheckout;

  /// Diisi untuk tamu yang belum masuk: produk tetap bisa dilihat, sedangkan
  /// aksi yang butuh akun (keranjang, favorit) memanggil ini.
  final VoidCallback? onLoginRequired;

  @override
  State<ConsumerCatalogPage> createState() => _ConsumerCatalogPageState();
}

class _ConsumerCatalogPageState extends State<ConsumerCatalogPage> {
  late final MitraShopService _service = MitraShopService(
    widget.authService ?? defaultAuthService,
  );
  final _search = TextEditingController();
  Timer? _debounce;
  List<ShopProduct> _products = const [];

  /// Tetap lengkap saat hasil pencarian kosong, supaya pilihan tidak hilang.
  final Set<String> _categories = {};
  int _cartCount = 0;
  bool _loading = true;
  String? _error;
  String _category = 'Semua';
  String _sort = 'popular';
  bool _favoritesOnly = false;
  final Set<int> _favoriteUpdates = <int>{};

  bool get _isGuest => widget.onLoginRequired != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _service.products(search: _search.text, sort: _sort),
        if (!_isGuest) _service.cart(),
      ]);
      if (!mounted) return;
      setState(() {
        _products = results[0] as List<ShopProduct>;
        _categories.addAll([
          for (final product in _products)
            if (product.category.trim().isNotEmpty) product.category.trim(),
        ]);
        if (!_isGuest) _cartCount = (results[1] as ShopCart).count;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _searchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _load);
  }

  Future<void> _add(ShopProduct product, {int quantity = 1}) async {
    if (_isGuest) return widget.onLoginRequired!();
    try {
      await _service.add(product.id, quantity: quantity);
      if (mounted) {
        setState(() => _cartCount += quantity);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${product.name} ditambahkan ke keranjang')),
        );
        // Reconcile the badge with the server cart instead of leaving a
        // locally guessed count after a successful add.
        try {
          final cart = await _service.cart();
          if (mounted) setState(() => _cartCount = cart.count);
        } catch (_) {
          // The add already succeeded; keep the optimistic count visible.
        }
      }
    } catch (e) {
      if (mounted) _message('$e');
    }
  }

  void _message(String value) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));

  Future<void> _toggleFavorite(ShopProduct product) async {
    if (_isGuest) return widget.onLoginRequired!();
    if (_favoriteUpdates.contains(product.id)) return;
    setState(() => _favoriteUpdates.add(product.id));
    try {
      final response = await _service.toggleFavorite(product.id);
      if (!mounted) return;
      final index = _products.indexWhere((item) => item.id == product.id);
      if (index < 0) return;
      final favorited =
          response['is_favorited'] as bool? ??
          response['favorited'] as bool? ??
          !product.isFavorited;
      final count = response['favorite_count'];
      setState(() {
        _products[index] = _products[index].copyWith(
          isFavorited: favorited,
          favoriteCount: count is num
              ? count.toInt()
              : (_products[index].favoriteCount + (favorited ? 1 : -1))
                    .clamp(0, 1 << 31)
                    .toInt(),
        );
      });
    } catch (e) {
      if (mounted) _message('$e');
    } finally {
      if (mounted) setState(() => _favoriteUpdates.remove(product.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = _categories.toList()..sort();
    final visibleProducts = _category == 'Semua'
        ? _products
        : _products.where((product) => product.category == _category).toList();
    final filteredProducts = _favoritesOnly
        ? visibleProducts.where((product) => product.isFavorited).toList()
        : visibleProducts;
    return Scaffold(
      backgroundColor: GreenLoopColors.surface,
      appBar: AppBar(
        toolbarHeight: 62,
        titleSpacing: 18,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Katalog Produk', style: TextStyle(fontSize: 16)),
            Text(
              'Sabun eco-enzyme · ${filteredProducts.length} produk',
              style: const TextStyle(
                fontSize: 10,
                color: GreenLoopColors.muted,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Keranjang ($_cartCount)',
            onPressed:
                widget.onLoginRequired ??
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ConsumerCartPage(
                      authService: widget.authService,
                      mitraCheckout: widget.mitraCheckout,
                    ),
                  ),
                ).then((_) => _load()),
            icon: Badge(
              isLabelVisible: _cartCount > 0,
              label: Text('$_cartCount'),
              child: const Icon(Icons.shopping_cart_outlined),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 7),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: _searchChanged,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      hintText: 'Cari produk sabun',
                      prefixIcon: Icon(Icons.search, size: 19),
                      contentPadding: EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 42,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      backgroundColor: GreenLoopColors.forest2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => _showCategoryPicker(categories),
                    child: const Icon(Icons.tune, size: 19),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: ['Semua', ...categories]
                  .map(
                    (category) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          category,
                          style: const TextStyle(fontSize: 10),
                        ),
                        selected: _category == category,
                        onSelected: (_) => setState(() => _category = category),
                        visualDensity: VisualDensity.compact,
                        showCheckmark: false,
                        labelPadding: const EdgeInsets.symmetric(horizontal: 5),
                        selectedColor: GreenLoopColors.forest2,
                        backgroundColor: Colors.white,
                        labelStyle: TextStyle(
                          color: _category == category
                              ? Colors.white
                              : GreenLoopColors.ink,
                          fontWeight: FontWeight.w600,
                        ),
                        side: BorderSide(
                          color: _category == category
                              ? GreenLoopColors.forest2
                              : GreenLoopColors.border,
                        ),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                FilterChip(
                  label: const Text('Favorit', style: TextStyle(fontSize: 10)),
                  avatar: const Icon(Icons.favorite, size: 14),
                  selected: _favoritesOnly,
                  onSelected: (value) => _isGuest
                      ? widget.onLoginRequired!()
                      : setState(() => _favoritesOnly = value),
                  visualDensity: VisualDensity.compact,
                  showCheckmark: false,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Urutkan', style: TextStyle(fontSize: 10)),
                    const SizedBox(width: 6),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _sort,
                        isDense: true,
                        style: const TextStyle(
                          fontFamily: GreenLoopTypography.fontFamily,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: GreenLoopColors.ink,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'popular',
                            child: Text('Nama produk'),
                          ),
                          DropdownMenuItem(
                            value: 'favorites',
                            child: Text('Paling difavoritkan'),
                          ),
                          DropdownMenuItem(
                            value: 'sold',
                            child: Text('Terlaris'),
                          ),
                          DropdownMenuItem(
                            value: 'rating',
                            child: Text('Rating tertinggi'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _sort = value);
                          _load();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: GreenLoopColors.green50,
              border: Border.all(color: GreenLoopColors.border),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 15,
                  color: GreenLoopColors.forest2,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Harga yang tampil adalah harga ${widget.mitraCheckout ? 'grosir khusus Mitra' : 'Konsumen'}. Ongkir dihitung saat checkout.',
                    style: const TextStyle(
                      fontSize: 9,
                      height: 1.25,
                      color: GreenLoopColors.forest2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? _empty('Katalog belum dapat dimuat', _error!, retry: _load)
                : _products.isEmpty && _search.text.trim().isEmpty
                ? _empty(
                    'Produk belum tersedia',
                    'Produk yang diterbitkan Admin akan tampil di sini.',
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: filteredProducts.isEmpty
                        ? ListView(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            children: [
                              const SizedBox(height: 50),
                              if (_favoritesOnly &&
                                  _search.text.trim().isEmpty &&
                                  _category == 'Semua')
                                _inlineEmpty(
                                  'Belum ada produk favorit',
                                  'Tekan ikon hati di produk untuk menyimpannya di sini.',
                                  icon: Icons.favorite_border,
                                )
                              else
                                _inlineEmpty(
                                  'Produk tidak ditemukan',
                                  'Coba kategori atau kata pencarian lain.',
                                ),
                            ],
                          )
                        : LayoutBuilder(
                            builder: (context, gridConstraints) {
                              final columns = gridConstraints.maxWidth >= 1000
                                  ? 4
                                  : gridConstraints.maxWidth >= 680
                                  ? 3
                                  : 2;
                              return GridView.builder(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  1,
                                  14,
                                  14,
                                ),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: columns,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                      childAspectRatio: columns >= 3 ? .8 : .62,
                                    ),
                                itemCount: filteredProducts.length,
                                itemBuilder: (context, index) {
                                  final product = filteredProducts[index];
                                  return _ProductCard(
                                    product: product,
                                    mitraCheckout: widget.mitraCheckout,
                                    onFavorite: () => _toggleFavorite(product),
                                    onOpen: () => showModalBottomSheet<void>(
                                      context: context,
                                      isScrollControlled: true,
                                      backgroundColor: Colors.transparent,
                                      builder: (_) => _ProductDetail(
                                        product: product,
                                        service: _service,
                                        isGuest: _isGuest,
                                        isMitra: widget.mitraCheckout,
                                        onAdd: (quantity) async {
                                          Navigator.pop(context);
                                          await _add(
                                            product,
                                            quantity: quantity,
                                          );
                                        },
                                      ),
                                    ),
                                    onAdd: () => _add(product),
                                  );
                                },
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCategoryPicker(List<String> categories) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          children: [
            const Text(
              'Pilih jenis produk',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final category in ['Semua', ...categories])
              ListTile(
                dense: true,
                title: Text(category, style: const TextStyle(fontSize: 13)),
                trailing: _category == category
                    ? const Icon(Icons.check, color: GreenLoopColors.forest2)
                    : null,
                onTap: () => Navigator.pop(context, category),
              ),
          ],
        ),
      ),
    );
    if (chosen != null && mounted) setState(() => _category = chosen);
  }
}

class ConsumerCartPage extends StatefulWidget {
  const ConsumerCartPage({
    required this.authService,
    this.mitraCheckout = false,
    super.key,
  });
  final AuthService? authService;
  final bool mitraCheckout;
  @override
  State<ConsumerCartPage> createState() => _ConsumerCartPageState();
}

class _ConsumerCartPageState extends State<ConsumerCartPage> {
  late final _service = MitraShopService(
    widget.authService ?? defaultAuthService,
  );
  ShopCart? _cart;
  String? _error;
  bool _loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final value = await _service.cart();
      if (mounted) setState(() => _cart = value);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _quantity(ShopCartLine line, int amount) async {
    try {
      if (amount <= 0) {
        await _service.remove(line.id);
      } else {
        await _service.updateQuantity(line.id, amount);
      }
      await _load();
    } catch (e) {
      if (mounted) _showMessage(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: GreenLoopColors.surface,
    appBar: AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Keranjang', style: TextStyle(fontSize: 16)),
          if (_cart != null)
            Text(
              '${_cart!.count} produk · ${gramsLabel(_cart!.weightGrams)}',
              style: const TextStyle(
                fontSize: 10,
                color: GreenLoopColors.muted,
                fontWeight: FontWeight.w400,
              ),
            ),
        ],
      ),
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? _empty('Keranjang belum dapat dimuat', _error!, retry: _load)
        : _cart!.items.isEmpty
        ? _empty(
            'Keranjang masih kosong',
            'Pilih produk dari katalog untuk mulai belanja.',
          )
        : Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    for (final line in _cart!.items)
                      Container(
                        margin: const EdgeInsets.only(bottom: 9),
                        padding: const EdgeInsets.all(8),
                        decoration: _cardDecoration(),
                        child: Row(
                          children: [
                            _ProductImage(url: line.imageUrl, size: 54),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    line.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${line.weightGrams} g',
                                    style: const TextStyle(
                                      color: GreenLoopColors.muted,
                                      fontSize: 9,
                                    ),
                                  ),
                                  Text(
                                    _money(line.lineTotal),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: GreenLoopColors.forest2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _QuantityControl(
                              value: line.quantity,
                              minus: () => _quantity(line, line.quantity - 1),
                              plus: () => _quantity(line, line.quantity + 1),
                            ),
                          ],
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: _cardDecoration(),
                      child: Column(
                        children: [
                          _priceRow('Subtotal', _money(_cart!.subtotal)),
                          _priceRow(
                            'Ongkir & voucher',
                            'Dihitung saat checkout',
                          ),
                          const Divider(),
                          _priceRow(
                            'Total sementara',
                            _money(_cart!.subtotal),
                            bold: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () =>
                          Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ConsumerCheckoutPage(
                                service: _service,
                                cart: _cart!,
                                mitraCheckout: widget.mitraCheckout,
                              ),
                            ),
                          ).then((success) {
                            if (success == true) _load();
                          }),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: GreenLoopColors.forest2,
                      ),
                      child: const Text('Lanjut ke Checkout'),
                    ),
                  ),
                ),
              ),
            ],
          ),
  );
}

class ConsumerCheckoutPage extends StatefulWidget {
  const ConsumerCheckoutPage({
    required this.service,
    required this.cart,
    this.mitraCheckout = false,
    super.key,
  });
  final MitraShopService service;
  final ShopCart cart;
  final bool mitraCheckout;
  @override
  State<ConsumerCheckoutPage> createState() => _ConsumerCheckoutPageState();
}

class _ConsumerCheckoutPageState extends State<ConsumerCheckoutPage> {
  static const _mapStart = LatLng(-6.2, 106.8);
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _destinationQuery = TextEditingController();
  Timer? _timer;
  int _destinationSearchGeneration = 0;
  String _mapAddressQuery = '';
  List<ShopDestination> _destinations = const [];
  ShopDestination? _destination;
  DeliveryAddressSelection? _shippingPoint;
  List<ShopShippingOption> _options = const [];
  ShopShippingOption? _selected;
  List<ConsumerCheckoutVoucher> _consumerVouchers = const [];
  ConsumerCheckoutVoucher? _consumerVoucher;
  ShopVoucherPreview? _consumerVoucherPreview;
  bool _loadingConsumerVouchers = false, _applyingConsumerVoucher = false;
  bool _voucherLoadFailed = false;
  int _voucherGeneration = 0;
  String _fulfillmentMethod = 'courier';
  DateTime? _pickupDate;
  bool _searching = false, _quoting = false, _submitting = false;
  bool _checkoutOutcomeUncertain = false;
  String? _error;

  int get _shippingCost =>
      _fulfillmentMethod == 'courier' ? (_selected?.cost ?? 0) : 0;

  int get _goodsDiscount => _consumerVoucherPreview?.goodsDiscount ?? 0;

  /// Tidak pernah melebihi ongkir yang sedang tampil, sama seperti server.
  int get _shippingDiscount => (_consumerVoucherPreview?.shippingDiscount ?? 0)
      .clamp(0, _shippingCost)
      .toInt();

  int get _totalDue {
    return (widget.cart.subtotal +
            _shippingCost -
            _goodsDiscount -
            _shippingDiscount)
        .clamp(0, 1 << 31)
        .toInt();
  }

  @override
  void initState() {
    super.initState();
    _loadConsumerVouchers();
  }

  Future<void> _loadConsumerVouchers() async {
    setState(() {
      _loadingConsumerVouchers = true;
      _voucherLoadFailed = false;
    });
    try {
      final vouchers = widget.mitraCheckout
          ? await widget.service.mitraCheckoutVouchers(
              subtotal: widget.cart.subtotal,
              itemCount: widget.cart.count,
            )
          : await widget.service.consumerCheckoutVouchers(
              subtotal: widget.cart.subtotal,
            );
      if (mounted) setState(() => _consumerVouchers = vouchers);
    } catch (_) {
      // The checkout remains usable when no consumer campaign is configured.
      if (mounted) setState(() => _voucherLoadFailed = widget.mitraCheckout);
    } finally {
      if (mounted) setState(() => _loadingConsumerVouchers = false);
    }
  }

  Future<void> _applyConsumerVoucher(ConsumerCheckoutVoucher voucher) async {
    if (_voucherBlockedReason(voucher) != null) return;
    final generation = ++_voucherGeneration;
    setState(() {
      _applyingConsumerVoucher = true;
      _consumerVoucher = voucher;
      _consumerVoucherPreview = null;
    });
    try {
      final preview = await widget.service.previewRewardVoucher(
        code: voucher.code,
        subtotal: widget.cart.subtotal,
        shippingCost: _shippingCost,
        wholesaleOrder:
            widget.mitraCheckout &&
            widget.cart.count >= rewardWholesaleMinItems,
      );
      if (mounted && generation == _voucherGeneration) {
        setState(() => _consumerVoucherPreview = preview);
      }
    } catch (error) {
      if (mounted && generation == _voucherGeneration) {
        setState(() {
          _consumerVoucher = null;
          _consumerVoucherPreview = null;
          _error = '$error';
        });
      }
    } finally {
      if (mounted && generation == _voucherGeneration) {
        setState(() => _applyingConsumerVoucher = false);
      }
    }
  }

  /// Alasan voucher belum bisa dipakai di pesanan ini, atau null bila bisa.
  String? _voucherBlockedReason(ConsumerCheckoutVoucher voucher) {
    final missing = voucher.minimumSubtotal - widget.cart.subtotal;
    if (missing > 0) {
      return 'Tambah belanja ${_money(missing)} lagi · min. ${_money(voucher.minimumSubtotal)}';
    }
    if (voucher.isWholesale && widget.cart.count < rewardWholesaleMinItems) {
      return 'Khusus pesanan grosir min. $rewardWholesaleMinItems produk';
    }
    if (voucher.isShipping) {
      if (_fulfillmentMethod != 'courier') {
        return 'Hanya untuk pengiriman dengan kurir';
      }
      if (_selected == null) return 'Pilih layanan kurir dulu';
    }
    return voucher.isEligible ? null : 'Belum bisa dipakai di pesanan ini';
  }

  void _selectShipping(ShopShippingOption? option) {
    setState(() => _selected = option);
    // Potongan ongkir bergantung pada tarif kurir, jadi minta hitungan baru.
    final voucher = _consumerVoucher;
    if (voucher != null && voucher.isShipping) _applyConsumerVoucher(voucher);
  }

  void _removeConsumerVoucher() {
    _voucherGeneration++;
    setState(() {
      _applyingConsumerVoucher = false;
      _consumerVoucher = null;
      _consumerVoucherPreview = null;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _destinationQuery.dispose();
    super.dispose();
  }

  void _search(String query) {
    _timer?.cancel();
    final generation = ++_destinationSearchGeneration;
    setState(() {
      // Titik yang sudah dikunci tetap dipakai walau wilayah ongkir diganti.
      _destination = null;
      _options = const [];
      _selected = null;
      _quoting = false;
      _error = null;
    });
    if (query.trim().length < 2) {
      setState(() {
        _destinations = const [];
        _searching = false;
      });
      return;
    }
    _timer = Timer(const Duration(milliseconds: 350), () async {
      setState(() {
        _searching = true;
        _error = null;
      });
      try {
        final found = await widget.service.searchDestinations(query.trim());
        if (!mounted || generation != _destinationSearchGeneration) return;
        setState(() => _destinations = found);
      } catch (e) {
        await _refreshSessionIfRejected(e);
        if (mounted && generation == _destinationSearchGeneration) {
          setState(() {
            _destinations = const [];
            _error = '$e';
          });
        }
      } finally {
        if (mounted && generation == _destinationSearchGeneration) {
          setState(() => _searching = false);
        }
      }
    });
  }

  void _onShippingPointChanged(DeliveryAddressSelection? point) {
    setState(() => _shippingPoint = point);
    // Match Django checkout: confirming a pin only saves precise coordinates.
    // The RajaOngkir destination and quote come from the explicit first-field
    // selection, so changing the pin must not issue another destination lookup.
  }

  void _onDestinationInput(String query) {
    if (_shippingPoint == null) setState(() => _mapAddressQuery = query);
    _search(query);
  }

  Future<void> _quote() async {
    if (_destination == null) return;
    final requestedDestinationId = _destination!.id;
    setState(() {
      _quoting = true;
      _error = null;
      _options = const [];
      _selected = null;
    });
    try {
      final options = widget.mitraCheckout
          ? await widget.service.shippingOptions(requestedDestinationId)
          : await widget.service.allShippingOptions(requestedDestinationId);
      if (mounted && _destination?.id == requestedDestinationId) {
        setState(() {
          _options = options;
          if (options.isEmpty) {
            _error = 'Tidak ada layanan kurir untuk tujuan ini.';
          }
        });
      }
    } catch (e) {
      await _refreshSessionIfRejected(e);
      if (mounted && _destination?.id == requestedDestinationId) {
        setState(() => _error = '$e');
      }
    } finally {
      if (mounted && _destination?.id == requestedDestinationId) {
        setState(() => _quoting = false);
      }
    }
  }

  Future<void> _refreshSessionIfRejected(Object error) async {
    if (error is ApiException &&
        (error.statusCode == 401 ||
            error.statusCode == 403 ||
            error.isLoginRedirect)) {
      await widget.service.authService.checkSession(force: true);
    }
  }

  Future<void> _choosePickupDate() async {
    final now = DateTime.now();
    final firstAvailableDate = _firstAvailablePickupDate(now);
    final selectedDate = _pickupDate;
    final initialDate =
        selectedDate == null ||
            selectedDate.isBefore(firstAvailableDate) ||
            selectedDate.weekday == DateTime.sunday
        ? firstAvailableDate
        : selectedDate;
    final picked = await showDatePicker(
      context: context,
      useRootNavigator: false,
      helpText: 'Pilih tanggal pengambilan',
      initialDate: initialDate,
      firstDate: firstAvailableDate,
      lastDate: firstAvailableDate.add(const Duration(days: 365)),
      selectableDayPredicate: (date) => date.weekday != DateTime.sunday,
      builder: (context, child) {
        final width = (MediaQuery.sizeOf(context).width - 32)
            .clamp(280.0, 360.0)
            .toDouble();
        return Center(
          child: SizedBox(width: width, child: child),
        );
      },
    );
    if (picked != null && mounted) setState(() => _pickupDate = picked);
  }

  bool _isWithinFactoryPickupHours(DateTime time) {
    final minuteOfDay = time.hour * 60 + time.minute;
    return minuteOfDay >= 8 * 60 && minuteOfDay <= 17 * 60;
  }

  DateTime _firstAvailablePickupDate(DateTime now) {
    var date = DateUtils.dateOnly(now);
    if (date.weekday == DateTime.sunday || !_isWithinFactoryPickupHours(now)) {
      date = date.add(const Duration(days: 1));
    }
    while (date.weekday == DateTime.sunday) {
      date = date.add(const Duration(days: 1));
    }
    return date;
  }

  void _setFulfillmentMethod(String method) {
    // Voucher ongkir akan hangus tanpa potongan bila barang diambil sendiri.
    if (method == 'self_pickup' && (_consumerVoucher?.isShipping ?? false)) {
      _removeConsumerVoucher();
    }
    setState(() {
      _fulfillmentMethod = method;
      _error = null;
      if (method == 'self_pickup') {
        _selected = null;
      }
    });
  }

  Future<void> _submit() async {
    if (_checkoutOutcomeUncertain) return;
    if (_name.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      setState(() => _error = 'Lengkapi nama penerima dan nomor WhatsApp.');
      return;
    }
    if (!RegExp(r'^08\d{8,11}$').hasMatch(_phone.text.trim())) {
      setState(
        () =>
            _error = 'Nomor WhatsApp harus diawali 08 dan berisi 10–13 digit.',
      );
      return;
    }
    if (_fulfillmentMethod == 'self_pickup' && _pickupDate == null) {
      setState(() => _error = 'Pilih tanggal pengambilan pesanan.');
      return;
    }
    if (_fulfillmentMethod == 'self_pickup' &&
        _pickupDate!.weekday == DateTime.sunday) {
      setState(
        () => _error = 'Pengambilan di toko tidak tersedia hari Minggu.',
      );
      return;
    }
    if (_fulfillmentMethod == 'self_pickup' &&
        DateUtils.isSameDay(_pickupDate, DateTime.now()) &&
        !_isWithinFactoryPickupHours(DateTime.now())) {
      setState(
        () => _error = 'Pengambilan di pabrik hanya tersedia pukul 08.00–17.00 WIB. Silakan pilih jadwal hari lain.',
      );
      return;
    }
    if (_fulfillmentMethod == 'courier') {
      if (_destination == null) {
        setState(
          () => _error = 'Pilih wilayah tujuan dari hasil pencarian agar ongkir kurir bisa dihitung.',
        );
        return;
      }
      if (_address.text.trim().isEmpty) {
        setState(
          () => _error =
              'Isi alamat jalan, nomor rumah, atau patokan pengiriman.',
        );
        return;
      }
      if (_shippingPoint == null) {
        setState(
          () => _error = 'Tentukan dan konfirmasi titik alamat di peta.',
        );
        return;
      }
      if (_selected == null) {
        setState(
          () => _error =
              'Pilih layanan kurir dari daftar ongkir sebelum membuat pesanan.',
        );
        return;
      }
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await widget.service.checkout(
        recipient: _name.text,
        phone: _phone.text,
        method: _fulfillmentMethod,
        address: _fulfillmentMethod == 'courier'
            ? _shippingPoint!.addressForOrder(_address.text)
            : '',
        destinationId: _fulfillmentMethod == 'courier' ? _destination!.id : '',
        destinationLabel: _fulfillmentMethod == 'courier'
            ? _destination!.label
            : '',
        deliveryLatitude: _fulfillmentMethod == 'courier'
            ? _shippingPoint!.point.latitude
            : null,
        deliveryLongitude: _fulfillmentMethod == 'courier'
            ? _shippingPoint!.point.longitude
            : null,
        shipping: _fulfillmentMethod == 'courier' ? _selected : null,
        pickupDate: _pickupDate,
        voucherCode: _consumerVoucher?.code ?? '',
      );
      if (!mounted) return;
      final confirmedByUser =
          result.alreadyPaid ||
          await _showPaymentLink(context, result.paymentUrl);
      if (!mounted) return;
      if (confirmedByUser && result.orderId.isNotEmpty) {
        try {
          await widget.service.refreshPayment(result.orderId);
          final orders = await widget.service.orders();
          ShopOrder? paidOrder;
          for (final order in orders) {
            if (order.id == result.orderId && order.paymentStatus == 'PAID') {
              paidOrder = order;
              break;
            }
          }
          final confirmedOrder = paidOrder;
          if (confirmedOrder != null && !widget.mitraCheckout && mounted) {
            await showDialog<void>(
              context: context,
              barrierDismissible: false,
              builder: (_) => PaymentCelebrationDialog(
                orderId: confirmedOrder.id,
                amount: confirmedOrder.amount,
              ),
            );
          } else if (confirmedOrder == null && mounted) {
            _showMessage(
              context,
              'Pembayaran belum terkonfirmasi. Kamu bisa cek lagi di Riwayat Pesanan.',
            );
          }
        } catch (_) {
          if (mounted) {
            _showMessage(
              context,
              'Pembayaran sedang diperiksa. Cek statusnya lagi di Riwayat Pesanan.',
            );
          }
        }
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _checkoutOutcomeUncertain = e is ApiException && e.statusCode >= 500;
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _checkOrdersBeforeRetry() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => widget.mitraCheckout
            ? MitraOrdersPage(service: widget.service)
            : ConsumerOrdersPage(authService: widget.service.authService),
      ),
    );
    if (mounted) {
      setState(() {
        _checkoutOutcomeUncertain = false;
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: GreenLoopColors.surface,
    appBar: AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Checkout', style: TextStyle(fontSize: 16)),
          const Text(
            'Pembayaran via Midtrans',
            style: TextStyle(
              fontSize: 10,
              color: GreenLoopColors.muted,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(15),
      children: [
        _section(
          'Penerima',
          Column(
            children: [
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Nama penerima'),
              ),
              const SizedBox(height: 9),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(13),
                ],
                decoration: const InputDecoration(labelText: 'No. WhatsApp'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _section(
          'Metode penerimaan',
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'self_pickup',
                icon: Icon(Icons.storefront_outlined),
                label: Text('Ambil sendiri'),
              ),
              ButtonSegment(
                value: 'courier',
                icon: Icon(Icons.local_shipping_outlined),
                label: Text('Kurir'),
              ),
            ],
            selected: {_fulfillmentMethod},
            onSelectionChanged: (selected) =>
                _setFulfillmentMethod(selected.first),
            showSelectedIcon: false,
          ),
        ),
        const SizedBox(height: 10),
        if (_fulfillmentMethod == 'self_pickup')
          _section(
            'Jadwal pengambilan',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _choosePickupDate,
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text(
                      _pickupDate == null
                          ? 'Pilih tanggal pengambilan'
                          : 'Tanggal ${_date(_pickupDate!.toIso8601String())}',
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Pengambilan hanya dilayani pukul 08.00–17.00 WIB. Di luar jam tersebut, pilih tanggal lain.',
                  style: TextStyle(fontSize: 11, color: GreenLoopColors.muted),
                ),
              ],
            ),
          )
        else ...[
          _section(
            'Alamat pengiriman',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _destinationQuery,
                  onChanged: _onDestinationInput,
                  decoration: InputDecoration(
                    labelText: 'Cari kota/kecamatan tujuan',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searching
                        ? const Padding(
                            padding: EdgeInsets.all(13),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : null,
                  ),
                ),
                if (_destinations.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  ..._destinations
                      .take(6)
                      .map(
                        (d) => Material(
                          color: Colors.transparent,
                          child: ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.location_on_outlined),
                            title: Text(
                              d.label,
                              style: const TextStyle(fontSize: 12),
                            ),
                            onTap: () {
                              _timer?.cancel();
                              _destinationSearchGeneration++;
                              setState(() {
                                _destination = d;
                                _destinationQuery.text = d.label;
                                if (_shippingPoint == null) {
                                  _mapAddressQuery = d.label;
                                }
                                _destinations = const [];
                                _searching = false;
                              });
                              _quote();
                            },
                          ),
                        ),
                      ),
                ],
                if (_destination == null &&
                    _destinationQuery.text.trim().length >= 2 &&
                    !_searching &&
                    _destinations.isEmpty &&
                    _error == null)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Wilayah belum ditemukan. Coba nama kelurahan atau kecamatan yang lebih lengkap; ongkir baru bisa dihitung setelah wilayah cocok dengan data ekspedisi.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.35,
                        color: GreenLoopColors.muted,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                TextField(
                  controller: _address,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alamat lengkap, nomor rumah, patokan',
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Titik alamat pengiriman',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                DeliveryAddressPicker(
                  key: const ValueKey('consumer-delivery-address-picker'),
                  initialPoint: _mapStart,
                  addressToLocate: _mapAddressQuery,
                  searchLocations: (query) => widget.service.searchMapLocations(
                    query,
                    region: _destination?.label ?? '',
                  ),
                  onChanged: _onShippingPointChanged,
                ),
                if (_shippingPoint != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      'Titik peta tersimpan bersama alamat.',
                      style: const TextStyle(
                        fontSize: 11,
                        color: GreenLoopColors.forest2,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _section(
            'Kurir · RajaOngkir',
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_destination == null)
                  const Text(
                    'Pilih tujuan untuk melihat pilihan layanan dan ongkir.',
                    style: TextStyle(
                      color: GreenLoopColors.muted,
                      fontSize: 12,
                    ),
                  )
                else if (_quoting)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (_options.isNotEmpty)
                  RadioGroup<ShopShippingOption>(
                    groupValue: _selected,
                    onChanged: _selectShipping,
                    child: Column(
                      children: _options
                          .map(
                            (option) => RadioListTile<ShopShippingOption>(
                              contentPadding: EdgeInsets.zero,
                              value: option,
                              title: Text(
                                '${option.courierName} ${option.service}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                [
                                  option.eta,
                                  option.description,
                                ].where((part) => part.isNotEmpty).join(' · '),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: GreenLoopColors.textInk,
                                ),
                              ),
                              secondary: Text(
                                _money(option.cost),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  )
                else
                  TextButton.icon(
                    onPressed: _quote,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Hitung ongkir'),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        _section(
          widget.mitraCheckout ? 'Voucher kamu' : 'Promo untukmu',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Pilih satu voucher. Potongannya langsung terlihat di ringkasan.',
                style: TextStyle(fontSize: 11, color: GreenLoopColors.muted),
              ),
              const SizedBox(height: 8),
              if (_loadingConsumerVouchers)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(10),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (_voucherLoadFailed)
                TextButton.icon(
                  onPressed: _loadConsumerVouchers,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Voucher belum dapat dimuat. Coba lagi'),
                )
              else if (_consumerVouchers.isEmpty)
                Text(
                  widget.mitraCheckout
                      ? 'Belum ada voucher yang siap dipakai. Tukar poinmu di menu Reward.'
                      : 'Belum ada voucher Konsumen yang aktif.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: GreenLoopColors.muted,
                  ),
                )
              else
                for (final voucher in _consumerVouchers)
                  Container(
                    margin: const EdgeInsets.only(bottom: 7),
                    decoration: BoxDecoration(
                      color: _voucherBlockedReason(voucher) == null
                          ? const Color(0xFFF1F8F2)
                          : GreenLoopColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _consumerVoucher?.id == voucher.id
                            ? GreenLoopColors.forest2
                            : GreenLoopColors.border,
                      ),
                    ),
                    child: ListTile(
                      dense: true,
                      title: Text(
                        voucherTitleLabel(voucher.title, voucher.valueLabel),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        _voucherBlockedReason(voucher) ??
                            [
                              if (voucher.description.isNotEmpty)
                                voucher.description,
                              if (voucher.minimumSubtotal > 0 ||
                                  !widget.mitraCheckout)
                                '${voucher.description.isEmpty ? 'Min. belanja' : 'min.'} ${_money(voucher.minimumSubtotal)}',
                            ].join(' · '),
                        style: const TextStyle(fontSize: 10),
                      ),
                      trailing: _consumerVoucher?.id == voucher.id
                          ? IconButton(
                              tooltip: 'Hapus voucher',
                              onPressed: _removeConsumerVoucher,
                              icon: const Icon(Icons.close),
                            )
                          : TextButton(
                              onPressed:
                                  _voucherBlockedReason(voucher) == null &&
                                      !_applyingConsumerVoucher
                                  ? () => _applyConsumerVoucher(voucher)
                                  : null,
                              child: Text(
                                _applyingConsumerVoucher &&
                                        _consumerVoucher?.id == voucher.id
                                    ? 'Memeriksa'
                                    : 'Pakai',
                              ),
                            ),
                    ),
                  ),
              if (_consumerVoucherPreview != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Voucher ${voucherTitleLabel(_consumerVoucherPreview!.title)} diterapkan: -${_money(_goodsDiscount + _shippingDiscount)}',
                  style: const TextStyle(
                    color: GreenLoopColors.forest2,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        _section(
          'Ringkasan pembayaran',
          Column(
            children: [
              _priceRow(
                'Produk (${widget.cart.count} item)',
                _money(widget.cart.subtotal),
              ),
              _priceRow(
                'Ongkir',
                _fulfillmentMethod == 'self_pickup'
                    ? 'Gratis'
                    : _selected == null
                    ? 'Pilih kurir'
                    : _money(_selected!.cost),
              ),
              if (_goodsDiscount > 0)
                _priceRow('Diskon voucher', '-${_money(_goodsDiscount)}'),
              if (_shippingDiscount > 0)
                _priceRow('Diskon ongkir', '-${_money(_shippingDiscount)}'),
              const Divider(),
              _priceRow('Total', _money(_totalDue), bold: true),
              const SizedBox(height: 6),
              const Text(
                'Pembayaran diproses lewat halaman Midtrans.',
                style: TextStyle(
                  color: GreenLoopColors.muted,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        if (_error != null) ...[const SizedBox(height: 10), _errorBox(_error!)],
        const SizedBox(height: 14),
        const SizedBox(height: 82),
      ],
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(15, 9, 15, 10),
        decoration: const BoxDecoration(
          color: GreenLoopColors.surface,
          border: Border(top: BorderSide(color: GreenLoopColors.border)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total bayar',
                    style: TextStyle(fontSize: 9, color: GreenLoopColors.muted),
                  ),
                  Text(
                    _money(_totalDue),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: GreenLoopColors.forest2,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed:
                    _submitting ||
                        _applyingConsumerVoucher ||
                        _fulfillmentMethod == 'courier' &&
                            (_searching || _quoting)
                    ? null
                    : _checkoutOutcomeUncertain
                    ? _checkOrdersBeforeRetry
                    : _submit,
                icon:
                    _submitting ||
                        _fulfillmentMethod == 'courier' &&
                            (_searching || _quoting)
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _checkoutOutcomeUncertain
                            ? Icons.receipt_long_outlined
                            : Icons.lock_outline,
                        size: 16,
                      ),
                label: Text(
                  _searching && _fulfillmentMethod == 'courier'
                      ? 'Mencari wilayah...'
                      : _quoting && _fulfillmentMethod == 'courier'
                      ? 'Menghitung ongkir...'
                      : _submitting
                      ? 'Memproses...'
                      : _checkoutOutcomeUncertain
                      ? 'Cek Riwayat Pesanan'
                      : 'Bayar via Midtrans',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Orders are account-scoped by Django. The shared order view can therefore
/// safely render the consumer's own payment and shipping status.
class ConsumerOrdersPage extends StatelessWidget {
  const ConsumerOrdersPage({
    required this.authService,
    this.includeSelfPickup = true,
    this.pageTitle = 'Pesanan Saya',
    super.key,
  });
  final AuthService? authService;
  final bool includeSelfPickup;
  final String pageTitle;
  @override
  Widget build(BuildContext context) => _ConsumerOrdersScreen(
    authService: authService,
    includeSelfPickup: includeSelfPickup,
    pageTitle: pageTitle,
  );
}

class _ConsumerOrdersScreen extends StatefulWidget {
  const _ConsumerOrdersScreen({
    required this.authService,
    required this.includeSelfPickup,
    required this.pageTitle,
  });
  final AuthService? authService;
  final bool includeSelfPickup;
  final String pageTitle;
  @override
  State<_ConsumerOrdersScreen> createState() => _ConsumerOrdersScreenState();
}

class _ConsumerOrdersScreenState extends State<_ConsumerOrdersScreen> {
  late final _service = MitraShopService(
    widget.authService ?? defaultAuthService,
  );
  List<ShopOrder> _orders = const [];
  bool _loading = true;
  String? _error;
  String _filter = 'Semua';
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final value = await _service.orders();
      if (mounted) {
        setState(
          () => _orders = widget.includeSelfPickup
              ? value
              : value.where((o) => o.fulfillmentMethod == 'courier').toList(),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = _orders
        .where(
          (o) => switch (_filter) {
            'Belum Bayar' => o.paymentStatus == 'PENDING',
            'Diproses' => {
              'PAID',
              'PROCESSING',
              'PACKED',
              'COURIER_BOOKED',
            }.contains(o.status),
            'Dikirim' => o.status == 'SHIPPED',
            'Terkirim' => {'DELIVERED', 'PICKED_UP'}.contains(o.status),
            _ => true,
          },
        )
        .toList();
    return Scaffold(
      backgroundColor: GreenLoopColors.surface,
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 35,
              height: 35,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0DF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text('\u{1F4E6}', style: TextStyle(fontSize: 18)),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.pageTitle, style: const TextStyle(fontSize: 15)),
                  const Text(
                    'Status pembayaran diperbarui otomatis',
                    style: TextStyle(
                      fontSize: 9,
                      color: GreenLoopColors.muted,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        // Sejajar dengan tepi kartu di bawahnya.
        actionsPadding: const EdgeInsets.only(right: 10),
        actions: [
          IconButton.filledTonal(
            onPressed: _load,
            style: IconButton.styleFrom(
              foregroundColor: GreenLoopColors.forest2,
              backgroundColor: const Color(0xFFE6F3E8),
            ),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              children:
                  ['Semua', 'Belum Bayar', 'Diproses', 'Dikirim', 'Terkirim']
                      .map(
                        (f) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(
                              '${_orderFilterEmoji(f)}  $f',
                              style: const TextStyle(fontSize: 10),
                            ),
                            selected: _filter == f,
                            onSelected: (_) => setState(() => _filter = f),
                            visualDensity: VisualDensity.compact,
                            showCheckmark: false,
                            selectedColor: _orderFilterColor(f),
                            backgroundColor: _orderFilterColor(f)
                                .withValues(alpha: .08),
                            labelStyle: TextStyle(
                              color: _filter == f
                                  ? Colors.white
                                  : _orderFilterColor(f),
                              fontWeight: FontWeight.w600,
                            ),
                            side: BorderSide(
                              color: _orderFilterColor(f)
                                  .withValues(alpha: _filter == f ? .9 : .22),
                            ),
                            shape: const StadiumBorder(),
                          ),
                        ),
                      )
                      .toList(),
            ),
          ),
          Expanded(child: _buildOrdersContent(shown)),
        ],
      ),
    );
  }

  Widget _buildOrdersContent(List<ShopOrder> shown) {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 10),
            Text(
              'Memuat pesanan...',
              style: TextStyle(fontSize: 11, color: GreenLoopColors.muted),
            ),
          ],
        ),
      );
    }
    if (_error != null) {
      return _empty('Pesanan gagal dimuat', _error!, retry: _load);
    }
    if (shown.isEmpty) {
      final (title, message) = switch (_filter) {
        'Belum Bayar' => (
          'Tidak ada yang belum dibayar',
          'Pesanan yang menunggu pembayaran muncul di sini.',
        ),
        'Diproses' => (
          'Tidak ada yang sedang diproses',
          'Pesanan yang sudah dibayar dan disiapkan muncul di sini.',
        ),
        'Dikirim' => (
          'Tidak ada yang sedang dikirim',
          'Pesanan yang sudah dibawa kurir muncul di sini.',
        ),
        'Terkirim' => (
          'Belum ada pesanan terkirim',
          'Pesanan yang sudah kamu terima muncul di sini.',
        ),
        _ => ('Belum ada pesanan', 'Pesananmu akan muncul di sini.'),
      };
      return _empty(title, message);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
        children: [
          for (final order in shown)
            _ConsumerOrderCard(
              order: order,
              service: _service,
              onChanged: _load,
            ),
        ],
      ),
    );
  }
}

class _ConsumerOrderCard extends StatelessWidget {
  const _ConsumerOrderCard({
    required this.order,
    required this.service,
    required this.onChanged,
  });
  final ShopOrder order;
  final MitraShopService service;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    final state = _orderStatus(order);
    return InkWell(
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        constraints: const BoxConstraints(maxWidth: 840),
        builder: (_) => _TrackingSheet(order: order, service: service),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: state.$2.withValues(alpha: .2)),
          borderRadius: BorderRadius.circular(19),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A193225),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    orderCodeLabel(order.id),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: GreenLoopColors.textInk,
                    ),
                  ),
                ),
                _statusPill(state.$1, state.$2),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              _date(order.createdAt),
              style: const TextStyle(
                fontSize: 10,
                color: GreenLoopColors.muted,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${order.items.length} produk · ${order.items.take(2).map((i) => i.name).join(', ')}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: GreenLoopColors.textInk,
              ),
            ),
            const Divider(height: 17),
            if (order.reviewRating != null) ...[
              Row(
                children: [
                  const Text(
                    'Ulasan kamu',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 5),
                  ...List.generate(
                    5,
                    (index) => Icon(
                      index < order.reviewRating!
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 14,
                      color: const Color(0xFFE5A72B),
                    ),
                  ),
                ],
              ),
              if (order.reviewComment.trim().isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  order.reviewComment,
                  style: const TextStyle(
                    fontSize: 10,
                    color: GreenLoopColors.muted,
                  ),
                ),
              ],
              const SizedBox(height: 6),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Total  ${_money(order.amount)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: GreenLoopColors.forest2,
                    ),
                  ),
                ),
                if (order.paymentStatus == 'PENDING' &&
                    order.status != 'CANCELLED')
                  TextButton(
                    onPressed: () async {
                      try {
                        await service.refreshPayment(order.id);
                        if (!context.mounted) return;
                        onChanged();
                      } catch (e) {
                        if (context.mounted) _showMessage(context, '$e');
                      }
                    },
                    child: const Text('Cek bayar'),
                  ),
                if (order.paymentStatus == 'PENDING' &&
                    order.status != 'CANCELLED' &&
                    order.snapUrl.isNotEmpty)
                  FilledButton(
                    onPressed: () async {
                      final confirmed = await _showPaymentLink(
                        context,
                        order.snapUrl,
                      );
                      if (!confirmed) return;
                      try {
                        await service.refreshPayment(order.id);
                        onChanged();
                      } catch (e) {
                        if (context.mounted) _showMessage(context, '$e');
                      }
                    },
                    child: const Text('Bayar'),
                  ),
                if (order.status == 'SHIPPED')
                  OutlinedButton(
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      constraints: const BoxConstraints(maxWidth: 840),
                      builder: (_) =>
                          _TrackingSheet(order: order, service: service),
                    ),
                    child: const Text('Lacak'),
                  ),
                if (order.canReview)
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      final submitted = await showDialog<bool>(
                        context: context,
                        builder: (_) =>
                            _ReviewDialog(order: order, service: service),
                      );
                      if (submitted == true) {
                        onChanged();
                        if (context.mounted) {
                          _showMessage(
                            context,
                            'Terima kasih, ulasanmu berhasil dikirim.',
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.star_outline_rounded, size: 16),
                    label: const Text(
                      'Beri ulasan',
                      style: TextStyle(fontSize: 10),
                    ),
                  ),
              ],
            ),
            if (order.canSimulatePayment)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () async {
                      try {
                        await service.simulatePayment(order.id);
                        if (context.mounted) {
                          _showMessage(context, 'Pembayaran disimulasikan.');
                        }
                      } catch (e) {
                        if (context.mounted) _showMessage(context, '$e');
                      }
                      if (context.mounted) onChanged();
                    },
                    child: const Text('Simulasikan Pembayaran (Mode Demo)'),
                  ),
                ),
              ),
            if (order.canCancel)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () async {
                    if (!await confirmCancelOrder(context)) return;
                    try {
                      await service.cancelOrder(order.id);
                      if (context.mounted) {
                        _showMessage(context, 'Pesanan dibatalkan.');
                      }
                    } catch (e) {
                      if (context.mounted) _showMessage(context, '$e');
                    }
                    if (context.mounted) onChanged();
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  child: const Text('Batalkan pesanan'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({required this.order, required this.service});
  final ShopOrder order;
  final MitraShopService service;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final _comment = TextEditingController();
  int _rating = 5;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.service.submitReview(
        widget.order.id,
        rating: _rating,
        comment: _comment.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: GreenLoopColors.surface,
    title: const Text(
      'Bagaimana pengalamanmu?',
      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.order.items.take(2).map((item) => item.name).join(', '),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: GreenLoopColors.muted),
          ),
          const SizedBox(height: 13),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              5,
              (index) => IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: _sending
                    ? null
                    : () => setState(() => _rating = index + 1),
                icon: Icon(
                  index < _rating
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  color: const Color(0xFFE5A72B),
                  size: 30,
                ),
              ),
            ),
          ),
          Text(
            [
              '',
              'Kurang puas',
              'Cukup',
              'Baik',
              'Sangat baik',
              'Istimewa!',
            ][_rating],
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: GreenLoopColors.forest2,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _comment,
            enabled: !_sending,
            minLines: 2,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Ceritakan pengalamanmu (opsional)',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null)
            Text(
              _error!,
              style: const TextStyle(color: GreenLoopColors.red, fontSize: 10),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _sending ? null : () => Navigator.pop(context, false),
        child: const Text('Nanti'),
      ),
      FilledButton(
        onPressed: _sending ? null : _submit,
        child: _sending
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Kirim ulasan'),
      ),
    ],
  );
}

class _TrackingSheet extends StatefulWidget {
  const _TrackingSheet({required this.order, required this.service});
  final ShopOrder order;
  final MitraShopService service;

  @override
  State<_TrackingSheet> createState() => _TrackingSheetState();
}

class _TrackingSheetState extends State<_TrackingSheet> {
  Future<ShopTrackingData>? _trackingFuture;
  String? _carrierOrderStatus;

  ShopOrder get order => widget.order;

  bool get _canTrack =>
      order.fulfillmentMethod != 'self_pickup' &&
      !order.trackingSimulated &&
      order.trackingNumber.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_canTrack) _reloadTracking();
  }

  Future<void> _reloadTracking() async {
    if (!_canTrack) return;
    final future = widget.service.trackOrder(order.id);
    setState(() {
      _trackingFuture = future;
    });
    try {
      final tracking = await future;
      if (mounted && tracking.orderStatus.isNotEmpty) {
        setState(() => _carrierOrderStatus = tracking.orderStatus);
      }
    } catch (_) {
      // Keep the last confirmed app status visible if the courier API is down.
    }
  }

  static const _courierSteps = [
    ('CREATED', 'Pesanan dibuat'),
    ('PENDING', 'Menunggu pembayaran'),
    ('PAID', 'Dibayar'),
    ('PROCESSING', 'Sedang disiapkan'),
    ('PACKED', 'Dikemas'),
    ('COURIER_BOOKED', 'Kurir disiapkan'),
    ('SHIPPED', 'Dalam pengiriman'),
    ('DELIVERED', 'Diterima'),
  ];
  static const _pickupSteps = [
    ('CREATED', 'Pesanan dibuat'),
    ('PENDING', 'Menunggu pembayaran'),
    ('PAID', 'Dibayar'),
    ('PROCESSING', 'Sedang disiapkan'),
    ('PACKED', 'Dikemas'),
    ('READY_FOR_PICKUP', 'Siap diambil'),
    ('PICKED_UP', 'Sudah diambil'),
  ];

  @override
  Widget build(BuildContext context) {
    final steps = order.fulfillmentMethod == 'self_pickup'
        ? _pickupSteps
        : _courierSteps;
    final currentStatus = _carrierOrderStatus ?? order.status;
    final progress = currentStatus == 'PENDING'
        ? 1
        : steps.indexWhere((step) => step.$1 == currentStatus);
    return SafeArea(
      child: Container(
        height: MediaQuery.sizeOf(context).height * .9,
        decoration: const BoxDecoration(
          color: GreenLoopColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(17, 12, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Lacak Pesanan',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _date(order.createdAt),
                          style: const TextStyle(
                            fontSize: 10,
                            color: GreenLoopColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: _cardDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Pesanan',
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: GreenLoopColors.muted,
                                    ),
                                  ),
                                  Text(
                                    '#GL-${order.id.toUpperCase()}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _statusPill(
                              _orderStatus(order, currentStatus).$1,
                              _orderStatus(order, currentStatus).$2,
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: _trackingInfo(
                                'Kurir',
                                order.courierName.isEmpty
                                    ? 'Belum ditentukan'
                                    : order.courierName,
                              ),
                            ),
                            Expanded(
                              child: _trackingInfo(
                                'No. resi',
                                order.trackingNumber.isEmpty
                                    ? 'Belum tersedia'
                                    : order.trackingNumber,
                              ),
                            ),
                            Expanded(
                              child: _trackingInfo(
                                'Pembayaran',
                                order.paymentStatus == 'PAID'
                                    ? 'Lunas'
                                    : 'Menunggu',
                              ),
                            ),
                          ],
                        ),
                        if (order.destination.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: GreenLoopColors.forest2,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      order.destination,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: GreenLoopColors.muted,
                                      ),
                                    ),
                                    if (order.shippingAddress.isNotEmpty)
                                      Text(
                                        orderAddressLabel(
                                          order.shippingAddress,
                                        ),
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: GreenLoopColors.muted,
                                        ),
                                      ),
                                    if (order.deliveryLatitude != null &&
                                        order.deliveryLongitude != null)
                                      Text(
                                        'Titik peta tersimpan',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: GreenLoopColors.forest2,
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
                  ),
                  if (order.fulfillmentMethod != 'self_pickup') ...[
                    const SizedBox(height: 10),
                    _carrierTrackingCard(),
                  ],
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: _cardDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Perjalanan pesanan',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 9),
                        for (var i = 0; i < steps.length; i++)
                          _TimelineStep(
                            icon: _trackingStepIcon(steps[i].$1),
                            title: _stepText(steps[i].$1),
                            complete: progress >= 0 && i < progress,
                            current: i == progress,
                            last: i == steps.length - 1,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: _cardDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Isi paket',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 7),
                        for (final item in order.items)
                          _priceRow(
                            '${item.name} × ${item.quantity}',
                            _money(item.unitPrice * item.quantity),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: GreenLoopColors.green50,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: GreenLoopColors.border),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.eco_outlined,
                          size: 15,
                          color: GreenLoopColors.forest2,
                        ),
                        SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Status pesanan diperbarui oleh sistem dan admin.',
                            style: TextStyle(
                              fontSize: 10,
                              color: GreenLoopColors.forest2,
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
        ),
      ),
    );
  }

  Widget _carrierTrackingCard() {
    final future = _trackingFuture;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Pembaruan resmi ekspedisi',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              if (_canTrack)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Perbarui pelacakan',
                  onPressed: _reloadTracking,
                  icon: const Icon(Icons.refresh, size: 18),
                ),
            ],
          ),
          if (order.trackingSimulated)
            const Text(
              'Pesanan ditandai terkirim melalui simulasi proyek; status ini bukan scan resmi ekspedisi.',
              style: TextStyle(fontSize: 10, color: GreenLoopColors.muted),
            )
          else if (!_canTrack)
            Text(
              order.status == 'COURIER_BOOKED'
                  ? 'Pengiriman sudah diatur. Menunggu nomor resi dari ekspedisi.'
                  : 'Pelacakan tersedia setelah nomor resi resmi dicatat Admin.',
              style: const TextStyle(
                fontSize: 10,
                color: GreenLoopColors.muted,
              ),
            )
          else if (future == null)
            const Text('Memuat pembaruan resi…')
          else
            FutureBuilder<ShopTrackingData>(
              future: future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pembaruan resi belum dapat dimuat: ${snapshot.error}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: GreenLoopColors.muted,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _reloadTracking,
                        icon: const Icon(Icons.refresh, size: 15),
                        label: const Text('Coba lagi'),
                      ),
                    ],
                  );
                }
                final tracking = snapshot.data!;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${tracking.courier} · ${tracking.awb} · ${tracking.status.isEmpty ? 'Status belum tersedia' : tracking.status}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 7),
                    if (tracking.events.isEmpty)
                      const Text(
                        'Ekspedisi belum mengirimkan scan terbaru untuk resi ini.',
                        style: TextStyle(
                          fontSize: 10,
                          color: GreenLoopColors.muted,
                        ),
                      )
                    else
                      for (final event in tracking.events)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 2),
                                child: Icon(
                                  Icons.radio_button_checked,
                                  size: 13,
                                  color: GreenLoopColors.forest2,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      event.description,
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                    Text(
                                      [event.date, event.time, event.location]
                                          .where((part) => part.isNotEmpty)
                                          .join(' · '),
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
                        ),
                    const Text(
                      'Lokasi di atas adalah lokasi scan paket dari ekspedisi, bukan posisi GPS kurir langsung.',
                      style: TextStyle(
                        fontSize: 9,
                        color: GreenLoopColors.muted,
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

IconData _trackingStepIcon(String status) => switch (status) {
  'CREATED' || 'ORDERED' => Icons.fact_check_outlined,
  'PENDING' || 'PAID' => Icons.payments_outlined,
  'PROCESSING' => Icons.inventory_2_outlined,
  'PACKED' => Icons.all_inbox_outlined,
  'READY_FOR_PICKUP' => Icons.storefront_outlined,
  'COURIER_BOOKED' || 'SHIPPED' => Icons.local_shipping_outlined,
  'PICKED_UP' => Icons.handshake_outlined,
  'DELIVERED' => Icons.task_alt_rounded,
  _ => Icons.circle_outlined,
};

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.icon,
    required this.title,
    required this.complete,
    required this.current,
    required this.last,
  });
  final IconData icon;
  final String title;
  final bool complete;
  final bool current;
  final bool last;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 38,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 20,
          child: Column(
            children: [
              Container(
                width: 23,
                height: 23,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: current
                      ? const Color(0xFFE1F3E8)
                      : complete
                      ? GreenLoopColors.forest2
                      : const Color(0xFFEAF4EB),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: complete || current
                        ? GreenLoopColors.forest2.withValues(alpha: .45)
                        : GreenLoopColors.border,
                  ),
                  boxShadow: current
                      ? const [
                          BoxShadow(color: Color(0x183C8C52), blurRadius: 8),
                        ]
                      : null,
                ),
                child: Icon(
                  complete && !current ? Icons.check_rounded : icon,
                  size: 14,
                  color: complete && !current
                      ? Colors.white
                      : current
                      ? GreenLoopColors.forest2
                      : GreenLoopColors.muted.withValues(alpha: .65),
                ),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    color: complete
                        ? GreenLoopColors.forest2
                        : GreenLoopColors.border,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 10,
                color: complete || current
                    ? GreenLoopColors.ink
                    : GreenLoopColors.muted,
                fontWeight: current ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ),
        if (current)
          const Text(
            'Sekarang',
            style: TextStyle(
              fontSize: 9,
              color: GreenLoopColors.forest2,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    ),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    this.mitraCheckout = false,
    required this.onOpen,
    required this.onAdd,
    required this.onFavorite,
  });
  final ShopProduct product;
  final bool mitraCheckout;
  final VoidCallback onOpen, onAdd;
  final VoidCallback onFavorite;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onOpen,
    borderRadius: BorderRadius.circular(14),
    child: Container(
      padding: const EdgeInsets.all(7),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              children: [
                Container(
                  width: double.infinity,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: GreenLoopColors.mint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: _ProductImage(url: product.imageUrl),
                ),
                Positioned(
                  top: 2,
                  right: 2,
                  child: IconButton(
                    tooltip: product.isFavorited
                        ? 'Hapus dari favorit'
                        : 'Tambah ke favorit',
                    onPressed: onFavorite,
                    visualDensity: VisualDensity.compact,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: .9),
                    ),
                    icon: Icon(
                      product.isFavorited
                          ? Icons.favorite
                          : Icons.favorite_border,
                      size: 18,
                      color: product.isFavorited
                          ? Colors.red
                          : GreenLoopColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            product.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              height: 1.25,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (product.category.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              product.category,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 8, color: GreenLoopColors.muted),
            ),
          ],
          const SizedBox(height: 3),
          Text(
            _money(product.priceB2c ?? product.price),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: GreenLoopColors.forest2,
            ),
          ),
          for (final line in [
            product.ratingCount > 0
                ? '★ ${product.averageRating.toStringAsFixed(1).replaceAll('.', ',')} · ${product.ratingCount} ulasan'
                : 'Belum ada rating',
            '${product.soldCount} terjual · ♥ ${product.favoriteCount}',
          ])
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 8, color: GreenLoopColors.muted),
            ),
          if (product.priceB2b != null)
            Text(
              'Grosir ${_money(product.priceB2b!)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 8, color: GreenLoopColors.muted),
            ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Stok ${product.stock}',
                  style: const TextStyle(
                    fontSize: 9,
                    color: GreenLoopColors.muted,
                  ),
                ),
              ),
              if (mitraCheckout)
                FilledButton.icon(
                  onPressed: product.stock > 0 ? onAdd : null,
                  icon: const Icon(Icons.add_shopping_cart, size: 14),
                  label: const Text('Keranjang'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    minimumSize: const Size(0, 32),
                    textStyle: const TextStyle(
                      fontFamily: GreenLoopTypography.fontFamily,
                      fontSize: 10,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                )
              else
                IconButton.filled(
                  onPressed: product.stock > 0 ? onAdd : null,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.add, size: 18),
                  style: IconButton.styleFrom(
                    backgroundColor: GreenLoopColors.forest2,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(32, 32),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _ProductDetail extends StatefulWidget {
  const _ProductDetail({
    required this.product,
    required this.service,
    required this.onAdd,
    this.isGuest = false,
    this.isMitra = false,
  });
  final ShopProduct product;
  final MitraShopService service;
  final bool isGuest;

  /// Untuk Mitra, API mengirim harga grosir di [ShopProduct.price].
  final bool isMitra;
  final ValueChanged<int> onAdd;

  @override
  State<_ProductDetail> createState() => _ProductDetailState();
}

class _ProductDetailState extends State<_ProductDetail> {
  int _quantity = 1;
  bool _retailSelected = true;
  bool _showPartnerNote = false;
  bool _reviewsLoading = true;
  String? _reviewsError;
  List<ShopReview> _reviews = const [];
  ShopProduct get product => widget.product;
  ValueChanged<int> get onAdd => widget.onAdd;

  @override
  void initState() {
    super.initState();
    // API ulasan hanya untuk akun yang sudah masuk.
    if (!widget.isGuest) _loadProductReviews();
  }

  Future<void> _loadProductReviews() async {
    try {
      final reviews = await widget.service.publicReviews(productId: product.id);
      if (!mounted) return;
      setState(() {
        _reviews = reviews;
        _reviewsLoading = false;
        _reviewsError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _reviewsLoading = false;
        _reviewsError = 'Ulasan belum dapat dimuat.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxQuantity = product.stock > 0 ? product.stock : 1;
    return SafeArea(
      top: false,
      child: Container(
        height: MediaQuery.sizeOf(context).height * .94,
        decoration: const BoxDecoration(
          color: GreenLoopColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 230,
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: const BoxDecoration(
                color: GreenLoopColors.green100,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: _ProductImage(url: product.imageUrl, radius: 0),
                  ),
                  Positioned(
                    top: 8,
                    left: 12,
                    child: IconButton.filledTonal(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back, size: 19),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                children: [
                  Row(
                    children: [
                      if (product.category.isNotEmpty)
                        _softTag(product.category),
                      const SizedBox(width: 8),
                      Text(
                        'Stok ${product.stock}',
                        style: const TextStyle(
                          fontSize: 9,
                          color: GreenLoopColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    product.name,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _money(product.priceB2c ?? product.price),
                    style: const TextStyle(
                      fontSize: 15,
                      color: GreenLoopColors.forest2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Jenis pembelian',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  if (widget.isMitra)
                    SizedBox(
                      width: double.infinity,
                      child: _PurchaseTypeCard(
                        title: 'Grosir',
                        price: product.price,
                        note: 'Harga khusus Mitra',
                        selected: true,
                        enabled: true,
                      ),
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _PurchaseTypeCard(
                            title: 'Ritel',
                            price: product.priceB2c ?? product.price,
                            note: 'Harga Konsumen',
                            selected: _retailSelected,
                            enabled: true,
                            onTap: () => setState(() => _retailSelected = true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _PurchaseTypeCard(
                            title: 'Grosir',
                            price: product.priceB2b,
                            note: 'Daftar sebagai Mitra',
                            selected: false,
                            enabled: false,
                            onTap: () =>
                                setState(() => _showPartnerNote = true),
                          ),
                        ),
                      ],
                    ),
                  if (_showPartnerNote) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Harga Grosir khusus Mitra. Daftar sebagai Mitra untuk menikmati harga ini.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        color: GreenLoopColors.forest2,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.local_shipping_outlined,
                        size: 14,
                        color: GreenLoopColors.muted,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          'Berat ${product.weightGrams} g / pcs · ongkir dihitung saat checkout',
                          style: const TextStyle(
                            fontSize: 9,
                            color: GreenLoopColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    product.description.isEmpty
                        ? 'Informasi produk belum ditambahkan.'
                        : product.description,
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.45,
                      color: GreenLoopColors.muted,
                    ),
                  ),
                  if (!widget.isGuest) ...[
                    const SizedBox(height: 20),
                    _ProductReviewsSection(
                      reviews: _reviews,
                      loading: _reviewsLoading,
                      error: _reviewsError,
                      onRetry: _loadProductReviews,
                    ),
                  ],
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(color: GreenLoopColors.border),
                  ),
                ),
                child: Row(
                  children: [
                    if (!widget.isGuest) ...[
                      _QuantityControl(
                        value: _quantity,
                        minus: () => setState(
                          () => _quantity = (_quantity - 1)
                              .clamp(1, maxQuantity)
                              .toInt(),
                        ),
                        plus: () => setState(
                          () => _quantity = (_quantity + 1)
                              .clamp(1, maxQuantity)
                              .toInt(),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: FilledButton(
                        onPressed: product.stock > 0
                            ? () => onAdd(_quantity)
                            : null,
                        child: Text(
                          widget.isGuest
                              ? 'Masuk untuk Membeli'
                              : 'Tambah ke Keranjang',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductReviewsSection extends StatelessWidget {
  const _ProductReviewsSection({
    required this.reviews,
    required this.loading,
    required this.error,
    required this.onRetry,
  });

  final List<ShopReview> reviews;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final average = reviews.isEmpty
        ? 0.0
        : reviews.fold<int>(0, (sum, review) => sum + review.rating) /
              reviews.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Ulasan pembeli',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            if (!loading && error == null && reviews.isNotEmpty) ...[
              const Icon(
                Icons.star_rounded,
                color: Color(0xFFE5A72B),
                size: 18,
              ),
              Text(
                '${average.toStringAsFixed(1).replaceAll('.', ',')} · ${reviews.length} ulasan',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: GreenLoopColors.muted,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        if (loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 22),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (error != null)
          _ReviewEmptyState(
            icon: Icons.cloud_off_outlined,
            message: error!,
            action: TextButton(
              onPressed: onRetry,
              child: const Text('Coba lagi'),
            ),
          )
        else if (reviews.isEmpty)
          const _ReviewEmptyState(
            icon: Icons.rate_review_outlined,
            message: 'Belum ada ulasan untuk produk ini.',
          )
        else
          ...reviews.map(
            (review) =>
                _PublicReviewCard(review: review, showProductNames: false),
          ),
      ],
    );
  }
}

class _ReviewEmptyState extends StatelessWidget {
  const _ReviewEmptyState({
    required this.icon,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: GreenLoopColors.mint.withValues(alpha: .45),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        Icon(icon, color: GreenLoopColors.forest2, size: 22),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11, color: GreenLoopColors.muted),
        ),
        ?action,
      ],
    ),
  );
}

class _PurchaseTypeCard extends StatelessWidget {
  const _PurchaseTypeCard({
    required this.title,
    required this.price,
    required this.note,
    required this.selected,
    required this.enabled,
    this.onTap,
  });

  final String title;
  final int? price;
  final String note;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? GreenLoopColors.forest2
        : GreenLoopColors.border;
    return Material(
      color: selected ? GreenLoopColors.green50 : Colors.white,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        // Kartu Grosir tetap bisa ditekan untuk menampilkan ajakan daftar,
        // tetapi tidak mengubah pilihan atau harga checkout Konsumen.
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: borderColor, width: selected ? 1.4 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: enabled
                      ? GreenLoopColors.forest2
                      : GreenLoopColors.muted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                price == null ? 'Khusus Mitra' : _money(price!),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: price == null
                      ? GreenLoopColors.muted
                      : GreenLoopColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9,
                  color: GreenLoopColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductImage extends StatelessWidget {
  const _ProductImage({required this.url, this.size, this.radius = 12});
  final String? url;

  /// Kosong berarti memenuhi ruang yang tersedia.
  final double? size;
  final double radius;
  @override
  Widget build(BuildContext context) => Container(
    width: size ?? double.infinity,
    height: size ?? double.infinity,
    decoration: BoxDecoration(
      color: GreenLoopColors.green100,
      borderRadius: BorderRadius.circular(radius),
    ),
    child: url == null
        ? const Icon(
            Icons.eco_outlined,
            size: 38,
            color: GreenLoopColors.forest2,
          )
        : ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Image.network(
              url!,
              // Semua foto mengisi kotak yang sama, apa pun bentuk aslinya.
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Icon(
                Icons.eco_outlined,
                size: 38,
                color: GreenLoopColors.forest2,
              ),
            ),
          ),
  );
}

class _QuantityControl extends StatelessWidget {
  const _QuantityControl({
    required this.value,
    required this.minus,
    required this.plus,
  });
  final int value;
  final VoidCallback minus, plus;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        onPressed: minus,
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.remove, size: 17),
      ),
      Text('$value', style: const TextStyle(fontWeight: FontWeight.w700)),
      IconButton(
        onPressed: plus,
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.add, size: 17),
      ),
    ],
  );
}

Widget _empty(String title, String message, {VoidCallback? retry}) => ListView(
  children: [
    const SizedBox(height: 110),
    Center(
      child: Container(
        margin: const EdgeInsets.all(18),
        padding: const EdgeInsets.all(24),
        decoration: _cardDecoration(),
        child: Column(
          children: [
            const Icon(
              Icons.storefront_outlined,
              size: 38,
              color: GreenLoopColors.forest2,
            ),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: GreenLoopColors.muted,
                fontSize: 12,
              ),
            ),
            if (retry != null)
              TextButton(onPressed: retry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    ),
  ],
);

Widget _inlineEmpty(
  String title,
  String message, {
  IconData icon = Icons.search_off_outlined,
}) => Container(
  margin: const EdgeInsets.only(top: 10),
  padding: const EdgeInsets.all(22),
  decoration: _cardDecoration(),
  child: Column(
    children: [
      Icon(icon, size: 30, color: GreenLoopColors.forest2),
      const SizedBox(height: 8),
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: GreenLoopColors.muted),
      ),
    ],
  ),
);
Widget _softTag(String label) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  decoration: BoxDecoration(
    color: GreenLoopColors.green100,
    borderRadius: BorderRadius.circular(18),
  ),
  child: Text(
    label,
    style: const TextStyle(
      fontSize: 9,
      color: GreenLoopColors.forest2,
      fontWeight: FontWeight.w600,
    ),
  ),
);
Widget _trackingInfo(String title, String value) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(
      title,
      style: const TextStyle(fontSize: 8, color: GreenLoopColors.muted),
    ),
    const SizedBox(height: 2),
    Text(
      value,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600),
    ),
  ],
);
BoxDecoration _cardDecoration() => BoxDecoration(
  color: Colors.white,
  border: Border.all(color: GreenLoopColors.border),
  borderRadius: BorderRadius.circular(15),
);
Widget _section(String title, Widget child) => Container(
  padding: const EdgeInsets.all(13),
  decoration: _cardDecoration(),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      Material(type: MaterialType.transparency, child: child),
    ],
  ),
);
Widget _errorBox(String message) => Container(
  padding: const EdgeInsets.all(11),
  decoration: BoxDecoration(
    color: const Color(0xFFFFE8E7),
    borderRadius: BorderRadius.circular(10),
  ),
  child: Text(
    message,
    style: const TextStyle(color: Colors.redAccent, fontSize: 12),
  ),
);
Widget _statusPill(String value, Color color) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
  decoration: BoxDecoration(
    color: color.withValues(alpha: .12),
    borderRadius: BorderRadius.circular(18),
  ),
  child: Text(
    value,
    style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w700),
  ),
);
Widget _priceRow(String title, String value, {bool bold = false}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
      Text(
        value,
        style: TextStyle(
          fontSize: 12,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    ],
  ),
);
void _showMessage(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

Future<bool> _showPaymentLink(BuildContext context, String url) async {
  final paymentUri = Uri.tryParse(url);
  if (paymentUri == null || !paymentUri.hasScheme) {
    _showMessage(context, 'Tautan pembayaran Midtrans tidak valid.');
    return false;
  }
  var paymentPageOpened = false;
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 24,
            ),
            constraints: const BoxConstraints(maxWidth: 350),
            title: const Text('Lanjutkan pembayaran'),
            content: Text(
              paymentPageOpened
                  ? 'Selesaikan pembayaran di halaman Midtrans. Setelah kembali ke aplikasi, tekan “Saya sudah membayar” untuk memeriksa status.'
                  : 'Pesanan dibuat. Buka halaman Midtrans untuk menyelesaikan pembayaran.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Nanti'),
              ),
              if (paymentPageOpened)
                FilledButton.icon(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Saya sudah membayar'),
                )
              else
                FilledButton.icon(
                  onPressed: () async {
                    final opened = await launchUrl(
                      paymentUri,
                      mode: LaunchMode.externalApplication,
                    );
                    if (!dialogContext.mounted) return;
                    if (opened) {
                      setDialogState(() => paymentPageOpened = true);
                    } else {
                      _showMessage(
                        context,
                        'Halaman pembayaran tidak dapat dibuka. Salin tautan dari detail pesanan.',
                      );
                    }
                  },
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Bayar di Midtrans'),
                ),
            ],
          ),
        ),
      ) ??
      false;
}

String _money(int value) =>
    'Rp ${value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
String _date(String value) {
  final d = DateTime.tryParse(value);
  return d == null ? value : '${d.day} ${_month(d.month)} ${d.year}';
}

String _month(int m) => const [
  '',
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
][m.clamp(1, 12).toInt()];
(String, Color) _orderStatus(ShopOrder order, [String? statusOverride]) =>
    switch (statusOverride ?? order.status) {
      'PENDING' => ('Belum Bayar', statusTone('PENDING').foreground),
      'PAID' => ('Lunas', statusTone('PAID').foreground),
      'PROCESSING' => ('Diproses', statusTone('PROCESSING').foreground),
      'PACKED' => ('Dikemas', statusTone('PACKED').foreground),
      'COURIER_BOOKED' => (
        'Menunggu Kurir',
        statusTone('COURIER_BOOKED').foreground,
      ),
      'SHIPPED' => ('Dalam Pengiriman', statusTone('SHIPPED').foreground),
      'DELIVERED' => ('Terkirim', statusTone('DELIVERED').foreground),
      'PICKED_UP' => ('Sudah diambil', statusTone('PICKED_UP').foreground),
      'CANCELLED' => ('Dibatalkan', statusTone('CANCELLED').foreground),
      _ => (order.status, GreenLoopColors.muted),
    };
String _stepText(String step) => switch (step) {
  'CREATED' => 'Pesanan dibuat',
  'PENDING' => 'Menunggu pembayaran',
  'PAID' => 'Dibayar',
  'PROCESSING' => 'Sedang disiapkan',
  'PACKED' => 'Dikemas',
  'COURIER_BOOKED' => 'Kurir disiapkan',
  'SHIPPED' => 'Dalam pengiriman',
  'DELIVERED' => 'Diterima',
  'READY_FOR_PICKUP' => 'Siap diambil',
  'PICKED_UP' => 'Sudah diambil',
  _ => step,
};
