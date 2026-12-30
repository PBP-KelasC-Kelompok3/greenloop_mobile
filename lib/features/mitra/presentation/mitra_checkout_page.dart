import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_client.dart';
import '../../../core/widgets/delivery_address_picker.dart';
import '../../../shared/format_labels.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../../../shared/widgets/payment_celebration_dialog.dart';
import '../data/mitra_shop_service.dart';
import 'mitra_orders_page.dart';

class MitraCheckoutPage extends StatefulWidget {
  const MitraCheckoutPage({
    required this.service,
    required this.cart,
    super.key,
  });
  final MitraShopService service;
  final ShopCart cart;
  @override
  State<MitraCheckoutPage> createState() => _MitraCheckoutPageState();
}

class _MitraCheckoutPageState extends State<MitraCheckoutPage> {
  static const _factoryAddress =
      'Jl. Prof. Dr. Sudjono D. Pusponegoro (Jl. Prof. Dr. Nugroho Notosusanto), Pondok Cina, Kecamatan Beji, Kota Depok, Jawa Barat 16424/16425';
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _voucher = TextEditingController();
  final _address = TextEditingController();
  final _destinationSearch = TextEditingController();
  Timer? _searchDebounce;
  int _destinationSearchGeneration = 0;
  String _mapAddressQuery = '';
  String _method = 'courier';
  DateTime? _pickupDate;
  List<ShopDestination> _destinations = const [];
  ShopDestination? _destination;
  DeliveryAddressSelection? _shippingPoint;
  List<ShopShippingOption> _options = const [];
  ShopShippingOption? _selectedOption;
  ShopVoucherPreview? _voucherPreview;
  bool _searching = false;
  bool _quoting = false;
  bool _checkingVoucher = false;
  bool _submitting = false;
  bool _checkoutOutcomeUncertain = false;
  String? _error;
  String? _voucherError;

  int get _totalDue =>
      _voucherPreview?.totalDue ??
      widget.cart.subtotal +
          (_method == 'courier' ? (_selectedOption?.cost ?? 0) : 0);

  /// Peta dibuka di alamat usaha Mitra; pabrik GreenLoop kalau belum ada.
  LatLng _mapStart = const LatLng(-6.3627, 106.82715);
  bool _startsAtProfile = false;
  String _profileAddress = '';

