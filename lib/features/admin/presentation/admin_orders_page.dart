import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../../auth/services/auth_service.dart';
import '../data/admin_management_service.dart';
import 'admin_widgets.dart';

class AdminOrdersPage extends StatefulWidget {
  const AdminOrdersPage({this.authService, super.key});

  final AuthService? authService;

  @override
  State<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends State<AdminOrdersPage> {
  static const _filters = ['Semua', 'Perlu diproses', 'Dikirim', 'Selesai'];
  late final AdminManagementService _service;
  List<AdminShopOrder> _orders = const [];
  bool _loading = true;
  String? _error;
  int _filter = 0;
  bool _updating = false;

  @override
  void initState() {
    super.initState();
    _service = AdminManagementService(widget.authService ?? defaultAuthService);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _service.orders();
      if (mounted) setState(() => _orders = rows);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<AdminShopOrder> get _visibleOrders => _orders
      .where((order) {
        switch (_filter) {
          case 1:
            return order.paymentStatus == 'PAID' &&
                !{
                  'SHIPPED',
                  'DELIVERED',
                  'PICKED_UP',
                  'CANCELLED',
                }.contains(order.status);
          case 2:
            return order.status == 'SHIPPED';
          case 3:
            return {'DELIVERED', 'PICKED_UP'}.contains(order.status);
          default:
            return true;
        }
      })
      .toList(growable: false);

  Future<void> _advance(AdminShopOrder order) async {
    final readyToBookCourier =
        order.status == 'PACKED' && order.method != 'self_pickup';
    if (readyToBookCourier ||
        order.status == 'COURIER_BOOKED' ||
        order.status == 'SHIPPED') {
      if (_updating) return;
      setState(() => _updating = true);
      try {
        if (readyToBookCourier || order.trackingNumber.isEmpty) {
          final tracking = await _askTracking('');
          if (tracking == null || tracking.isEmpty) return;
          final message = await _service.updateOrder(
            order,
            'COURIER_BOOKED',
            trackingNumber: tracking,
          );
          if (mounted) _message(message);
        } else {
          final result = await _service.simulateOrderDelivery(order.id);
          if (mounted) {
            _message(
              '${result['detail'] ?? 'Status pengiriman simulasi diperbarui.'}',
            );
          }
        }
        if (mounted) await _load();
      } catch (error) {
        if (mounted) _message('$error');
      } finally {
        if (mounted) setState(() => _updating = false);
      }
      return;
    }
    final next = _nextStatus(order);
    if (next == null || _updating) return;

    setState(() => _updating = true);
    try {
      final message = await _service.updateOrder(order, next);
      if (!mounted) return;
      _message(message);
      await _load();
    } catch (error) {
      if (mounted) _message('$error');
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<String?> _askTracking(String current) async {
    var trackingNumber = current;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Atur pengiriman'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Untuk simulasi proyek, masukkan nomor resi contoh. Setelah itu '
              'Admin dapat menandai pesanan sebagai terkirim melalui tombol '
              'simulasi. Status ini bukan scan resmi JNE/J&T.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: current,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              onChanged: (value) => trackingNumber = value,
              decoration: const InputDecoration(
                labelText: 'Nomor resi (simulasi)',
                hintText: 'Contoh: SIM-GL-0001',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, trackingNumber.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    return result?.trim();
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleOrders;
    final waiting = _orders
        .where((order) => order.paymentStatus != 'PAID')
        .length;
    final active = _orders
        .where(
          (order) =>
              !{'DELIVERED', 'PICKED_UP', 'CANCELLED'}.contains(order.status),
        )
        .length;

    return Scaffold(
      backgroundColor: GreenLoopColors.surface,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Pesanan Produk'),
                SizedBox(width: 6),
                AdminFloatingEmoji(emoji: '\u{1F6CD}', size: 17),
              ],
            ),
            Text(
              'Pantau pembayaran dan pengiriman',
              style: TextStyle(fontSize: 11, color: GreenLoopColors.muted),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            tooltip: 'Muat ulang pesanan',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: _OrderMetric(
                    label: 'Pesanan aktif',
                    value: _loading ? '…' : '$active',
                    icon: Icons.local_shipping_outlined,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _OrderMetric(
                    label: 'Menunggu bayar',
                    value: _loading ? '…' : '$waiting',
                    icon: Icons.hourglass_top_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _filters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) => ChoiceChip(
                  label: Text(_filters[index]),
                  selected: _filter == index,
                  onSelected: (_) => setState(() => _filter = index),
                  selectedColor: GreenLoopColors.forest2,
                  backgroundColor: Colors.white,
                  labelStyle: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _filter == index
                        ? Colors.white
                        : GreenLoopColors.textInk,
                  ),
                  side: BorderSide(
                    color: _filter == index
                        ? GreenLoopColors.forest2
                        : GreenLoopColors.border,
                  ),
                  shape: const StadiumBorder(),
                  showCheckmark: false,
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _OrdersNotice(
                icon: Icons.cloud_off_outlined,
                title: 'Pesanan belum dapat dimuat',
                detail: _error!,
                action: TextButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              )
            else if (visible.isEmpty)
              _OrdersNotice(
                icon: Icons.receipt_long_outlined,
                title: _filter == 0
                    ? 'Belum ada pesanan'
                    : 'Tidak ada pesanan di filter ini',
                detail: 'Pesanan dari Mitra dan Konsumen akan muncul di sini.',
              )
            else
              for (final order in visible)
                _OrderCard(
                  order: order,
                  updating: _updating,
                  onAdvance: () => _advance(order),
                ),
          ],
        ),
      ),
    );
  }
}

String? _nextStatus(AdminShopOrder order) => switch (order.status) {
  'PAID' => 'PROCESSING',
  'PROCESSING' => 'PACKED',
  'PACKED' =>
    order.method == 'self_pickup' ? 'READY_FOR_PICKUP' : 'COURIER_BOOKED',
  'READY_FOR_PICKUP' => 'PICKED_UP',
  _ => null,
};

String _statusLabel(String status) => switch (status) {
  'PENDING' => 'Menunggu pembayaran',
  'PAID' => 'Pembayaran lunas',
  'PROCESSING' => 'Sedang diproses',
  'PACKED' => 'Sudah dikemas',
  'COURIER_BOOKED' => 'Menunggu kurir',
  'SHIPPED' => 'Dalam pengiriman',
  'DELIVERED' => 'Terkirim',
  'READY_FOR_PICKUP' => 'Siap diambil',
  'PICKED_UP' => 'Sudah diambil',
  'CANCELLED' => 'Dibatalkan',
  _ => status,
};

String? _nextAction(String? status) => switch (status) {
  'PROCESSING' => 'Mulai proses',
  'PACKED' => 'Tandai sudah dikemas',
  'COURIER_BOOKED' => 'Atur pengiriman & masukkan resi',
  'SHIPPED' => 'Simulasikan paket terkirim',
  'READY_FOR_PICKUP' => 'Tandai siap diambil',
  'PICKED_UP' => 'Tandai sudah diambil',
  _ => null,
};

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.updating,
    required this.onAdvance,
  });

  final AdminShopOrder order;
  final bool updating;
  final VoidCallback onAdvance;

  @override
  Widget build(BuildContext context) {
    final next = _nextStatus(order);
    final canCheckCarrier = {
      'COURIER_BOOKED',
      'SHIPPED',
    }.contains(order.status);
    final isPickup = order.method == 'self_pickup';
    final code = order.id.length > 10
        ? order.id.substring(0, 10).toUpperCase()
        : order.id.toUpperCase();
    final delivery = isPickup
        ? 'Ambil sendiri${order.pickupDate.isEmpty ? '' : ' · ${order.pickupDate}'}'
        : '${order.courierName} ${order.courierService}'.trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: GreenLoopColors.border),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pesanan #$code',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              _StatusBadge(
                label:
                    '${adminEmojiForStatus(order.status)} ${_statusLabel(order.status)}',
                status: order.status,
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            '${order.buyerName} · @${order.username}',
            style: const TextStyle(fontSize: 11, color: GreenLoopColors.muted),
          ),
          const Divider(height: 20),
          Text(
            order.items.join(', '),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.payments_outlined,
                size: 16,
                color: GreenLoopColors.forest2,
              ),
              const SizedBox(width: 6),
              Text(
                _formatPrice(order.amount),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: GreenLoopColors.forest2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isPickup
                    ? Icons.storefront_outlined
                    : Icons.local_shipping_outlined,
                size: 15,
                color: GreenLoopColors.muted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  delivery.isEmpty
                      ? 'Layanan pengiriman belum tercatat'
                      : delivery,
                  style: const TextStyle(
                    fontSize: 11,
                    color: GreenLoopColors.muted,
                  ),
                ),
              ),
            ],
          ),
          if (order.trackingNumber.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              'Resi: ${order.trackingNumber}',
              style: const TextStyle(
                fontSize: 11,
                color: GreenLoopColors.muted,
              ),
            ),
          ],
          if (order.deliveryLatitude != null &&
              order.deliveryLongitude != null) ...[
            const SizedBox(height: 7),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 15,
                  color: GreenLoopColors.forest2,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'Titik alamat penerima: ${order.deliveryLatitude!.toStringAsFixed(6)}, ${order.deliveryLongitude!.toStringAsFixed(6)}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: GreenLoopColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (!isPickup && order.shippingAddress.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              order.shippingAddress,
              style: const TextStyle(
                fontSize: 10,
                color: GreenLoopColors.muted,
              ),
            ),
          ],
          if (order.paymentStatus != 'PAID')
            const Padding(
              padding: EdgeInsets.only(top: 9),
              child: Text(
                'Pesanan baru dapat diproses setelah pembayaran terkonfirmasi.',
                style: TextStyle(fontSize: 11, color: Color(0xFF9A6500)),
              ),
            )
          else if (next != null || canCheckCarrier) ...[
            const SizedBox(height: 11),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: updating ? null : onAdvance,
                icon: updating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.arrow_forward_rounded, size: 17),
                label: Text(
                  canCheckCarrier
                      ? order.trackingNumber.isEmpty
                            ? 'Masukkan resi simulasi'
                            : 'Simulasikan Terkirim (Mode Demo)'
                      : _nextAction(next) ?? 'Perbarui pesanan',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OrderMetric extends StatelessWidget {
  const _OrderMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: GreenLoopColors.border),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: GreenLoopColors.mint,
          child: Icon(icon, size: 18, color: GreenLoopColors.forest2),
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
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  color: GreenLoopColors.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.status});

  final String label;
  final String status;

  (Color, Color) get _palette => switch (status) {
    'PENDING' => (const Color(0xFFFFF1D8), const Color(0xFFA86608)),
    'PAID' => (const Color(0xFFE2F3FA), const Color(0xFF19759A)),
    'PROCESSING' => (const Color(0xFFF0E9FC), const Color(0xFF7547A5)),
    'PACKED' => (const Color(0xFFFFE9DC), const Color(0xFFB75B2D)),
    'COURIER_BOOKED' => (const Color(0xFFE7EEFF), const Color(0xFF4C62B8)),
    'SHIPPED' => (const Color(0xFFE0F3F2), const Color(0xFF197C78)),
    'DELIVERED' => (const Color(0xFFE4F3E7), const Color(0xFF31804A)),
    'READY_FOR_PICKUP' => (const Color(0xFFFCEAF2), const Color(0xFFAD4375)),
    'PICKED_UP' => (const Color(0xFFEAF4E4), const Color(0xFF557A32)),
    'CANCELLED' => (const Color(0xFFFBE6E5), const Color(0xFFC43E39)),
    _ => (const Color(0xFFF0F2EF), GreenLoopColors.muted),
  };

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = _palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    );
  }
}

class _OrdersNotice extends StatelessWidget {
  const _OrdersNotice({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(23),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: GreenLoopColors.border),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        CircleAvatar(
          radius: 25,
          backgroundColor: GreenLoopColors.mint,
          child: Icon(icon, color: GreenLoopColors.forest2),
        ),
        const SizedBox(height: 11),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: GreenLoopColors.muted),
        ),
        ?action,
      ],
    ),
  );
}

String _formatPrice(int value) =>
    'Rp ${value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
