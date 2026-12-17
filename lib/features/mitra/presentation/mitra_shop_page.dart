import 'package:flutter/material.dart';

import '../../../shared/theme/greenloop_theme.dart';
import '../../auth/services/auth_service.dart';
import '../data/mitra_shop_service.dart';
import 'mitra_cart_page.dart';
import 'mitra_orders_page.dart';

class MitraShopPage extends StatefulWidget {
  const MitraShopPage({this.authService, super.key});
  final AuthService? authService;

  @override
  State<MitraShopPage> createState() => _MitraShopPageState();
}

class _MitraShopPageState extends State<MitraShopPage> {
  late final MitraShopService _service;
  final _search = TextEditingController();
  List<ShopProduct> _products = const [];
  bool _loading = true;
  String? _error;
  int? _adding;
  String _category = 'Semua';

  @override
  void initState() {
    super.initState();
    _service = MitraShopService(widget.authService ?? defaultAuthService);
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
      final products = await _service.products(search: _search.text);
      if (mounted) setState(() => _products = products);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _add(ShopProduct product) async {
    setState(() => _adding = product.id);
    try {
      await _service.add(product.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${product.name} masuk ke keranjang')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _adding = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = <String>{
      for (final product in _products)
        if (product.category.trim().isNotEmpty) product.category.trim(),
    }.toList()..sort();
    final visibleProducts = _category == 'Semua'
        ? _products
        : _products.where((product) => product.category == _category).toList();
    return Scaffold(
    backgroundColor: GreenLoopColors.surface,
    appBar: AppBar(
      backgroundColor: GreenLoopColors.surface,
      title: const Text(
        'Belanja Produk',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      actions: [
        IconButton(
          tooltip: 'Riwayat pesanan',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MitraOrdersPage(service: _service),
            ),
          ),
          icon: const Icon(Icons.receipt_long_outlined),
        ),
        IconButton(
          tooltip: 'Keranjang',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => MitraCartPage(service: _service)),
          ),
          icon: const Icon(Icons.shopping_bag_outlined),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Text(
            'Produk GreenLoop',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Cari sabun GreenLoop',
              hintStyle: const TextStyle(fontSize: 13),
              suffixIcon: IconButton(
                onPressed: _load,
                icon: const Icon(Icons.arrow_forward),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_products.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['Semua', ...categories].map((category) => Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: ChoiceChip(
                    label: Text(category, style: const TextStyle(fontSize: 11)),
                    selected: _category == category,
                    onSelected: (_) => setState(() => _category = category),
                    visualDensity: VisualDensity.compact,
                    showCheckmark: false,
                    selectedColor: GreenLoopColors.paleGreen,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: _category == category
                            ? GreenLoopColors.forest2
                            : GreenLoopColors.border,
                      ),
                    ),
                  ),
                )).toList(),
              ),
            ),
          if (_products.isNotEmpty) const SizedBox(height: 10),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            _ShopNotice(
              icon: Icons.cloud_off_outlined,
              title: 'Katalog belum dapat dimuat',
              message: _error!,
              action: TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            )
          else if (_products.isEmpty)
            const _ShopNotice(
              icon: Icons.storefront_outlined,
              title: 'Belum ada produk tersedia',
              message: 'Produk dan harga Mitra akan tampil setelah Admin menambahkan katalog atau mengisi stok.',
            )
          else if (visibleProducts.isEmpty)
            const _ShopNotice(
              icon: Icons.search_off_outlined,
              title: 'Belum ada produk di jenis ini',
              message: 'Pilih jenis sabun lain atau lihat semua produk.',
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: visibleProducts.length,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 250,
                mainAxisExtent: 220,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemBuilder: (context, index) {
                final product = visibleProducts[index];
                return _ProductCard(
                  product: product,
                  adding: _adding == product.id,
                  onAdd: () => _add(product),
                );
              },
            ),
        ],
      ),
    ),
  );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.adding,
    required this.onAdd,
  });
  final ShopProduct product;
  final bool adding;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: GreenLoopColors.border),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (product.imageUrl != null)
          Image.network(
            product.imageUrl!,
            height: 76,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const _ProductImagePlaceholder(),
          )
        else
          const _ProductImagePlaceholder(),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (product.category.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  product.category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: GreenLoopColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _rupiah(product.price),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: GreenLoopColors.forest2,
                      ),
                    ),
                  ),
                  Text(
                    'Stok ${product.stock}',
                    style: TextStyle(
                      fontSize: 10,
                      color: product.stock > 0
                          ? GreenLoopColors.muted
                          : Colors.red.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: product.stock < 1 || adding ? null : onAdd,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 30),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: adding
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_shopping_cart, size: 15),
                  label: Text(
                    product.stock < 1 ? 'Stok habis' : 'Tambah ke keranjang',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ProductImagePlaceholder extends StatelessWidget {
  const _ProductImagePlaceholder();
  @override
  Widget build(BuildContext context) => Container(
    height: 76,
    width: double.infinity,
    color: GreenLoopColors.mint,
    child: const Icon(
      Icons.soap_outlined,
      size: 36,
      color: GreenLoopColors.forest2,
    ),
  );
}

class _ShopNotice extends StatelessWidget {
  const _ShopNotice({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: GreenLoopColors.border),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      children: [
        CircleAvatar(
          backgroundColor: GreenLoopColors.mint,
          child: Icon(icon, color: GreenLoopColors.forest2),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 5),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 11,
            height: 1.5,
            color: GreenLoopColors.muted,
          ),
        ),
        ?action,
      ],
    ),
  );
}

String _rupiah(int value) =>
    'Rp ${value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