  // Data penerima diisi dari profil Mitra dan tetap bisa diubah.
  @override
  void initState() {
    super.initState();
    final user = widget.service.authService.currentUser;
    final profile = user?.mitraProfile;
    final picName = profile?.picName?.trim() ?? '';
    _name.text = picName.isNotEmpty ? picName : user?.user.displayName ?? '';
    final phone = (profile?.phoneNumber ?? '')
        .replaceAll(RegExp(r'\D'), '')
        .replaceFirst(RegExp(r'^62'), '0');
    if (phone.startsWith('08')) _phone.text = phone;
    _address.text = addressLabel([
      profile?.addressDetail,
      profile?.kelurahan,
      profile?.kecamatan,
      profile?.kota,
      profile?.provinsi,
    ]);
    _profileAddress = _address.text;
    final latitude = profile?.latitude;
    final longitude = profile?.longitude;
    if (latitude != null && longitude != null) {
      _mapStart = LatLng(latitude, longitude);
      _startsAtProfile = true;
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _name.dispose();
    _phone.dispose();
    _voucher.dispose();
    _address.dispose();
    _destinationSearch.dispose();
    super.dispose();
  }

  void _search(String value) {
    _searchDebounce?.cancel();
    final generation = ++_destinationSearchGeneration;
    setState(() {
      // Titik yang sudah dikunci tetap dipakai walau wilayah ongkir diganti.
      _destination = null;
      _options = const [];
      _selectedOption = null;
      _voucherPreview = null;
      _quoting = false;
      _error = null;
    });
    if (value.trim().length < 2) {
      setState(() {
        _destinations = const [];
        _searching = false;
      });
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 350), () async {
      setState(() {
        _searching = true;
        _error = null;
      });
      try {
        final results = await widget.service.searchDestinations(value.trim());
        if (!mounted || generation != _destinationSearchGeneration) return;
        setState(() => _destinations = results);
      } catch (error) {
        await _refreshSessionIfRejected(error);
        if (mounted && generation == _destinationSearchGeneration) {
          setState(() {
            _destinations = const [];
            _error = '$error';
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

  /// Wilayah ongkir hanya menggeser peta kalau pin belum punya tempat pasti:
  /// belum dikunci, dan bukan titik usaha untuk alamat yang masih sama.
  bool get _pinFollowsRegion =>
      _shippingPoint == null &&
      !(_startsAtProfile && _address.text.trim() == _profileAddress);

  void _onDestinationInput(String query) {
    if (_pinFollowsRegion) setState(() => _mapAddressQuery = query);
    _search(query);
  }

  Future<void> _getQuotes() async {
    if (_destination == null) return;
    final requestedDestinationId = _destination!.id;
    setState(() {
      _quoting = true;
      _error = null;
      _options = const [];
      _selectedOption = null;
      _voucherPreview = null;
    });
    try {
      final options = await widget.service.shippingOptions(
        requestedDestinationId,
      );
      if (mounted && _destination?.id == requestedDestinationId) {
        setState(() {
          _options = options;
          if (options.isEmpty) _error = 'Belum ada layanan ekspedisi untuk alamat ini. Periksa konfigurasi RajaOngkir.';
        });
      }
    } catch (error) {
      await _refreshSessionIfRejected(error);
      if (mounted && _destination?.id == requestedDestinationId) {
        setState(() => _error = '$error');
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

  Future<void> _previewVoucher() async {
    final code = _voucher.text.trim();
    if (code.isEmpty) {
      setState(() {
        _voucherPreview = null;
        _voucherError = 'Masukkan kode voucher Mitra terlebih dahulu.';
      });
      return;
    }
    if (_method == 'courier' && _selectedOption == null) {
      setState(() {
        _voucherPreview = null;
        _voucherError = 'Pilih layanan kurir sebelum menghitung potongan.';
      });
      return;
    }
    setState(() {
      _checkingVoucher = true;
      _voucherPreview = null;
      _voucherError = null;
    });
    try {
      final preview = await widget.service.previewRewardVoucher(
        code: code,
        subtotal: widget.cart.subtotal,
        shippingCost: _method == 'courier' ? _selectedOption!.cost : 0,
        wholesaleOrder: widget.cart.count >= 24,
      );
      if (mounted) setState(() => _voucherPreview = preview);
    } catch (error) {
      if (mounted) setState(() => _voucherError = '$error');
    } finally {
      if (mounted) setState(() => _checkingVoucher = false);
    }
  }

  Future<void> _choosePickupDate() async {
    final now = DateTime.now();
    final firstAvailableDate = _firstAvailablePickupDate(now);
    final selectedDate = _pickupDate;
    final initialDate = selectedDate == null ||
            selectedDate.isBefore(firstAvailableDate) ||
            selectedDate.weekday == DateTime.sunday
        ? firstAvailableDate
        : selectedDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstAvailableDate,
      lastDate: firstAvailableDate.add(const Duration(days: 365)),
      selectableDayPredicate: (date) => date.weekday != DateTime.sunday,
      helpText: 'Pilih tanggal pengambilan',
    );
    if (picked != null && mounted) setState(() => _pickupDate = picked);
  }

  bool _isWithinFactoryPickupHours(DateTime time) {
    final minuteOfDay = time.hour * 60 + time.minute;
    return minuteOfDay >= 8 * 60 && minuteOfDay <= 17 * 60;
  }

  DateTime _firstAvailablePickupDate(DateTime now) {
    var date = DateUtils.dateOnly(now);
    if (date.weekday == DateTime.sunday ||
        !_isWithinFactoryPickupHours(now)) {
      date = date.add(const Duration(days: 1));
    }
    while (date.weekday == DateTime.sunday) {
      date = date.add(const Duration(days: 1));
    }
    return date;
  }

  Future<void> _submit() async {
    if (_checkoutOutcomeUncertain) return;
    if (_name.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      setState(
        () => _error = 'Isi nama penerima dan nomor WhatsApp terlebih dahulu.',
      );
      return;
    }
    if (!RegExp(r'^08\d{8,11}$').hasMatch(_phone.text.trim())) {
      setState(
        () =>
            _error = 'Nomor WhatsApp harus diawali 08 dan berisi 10–13 digit.',
      );
      return;
    }
    if (_method == 'courier') {
      if (_destination == null) {
        setState(
          () => _error =
              'Pilih wilayah tujuan dari hasil pencarian agar ongkir RajaOngkir bisa dihitung.',
        );
        return;
      }
      if (_address.text.trim().isEmpty) {
        setState(
          () => _error = 'Isi alamat jalan, nomor rumah, atau patokan pengiriman.',
        );
        return;
      }
      if (_shippingPoint == null) {
        setState(() => _error = 'Tentukan dan konfirmasi titik alamat di peta.');
        return;
      }
      if (_selectedOption == null) {
        setState(
          () => _error =
              'Pilih layanan kurir dari daftar RajaOngkir sebelum membuat pesanan.',
        );
        return;
      }
    }
    if (_method == 'self_pickup' && _pickupDate == null) {
      setState(() => _error = 'Pilih tanggal rencana pengambilan di pabrik.');
      return;
    }
    if (_method == 'self_pickup' && _pickupDate!.weekday == DateTime.sunday) {
      setState(
        () => _error = 'Pengambilan di pabrik tidak tersedia hari Minggu.',
      );
      return;
    }
    if (_method == 'self_pickup' &&
        DateUtils.isSameDay(_pickupDate, DateTime.now()) &&
        !_isWithinFactoryPickupHours(DateTime.now())) {
      setState(
        () => _error =
            'Pengambilan di pabrik hanya tersedia pukul 08.00–17.00 WIB. Silakan pilih jadwal hari lain.',
      );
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
        method: _method,
        address: _method == 'courier'
            ? _shippingPoint!.addressForOrder(_address.text)
            : _address.text,
        destinationId: _destination?.id ?? '',
        destinationLabel: _destination?.label ?? '',
        deliveryLatitude: _method == 'courier'
            ? _shippingPoint?.point.latitude
            : null,
        deliveryLongitude: _method == 'courier'
            ? _shippingPoint?.point.longitude
            : null,
        shipping: _selectedOption,
        pickupDate: _pickupDate,
        voucherCode: _voucher.text,
      );
      if (!mounted) return;
      final confirmedByUser =
          result.alreadyPaid || await _showPaymentLink(result.paymentUrl);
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
          if (confirmedOrder != null && mounted) {
            await showDialog<void>(
              context: context,
              barrierDismissible: false,
              builder: (_) => PaymentCelebrationDialog(
                orderId: confirmedOrder.id,
                amount: confirmedOrder.amount,
              ),
            );
          } else if (mounted) {
            _showMessage(
              'Pembayaran belum terkonfirmasi. Kamu bisa cek lagi di Riwayat Pesanan.',
            );
          }
        } catch (_) {
          if (mounted) {
            _showMessage(
              'Pembayaran sedang diperiksa. Cek statusnya lagi di Riwayat Pesanan.',
            );
          }
        }
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = '$error';
          _checkoutOutcomeUncertain =
              error is ApiException && error.statusCode >= 500;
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
        builder: (_) => MitraOrdersPage(service: widget.service),
      ),
    );
    if (mounted) {
      setState(() {
        _checkoutOutcomeUncertain = false;
        _error = null;
      });
    }
  }

  Future<bool> _showPaymentLink(String url) async {
    final paymentUri = Uri.tryParse(url);
    if (paymentUri == null || !paymentUri.hasScheme) {
      _showMessage('Tautan pembayaran Midtrans tidak valid.');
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
                          'Halaman pembayaran tidak dapat dibuka. Buka Riwayat Pesanan untuk mencoba lagi.',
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

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: GreenLoopColors.surface,
    appBar: AppBar(title: const Text('Checkout')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        _section(
          'Ringkasan pesanan',
          Column(
            children: [
              for (final line in widget.cart.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${line.name}  ×  ${line.quantity}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      Text(
                        _rupiah(line.lineTotal),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              const Divider(),
              _row('Subtotal produk', _rupiah(widget.cart.subtotal)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _section(
          'Data penerima',
          Column(
            children: [
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nama penerima'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(13),
                ],
                decoration: const InputDecoration(labelText: 'Nomor WhatsApp'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _section(
          'Cara menerima pesanan',
          RadioGroup<String>(
            groupValue: _method,
            onChanged: (value) {
              if (_submitting || value == null) return;
              setState(() {
                _method = value;
                _error = null;
                _voucherPreview = null;
                _voucherError = null;
              });
            },
            child: Column(
              children: [
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  value: 'courier',
                  enabled: !_submitting,
                  title: const Text('Kirim dengan JNE / J&T'),
                  subtitle: const Text(
                    'Layanan dan ongkir mengikuti hasil RajaOngkir',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  value: 'self_pickup',
                  enabled: !_submitting,
                  title: const Text('Ambil sendiri di pabrik'),
                  subtitle: const Text(
                    'Tanpa ongkir. Admin akan mengonfirmasi kesiapan barang.',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_method == 'courier')
          RadioGroup<ShopShippingOption>(
            groupValue: _selectedOption,
            onChanged: (value) => setState(() {
              _selectedOption = value;
              _voucherPreview = null;
              _voucherError = null;
            }),
            child: _section(
              'Alamat pengiriman Mitra',
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _destinationSearch,
                    onChanged: _onDestinationInput,
                    decoration: InputDecoration(
                      labelText: 'Cari kelurahan atau kecamatan',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searching
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                  if (_destinations.isNotEmpty && _destination == null)
                    ..._destinations.map(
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
                            _searchDebounce?.cancel();
                            _destinationSearchGeneration++;
                            setState(() {
                              _destination = d;
                              _destinationSearch.text = d.label;
                              if (_pinFollowsRegion) {
                                _mapAddressQuery = d.label;
                              }
                              _destinations = const [];
                              _searching = false;
                            });
                            _getQuotes();
                          },
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _address,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Alamat lengkap, nomor, patokan',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Titik alamat pengiriman',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  DeliveryAddressPicker(
                    key: const ValueKey('mitra-delivery-address-picker'),
                    initialPoint: _mapStart,
                    addressToLocate: _mapAddressQuery,
                    searchLocations: (query) =>
                        widget.service.searchMapLocations(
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
                  if (_destination != null) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _quoting ? null : _getQuotes,
                      icon: const Icon(Icons.local_shipping_outlined),
                      label: Text(
                        _quoting
                            ? 'Menghitung ongkir...'
                            : 'Lihat layanan dan ongkir',
                      ),
                    ),
                    for (final option in _options)
                      RadioListTile<ShopShippingOption>(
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
                            option.description,
                            option.eta,
                          ].where((part) => part.isNotEmpty).join(' · '),
                          style: const TextStyle(fontSize: 11),
                        ),
                        secondary: Text(
                          _rupiah(option.cost),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          )
        else
          _section(
            'Lokasi pengambilan',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.factory_outlined,
                  color: GreenLoopColors.forest2,
                ),
                const SizedBox(height: 8),
                const Text(
                  _factoryAddress,
                  style: TextStyle(fontSize: 13, height: 1.5),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Pengambilan hanya dilayani pukul 08.00–17.00 WIB. Pilih tanggal rencana agar Admin dapat menyiapkan pesanan.',
                  style: TextStyle(
                    color: GreenLoopColors.muted,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _choosePickupDate,
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(
                    _pickupDate == null
                        ? 'Pilih tanggal pengambilan'
                        : dateLabel(_pickupDate!),
                  ),
                ),
              ],
            ),
          ),
        if (_error != null) ...[const SizedBox(height: 12), _errorBox(_error!)],
        const SizedBox(height: 12),
        _section(
          'Pembayaran',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pembayaran diproses lewat halaman Midtrans setelah pesanan dibuat.',
                style: TextStyle(
                  fontSize: 12,
                  color: GreenLoopColors.muted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _voucher,
                textCapitalization: TextCapitalization.characters,
                onChanged: (_) => setState(() {
                  _voucherPreview = null;
                  _voucherError = null;
                }),
                onSubmitted: (_) => _previewVoucher(),
                decoration:
                    const InputDecoration(
                      labelText: 'Kode voucher Mitra (opsional)',
                      prefixIcon: Icon(Icons.confirmation_number_outlined),
                    ).copyWith(
                      suffixIcon: TextButton(
                        onPressed: _checkingVoucher ? null : _previewVoucher,
                        child: Text(_checkingVoucher ? 'Cek…' : 'Terapkan'),
                      ),
                    ),
              ),
              const SizedBox(height: 4),
              if (_voucherPreview != null) ...[
                Text(
                  'Voucher ${voucherTitleLabel(_voucherPreview!.title)} diterapkan.',
                  style: const TextStyle(
                    fontSize: 11,
                    color: GreenLoopColors.green700,
                  ),
                ),
              ] else if (_voucherError != null) ...[
                Text(
                  _voucherError!,
                  style: const TextStyle(fontSize: 11, color: Colors.red),
                ),
              ] else
                const Text(
                  'Terapkan kode untuk melihat potongan sebelum membayar.',
                  style: TextStyle(fontSize: 11, color: GreenLoopColors.muted),
                ),
              const SizedBox(height: 6),
              _row(
                'Ongkir',
                _method == 'self_pickup'
                    ? 'Gratis'
                    : _selectedOption == null
                    ? 'Dihitung dari alamat'
                    : _rupiah(_selectedOption!.cost),
              ),
              if ((_voucherPreview?.goodsDiscount ?? 0) > 0)
                _row(
                  'Potongan produk',
                  '-${_rupiah(_voucherPreview!.goodsDiscount)}',
                ),
              if ((_voucherPreview?.shippingDiscount ?? 0) > 0)
                _row(
                  'Potongan ongkir',
                  '-${_rupiah(_voucherPreview!.shippingDiscount)}',
                ),
              _row('Total sementara', _rupiah(_totalDue), bold: true),
            ],
          ),
        ),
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
                    _rupiah(_totalDue),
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
                onPressed: _submitting ||
                        _method == 'courier' && (_searching || _quoting)
                    ? null
                    : _checkoutOutcomeUncertain
                    ? _checkOrdersBeforeRetry
                    : _submit,
                icon: _submitting ||
                        _method == 'courier' && (_searching || _quoting)
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _checkoutOutcomeUncertain
                            ? Icons.receipt_long_outlined
                            : Icons.lock_outline,
                        size: 16,
                      ),
                label: Text(
                  _searching && _method == 'courier'
                      ? 'Mencari wilayah...'
                      : _quoting && _method == 'courier'
                      ? 'Menghitung ongkir...'
                      : _submitting
                      ? 'Memproses...'
                      : _checkoutOutcomeUncertain
                      ? 'Cek Riwayat Pesanan'
                      : 'Buat pesanan & bayar',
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

Widget _section(String title, Widget child) => Container(
  padding: const EdgeInsets.all(14),
  decoration: BoxDecoration(
    color: Colors.white,
    border: Border.all(color: GreenLoopColors.border),
    borderRadius: BorderRadius.circular(15),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 12),
      Material(type: MaterialType.transparency, child: child),
    ],
  ),
);
Widget _row(String label, String value, {bool bold = false}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
      Text(
        value,
        style: TextStyle(
          fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
          color: bold ? GreenLoopColors.forest2 : null,
        ),
      ),
    ],
  ),
);
Widget _errorBox(String message) => Container(
  padding: const EdgeInsets.all(12),
  decoration: BoxDecoration(
    color: const Color(0xFFFFE9E7),
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: const Color(0xFFFFC4BE)),
  ),
  child: Text(
    message,
    style: const TextStyle(color: Color(0xFFB83D35), fontSize: 12),
  ),
);
String _rupiah(int value) =>
    'Rp ${value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
