import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/theme/greenloop_theme.dart';
import '../../../shared/widgets/mobile_viewport_frame.dart';
import '../../auth/services/auth_service.dart';
import '../../mitra/data/mitra_shop_service.dart';

/// Consumer-facing commerce screens. Catalog/cart/order data are loaded from
/// the same authenticated Django endpoints used by the Mitra shop.
class ConsumerCatalogPage extends StatefulWidget {
  const ConsumerCatalogPage({
    required this.authService,
    this.mitraCheckout = false,
    super.key,
  });
  final AuthService? authService;
  final bool mitraCheckout;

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
  int _cartCount = 0;
  bool _loading = true;
  String? _error;
  String _category = 'Semua';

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
        _service.products(search: _search.text),
        _service.cart(),
      ]);
      if (!mounted) return;
      setState(() {
        _products = results[0] as List<ShopProduct>;
        _cartCount = (results[1] as ShopCart).count;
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
      toolbarHeight: 62,
      titleSpacing: 18,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Katalog Produk', style: TextStyle(fontSize: 16)),
          Text(
            'Sabun eco-enzyme · ${_products.length} produk',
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
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => MobileViewportFrame(
                child: ConsumerCartPage(
                  authService: widget.authService,
                  mitraCheckout: widget.mitraCheckout,
                ),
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
                    hintText: 'Cari sabun, pouch, paket...',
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
            children: ['Semua', ...categories].map((category) => Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(category, style: const TextStyle(fontSize: 10)),
                selected: _category == category,
                onSelected: (_) => setState(() => _category = category),
                visualDensity: VisualDensity.compact,
                showCheckmark: false,
                labelPadding: const EdgeInsets.symmetric(horizontal: 5),
                selectedColor: GreenLoopColors.forest2,
                backgroundColor: Colors.white,
                labelStyle: TextStyle(
                  color: _category == category ? Colors.white : GreenLoopColors.ink,
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide(
                  color: _category == category ? GreenLoopColors.forest2 : GreenLoopColors.border,
                ),
                shape: const StadiumBorder(),
              ),
            )).toList(),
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
          child: const Row(
            children: [
              Icon(Icons.info_outline, size: 15, color: GreenLoopColors.forest2),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Harga yang tampil adalah harga Konsumen. Ongkir dihitung saat checkout.',
                  style: TextStyle(fontSize: 9, height: 1.25, color: GreenLoopColors.forest2),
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
                  : _products.isEmpty
                      ? _empty('Produk belum tersedia', 'Produk yang diterbitkan Admin akan tampil di sini.')
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: visibleProducts.isEmpty
                              ? ListView(children: [const SizedBox(height: 70), _inlineEmpty('Produk tidak ditemukan', 'Coba kategori atau kata pencarian lain.')])
                              : GridView.builder(
                                  padding: const EdgeInsets.fromLTRB(14, 1, 14, 14),
                                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 9,
                                    mainAxisSpacing: 9,
                                    childAspectRatio: .83,
                                  ),
                                  itemCount: visibleProducts.length,
                                  itemBuilder: (context, index) {
                                    final product = visibleProducts[index];
                                    return _ProductCard(
                                      product: product,
                                      onOpen: () => showModalBottomSheet<void>(
                                        context: context,
                                        isScrollControlled: true,
                                        backgroundColor: Colors.transparent,
                                        builder: (_) => _ProductDetail(
                                          product: product,
                                          onAdd: (quantity) async {
                                            Navigator.pop(context);
                                            await _add(product, quantity: quantity);
                                          },
                                        ),
                                      ),
                                      onAdd: () => _add(product),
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
            const Text('Pilih jenis produk', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final category in ['Semua', ...categories])
              ListTile(
                dense: true,
                title: Text(category, style: const TextStyle(fontSize: 13)),
                trailing: _category == category ? const Icon(Icons.check, color: GreenLoopColors.forest2) : null,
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
      title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Keranjang', style: TextStyle(fontSize: 16)),
        if (_cart != null)
          Text(
            '${_cart!.count} produk · ${(_cart!.weightGrams / 1000).toStringAsFixed(2)} kg',
            style: const TextStyle(
              fontSize: 10,
              color: GreenLoopColors.muted,
              fontWeight: FontWeight.w400,
            ),
          ),
      ]),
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
                          _priceRow('Ongkir & voucher', 'Dihitung saat checkout'),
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
                              builder: (_) => MobileViewportFrame(
                                child: ConsumerCheckoutPage(
                                  service: _service,
                                  cart: _cart!,
                                  mitraCheckout: widget.mitraCheckout,
                                ),
                              ),
                            ),
                          ).then((success) {
                            if (success == true) _load();
                          }),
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
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _destinationQuery = TextEditingController();
  Timer? _timer;
  List<ShopDestination> _destinations = const [];
  ShopDestination? _destination;
  List<ShopShippingOption> _options = const [];
  ShopShippingOption? _selected;
  String _fulfillmentMethod = 'courier';
  DateTime? _pickupDate;
  bool _searching = false, _quoting = false, _submitting = false;
  String? _error;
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
    setState(() {
      _destination = null;
      _options = const [];
      _selected = null;
    });
    if (query.trim().length < 2) {
      setState(() => _destinations = const []);
      return;
    }
    _timer = Timer(const Duration(milliseconds: 350), () async {
      setState(() {
        _searching = true;
        _error = null;
      });
      try {
        final found = await widget.service.searchDestinations(query.trim());
        if (mounted) setState(() => _destinations = found);
      } catch (e) {
        if (mounted) {
          setState(() {
            _destinations = const [];
            _error = '$e';
          });
        }
      } finally {
        if (mounted) setState(() => _searching = false);
      }
    });
  }

  Future<void> _quote() async {
    if (_destination == null) return;
    setState(() {
      _quoting = true;
      _error = null;
      _options = const [];
      _selected = null;
    });
    try {
      final options = widget.mitraCheckout
          ? await widget.service.shippingOptions(_destination!.id)
          : await widget.service.allShippingOptions(_destination!.id);
      if (mounted) {
        setState(() {
          _options = options;
          if (options.isEmpty) {
            _error = 'Tidak ada layanan kurir untuk tujuan ini.';
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Future<void> _choosePickupDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      useRootNavigator: false,
      initialDate: _pickupDate ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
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

  void _setFulfillmentMethod(String method) {
    setState(() {
      _fulfillmentMethod = method;
      _error = null;
      if (method == 'self_pickup') {
        _selected = null;
      }
    });
  }

  Future<void> _submit() async {
    if (_name.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      setState(() => _error = 'Lengkapi nama penerima dan nomor WhatsApp.');
      return;
    }
    if (_fulfillmentMethod == 'self_pickup' && _pickupDate == null) {
      setState(() => _error = 'Pilih tanggal pengambilan pesanan.');
      return;
    }
    if (_fulfillmentMethod == 'courier' &&
        (_address.text.trim().isEmpty ||
            _destination == null ||
            _selected == null)) {
      setState(() => _error = 'Lengkapi alamat, tujuan, dan pilihan kurir.');
      return;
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
        address: _fulfillmentMethod == 'courier' ? _address.text : '',
        destinationId: _fulfillmentMethod == 'courier' ? _destination!.id : '',
        destinationLabel: _fulfillmentMethod == 'courier'
            ? _destination!.label
            : '',
        shipping: _fulfillmentMethod == 'courier' ? _selected : null,
        pickupDate: _pickupDate,
      );
      if (!mounted) return;
      await _showPaymentLink(context, result.paymentUrl);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: GreenLoopColors.surface,
    appBar: AppBar(
      title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Checkout', style: TextStyle(fontSize: 16)),
        const Text('Pembayaran via Midtrans', style: TextStyle(fontSize: 10, color: GreenLoopColors.muted, fontWeight: FontWeight.w400)),
      ]),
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
          )
        else ...[
          _section(
            'Alamat pengiriman',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _destinationQuery,
                  onChanged: _search,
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
                        (d) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.location_on_outlined),
                          title: Text(
                            d.label,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onTap: () {
                            setState(() {
                              _destination = d;
                              _destinationQuery.text = d.label;
                              _destinations = const [];
                            });
                            _quote();
                          },
                        ),
                      ),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: _address,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alamat lengkap, nomor rumah, patokan',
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
                    onChanged: (value) => setState(() => _selected = value),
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
                                option.eta.isEmpty
                                    ? option.description
                                    : '${option.eta} hari · ${option.description}',
                                style: const TextStyle(fontSize: 11),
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
              const Divider(),
              _priceRow(
                'Total',
                _money(
                  widget.cart.subtotal +
                      (_fulfillmentMethod == 'courier'
                          ? (_selected?.cost ?? 0)
                          : 0),
                ),
                bold: true,
              ),
              const SizedBox(height: 6),
              const Text(
                'Pembayaran diproses melalui halaman Midtrans Sandbox.',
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
        child: Row(children: [
          Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Total bayar', style: TextStyle(fontSize: 9, color: GreenLoopColors.muted)),
            Text(_money(widget.cart.subtotal + (_fulfillmentMethod == 'courier' ? (_selected?.cost ?? 0) : 0)), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: GreenLoopColors.forest2)),
          ])),
          Expanded(flex: 2, child: FilledButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: _submitting ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.lock_outline, size: 16),
            label: Text(_submitting ? 'Memproses...' : 'Bayar via Midtrans', style: const TextStyle(fontSize: 11)),
          )),
        ]),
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
            'Terkirim' => o.status == 'DELIVERED',
            _ => true,
          },
        )
        .toList();
    return Scaffold(
      backgroundColor: GreenLoopColors.surface,
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.pageTitle, style: const TextStyle(fontSize: 16)),
          const Text('Status pembayaran diperbarui otomatis', style: TextStyle(fontSize: 9, color: GreenLoopColors.muted, fontWeight: FontWeight.w400)),
        ]),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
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
                            label: Text(f, style: const TextStyle(fontSize: 10)),
                            selected: _filter == f,
                            onSelected: (_) => setState(() => _filter = f),
                            visualDensity: VisualDensity.compact,
                            showCheckmark: false,
                            selectedColor: GreenLoopColors.forest2,
                            backgroundColor: Colors.white,
                            labelStyle: TextStyle(color: _filter == f ? Colors.white : GreenLoopColors.ink, fontWeight: FontWeight.w600),
                            side: BorderSide(color: _filter == f ? GreenLoopColors.forest2 : GreenLoopColors.border),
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
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _empty('Pesanan gagal dimuat', _error!, retry: _load);
    }
    if (shown.isEmpty) {
      return _empty(
        'Belum ada pesanan',
        'Pesanan yang dibuat dari akun ini akan muncul di sini.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
        children: shown
            .map(
              (order) => _ConsumerOrderCard(
                order: order,
                service: _service,
                onChanged: _load,
              ),
            )
            .toList(),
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
        builder: (_) => _TrackingSheet(order: order),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(13),
        decoration: _cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '#GL-${order.id.toUpperCase()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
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
              style: const TextStyle(fontSize: 11),
            ),
            const Divider(height: 17),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Total  ${_money(order.amount)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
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
                    onPressed: () => _showPaymentLink(context, order.snapUrl),
                    child: const Text('Bayar'),
                  ),
                if (order.status == 'SHIPPED')
                  OutlinedButton(
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => _TrackingSheet(order: order),
                    ),
                    child: const Text('Lacak'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackingSheet extends StatelessWidget {
  const _TrackingSheet({required this.order});
  final ShopOrder order;
  static const _steps = [
    ('CREATED', 'Pesanan dibuat'),
    ('PENDING', 'Menunggu pembayaran'),
    ('PAID', 'Dibayar'),
    ('PROCESSING', 'Sedang disiapkan'),
    ('PACKED', 'Dikemas'),
    ('COURIER_BOOKED', 'Kurir disiapkan'),
    ('SHIPPED', 'Dalam pengiriman'),
    ('DELIVERED', 'Diterima'),
  ];
  @override
  Widget build(BuildContext context) {
    final progress = order.status == 'PENDING'
        ? 1
        : _steps.indexWhere((step) => step.$1 == order.status);
    return SafeArea(
      child: Container(
        height: MediaQuery.sizeOf(context).height * .9,
        decoration: const BoxDecoration(
          color: GreenLoopColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 12, 10, 10),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Lacak Pesanan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text(_date(order.createdAt), style: const TextStyle(fontSize: 10, color: GreenLoopColors.muted)),
              ])),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ]),
          ),
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 20), children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: _cardDecoration(),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Pesanan', style: TextStyle(fontSize: 9, color: GreenLoopColors.muted)),
                    Text('#GL-${order.id.toUpperCase()}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ])),
                  _statusPill(_orderStatus(order).$1, _orderStatus(order).$2),
                ]),
                const Divider(height: 18),
                Row(children: [
                  Expanded(child: _trackingInfo('Kurir', order.courierName.isEmpty ? 'Belum ditentukan' : order.courierName)),
                  Expanded(child: _trackingInfo('No. resi', order.trackingNumber.isEmpty ? 'Belum tersedia' : order.trackingNumber)),
                  Expanded(child: _trackingInfo('Pembayaran', order.paymentStatus == 'PAID' ? 'Lunas' : 'Menunggu')),
                ]),
                if (order.destination.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.location_on_outlined, size: 14, color: GreenLoopColors.forest2),
                    const SizedBox(width: 4),
                    Expanded(child: Text(order.destination, style: const TextStyle(fontSize: 10, color: GreenLoopColors.muted))),
                  ]),
                ],
              ]),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: _cardDecoration(),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Perjalanan pesanan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 9),
                for (var i = 0; i < _steps.length; i++)
                  _TimelineStep(
                    title: _stepText(_steps[i].$1),
                    complete: progress >= 0 && i < progress,
                    current: i == progress,
                    last: i == _steps.length - 1,
                  ),
              ]),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: _cardDecoration(),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Isi paket', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 7),
                for (final item in order.items)
                  _priceRow('${item.name} × ${item.quantity}', _money(item.unitPrice * item.quantity)),
              ]),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(color: GreenLoopColors.green50, borderRadius: BorderRadius.circular(11), border: Border.all(color: GreenLoopColors.border)),
              child: const Row(children: [
                Icon(Icons.eco_outlined, size: 15, color: GreenLoopColors.forest2),
                SizedBox(width: 7),
                Expanded(child: Text('Status pesanan diperbarui oleh sistem dan admin.', style: TextStyle(fontSize: 10, color: GreenLoopColors.forest2))),
              ]),
            ),
          ])),
        ]),
      ),
    );
  }
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({required this.title, required this.complete, required this.current, required this.last});
  final String title;
  final bool complete;
  final bool current;
  final bool last;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 34,
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 20, child: Column(children: [
        Container(
          width: 15,
          height: 15,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: complete || current ? GreenLoopColors.forest2 : Colors.white,
            border: Border.all(color: complete || current ? GreenLoopColors.forest2 : GreenLoopColors.border, width: 1.5),
          ),
          child: complete ? const Icon(Icons.check, size: 10, color: Colors.white) : current ? const Icon(Icons.circle, size: 6, color: Colors.white) : null,
        ),
        if (!last) Expanded(child: Container(width: 2, color: complete ? GreenLoopColors.forest2 : GreenLoopColors.border)),
      ])),
      const SizedBox(width: 5),
      Expanded(child: Padding(
        padding: const EdgeInsets.only(top: 1),
        child: Text(title, style: TextStyle(fontSize: 10, color: complete || current ? GreenLoopColors.ink : GreenLoopColors.muted, fontWeight: current ? FontWeight.w700 : FontWeight.w400)),
      )),
      if (current) const Text('Sekarang', style: TextStyle(fontSize: 9, color: GreenLoopColors.forest2, fontWeight: FontWeight.w700)),
    ]),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.onOpen,
    required this.onAdd,
  });
  final ShopProduct product;
  final VoidCallback onOpen, onAdd;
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
            child: Container(
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: GreenLoopColors.mint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: _ProductImage(url: product.imageUrl, size: 78),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            product.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, height: 1.2, fontWeight: FontWeight.w700),
          ),
          if (product.category.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              product.category,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 8,
                color: GreenLoopColors.muted,
              ),
            ),
          ],
          const SizedBox(height: 3),
          Text(
            _money(product.priceB2c ?? product.price),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11),
          ),
          if (product.priceB2b != null)
            Text(
              'Grosir B2B ${_money(product.priceB2b!)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 8,
                color: GreenLoopColors.muted,
              ),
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
  const _ProductDetail({required this.product, required this.onAdd});
  final ShopProduct product;
  final ValueChanged<int> onAdd;

  @override
  State<_ProductDetail> createState() => _ProductDetailState();
}

class _ProductDetailState extends State<_ProductDetail> {
  int _quantity = 1;
  bool _retailSelected = true;
  ShopProduct get product => widget.product;
  ValueChanged<int> get onAdd => widget.onAdd;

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
              height: 205,
              width: double.infinity,
              color: GreenLoopColors.green100,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  _ProductImage(url: product.imageUrl, size: 124),
                  Positioned(
                    top: 8,
                    left: 12,
                    child: IconButton.filledTonal(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back, size: 19),
                      style: IconButton.styleFrom(backgroundColor: Colors.white),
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
                      Text('Stok ${product.stock}', style: const TextStyle(fontSize: 9, color: GreenLoopColors.muted)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(product.name, style: const TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  Text(_money(product.priceB2c ?? product.price), style: const TextStyle(fontSize: 15, color: GreenLoopColors.forest2, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  const Text('Jenis pembelian', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _PurchaseTypeCard(
                          title: 'Ritel (B2C)',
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
                          title: 'Grosir (B2B)',
                          price: product.priceB2b,
                          note: 'Khusus Mitra',
                          selected: false,
                          enabled: false,
                          onTap: _showPartnerPromo,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    const Icon(Icons.local_shipping_outlined, size: 14, color: GreenLoopColors.muted),
                    const SizedBox(width: 5),
                    Expanded(child: Text('Berat ${product.weightGrams} g / pcs · ongkir dihitung saat checkout', style: const TextStyle(fontSize: 9, color: GreenLoopColors.muted))),
                  ]),
                  const SizedBox(height: 12),
                  Text(product.description.isEmpty ? 'Informasi produk belum ditambahkan.' : product.description,
                    style: const TextStyle(fontSize: 11, height: 1.45, color: GreenLoopColors.muted)),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: GreenLoopColors.border))),
                child: Row(children: [
                  _QuantityControl(
                    value: _quantity,
                    minus: () => setState(() => _quantity = (_quantity - 1).clamp(1, maxQuantity).toInt()),
                    plus: () => setState(() => _quantity = (_quantity + 1).clamp(1, maxQuantity).toInt()),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: FilledButton(
                    onPressed: product.stock > 0 ? () => onAdd(_quantity) : null,
                    child: const Text('Tambah ke Keranjang', style: TextStyle(fontSize: 12)),
                  )),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPartnerPromo() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Harga Grosir khusus Mitra. Daftar sebagai Mitra untuk menikmati harga ini.',
        ),
        duration: Duration(seconds: 4),
      ),
    );
  }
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
                  color: enabled ? GreenLoopColors.forest2 : GreenLoopColors.muted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                price == null ? 'Belum tersedia' : _money(price!),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: price == null ? GreenLoopColors.muted : GreenLoopColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 9, color: GreenLoopColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductImage extends StatelessWidget {
  const _ProductImage({required this.url, required this.size});
  final String? url;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: GreenLoopColors.green100,
      borderRadius: BorderRadius.circular(12),
    ),
    child: url == null
        ? const Icon(
            Icons.eco_outlined,
            size: 38,
            color: GreenLoopColors.forest2,
          )
        : ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              url!,
              fit: BoxFit.contain,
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

Widget _inlineEmpty(String title, String message) => Container(
  margin: const EdgeInsets.only(top: 10),
  padding: const EdgeInsets.all(22),
  decoration: _cardDecoration(),
  child: Column(children: [
    const Icon(Icons.search_off_outlined, size: 30, color: GreenLoopColors.forest2),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    const SizedBox(height: 4),
    Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: GreenLoopColors.muted)),
  ]),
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
    Text(title, style: const TextStyle(fontSize: 8, color: GreenLoopColors.muted)),
    const SizedBox(height: 2),
    Text(value, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600)),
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
      child,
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
Future<void> _showPaymentLink(BuildContext context, String url) async {
  final paymentUri = Uri.tryParse(url);
  if (paymentUri == null || !paymentUri.hasScheme) {
    _showMessage(context, 'Tautan pembayaran Midtrans tidak valid.');
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 350),
      title: const Text('Lanjutkan pembayaran'),
      content: const Text(
        'Pesanan dibuat. Buka halaman Midtrans untuk menyelesaikan pembayaran.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Nanti'),
        ),
        FilledButton.icon(
          onPressed: () async {
            final opened = await launchUrl(
              paymentUri,
              mode: LaunchMode.externalApplication,
            );
            if (!dialogContext.mounted) return;
            if (opened) {
              Navigator.pop(dialogContext);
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
  );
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
(String, Color) _orderStatus(ShopOrder order) => switch (order.status) {
  'PENDING' => ('Menunggu Pembayaran', const Color(0xFFB87400)),
  'PAID' ||
  'PROCESSING' ||
  'PACKED' ||
  'COURIER_BOOKED' => ('Diproses', GreenLoopColors.forest2),
  'SHIPPED' => ('Dalam Pengiriman', const Color(0xFF3280C5)),
  'DELIVERED' => ('Terkirim', GreenLoopColors.forest2),
  'CANCELLED' => ('Dibatalkan', Colors.red),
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
  _ => step,
};
