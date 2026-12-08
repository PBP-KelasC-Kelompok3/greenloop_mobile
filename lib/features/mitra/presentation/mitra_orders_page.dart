import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/theme/greenloop_theme.dart';
import '../data/mitra_shop_service.dart';

class MitraOrdersPage extends StatefulWidget {
  const MitraOrdersPage({required this.service, super.key});
  final MitraShopService service;
  @override
  State<MitraOrdersPage> createState() => _MitraOrdersPageState();
}

class _MitraOrdersPageState extends State<MitraOrdersPage> {
  List<ShopOrder> _orders = const [];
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
      final orders = await widget.service.orders();
      if (mounted) setState(() => _orders = orders);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshPayment(ShopOrder order) async {
    try {
      await widget.service.refreshPayment(order.id);
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _pay(ShopOrder order) async {
    final uri = Uri.tryParse(order.snapUrl);
    if (uri == null || order.snapUrl.isEmpty) {
      await _refreshPayment(order);
      return;
    }
    await launchUrl(
      uri,
      webOnlyWindowName: kIsWeb ? '_blank' : null,
      mode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: GreenLoopColors.surface,
    appBar: AppBar(
      title: const Text('Riwayat Pesanan'),
      actions: [
        IconButton(
          onPressed: _loading ? null : _load,
          tooltip: 'Muat ulang',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? ListView(
              children: const [
                SizedBox(height: 230),
                Center(child: CircularProgressIndicator()),
              ],
            )
          : _error != null
          ? ListView(
              padding: const EdgeInsets.all(18),
              children: [
                _Notice(
                  title: 'Riwayat belum dapat dimuat',
                  message: _error!,
                  action: TextButton(
                    onPressed: _load,
                    child: const Text('Coba lagi'),
                  ),
                ),
              ],
            )
          : _orders.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(18),
              children: const [
                _Notice(
                  title: 'Belum ada pesanan',
                  message:
                      'Pesanan yang dibuat dari katalog akan tampil di sini.',
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                for (final order in _orders)
                  _OrderCard(
                    order: order,
                    service: widget.service,
                    onRefreshPayment: () => _refreshPayment(order),
                    onPay: () => _pay(order),
                  ),
              ],
            ),
    ),
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.service,
    required this.onRefreshPayment,
    required this.onPay,
  });
  final ShopOrder order;
  final MitraShopService service;
  final VoidCallback onRefreshPayment;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final status = _status(order.status);
    final isPickup = order.fulfillmentMethod == 'self_pickup';
    final steps = isPickup
        ? const [
            'ORDERED',
            'PAID',
            'PROCESSING',
            'PACKED',
            'READY_FOR_PICKUP',
            'PICKED_UP',
          ]
        : const [
            'ORDERED',
            'PAID',
            'PROCESSING',
            'PACKED',
            'COURIER_BOOKED',
            'SHIPPED',
            'DELIVERED',
          ];
    final statusIndex = steps.indexOf(order.status);
    final current = order.paymentStatus != 'PAID' || statusIndex < 0
        ? 1
        : statusIndex;
    final itemSummary = order.items
        .map((item) => '${item.name} × ${item.quantity}')
        .join(', ');

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: GreenLoopColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          expandedAlignment: Alignment.centerLeft,
          maintainState: true,
          title: Row(
            children: [
              Expanded(
                child: Text(
                  'Pesanan ${_shortId(order.id)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: status.$2.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status.$1,
                  style: TextStyle(
                    color: status.$2,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 5, right: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _formatDate(order.createdAt),
                  style: const TextStyle(
                    fontSize: 10,
                    color: GreenLoopColors.muted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  itemSummary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: GreenLoopColors.textInk,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _rupiah(order.amount),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: GreenLoopColors.forest2,
                  ),
                ),
              ],
            ),
          ),
          children: [
            const Divider(height: 16),
            for (final item in order.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.name} × ${item.quantity}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    Text(
                      _rupiah(item.unitPrice * item.quantity),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            _detail(
              Icons.inventory_2_outlined,
              isPickup
                  ? 'Ambil sendiri di pabrik'
                  : '${order.courierName} ${order.courierService}'.trim(),
            ),
            if (isPickup && order.pickupDate.isNotEmpty)
              _detail(
                Icons.calendar_month_outlined,
                'Rencana ambil: ${order.pickupDate}',
              ),
            if (order.destination.isNotEmpty)
              _detail(Icons.location_on_outlined, order.destination),
            if (order.trackingNumber.isNotEmpty)
              _detail(
                Icons.local_shipping_outlined,
                'No. resi: ${order.trackingNumber}',
              ),
            const SizedBox(height: 7),
            if (order.status == 'CANCELLED')
              const _CancelledOrderProgress()
            else
              _OrderTimeline(
                steps: steps,
                currentIndex: current,
                awaitingPayment: order.paymentStatus != 'PAID',
              ),
            if (!isPickup) ...[
              const SizedBox(height: 9),
              _MitraCarrierTracking(order: order, service: service),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Total dibayar',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  _rupiah(order.amount),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: GreenLoopColors.forest2,
                  ),
                ),
              ],
            ),
            if (order.paymentStatus == 'PENDING') ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onRefreshPayment,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(42),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 11,
                          height: 1.1,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: const Text('Cek pembayaran'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: order.snapUrl.isEmpty ? null : onPay,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(42),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 11,
                          height: 1.1,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: const Text('Bayar sekarang'),
                    ),
                  ),
                ],
              ),
            ],
            if (order.status == 'CANCELLED')
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Pembayaran gagal atau kedaluwarsa; stok pesanan sudah dilepas.',
                  style: TextStyle(color: GreenLoopColors.muted, fontSize: 11),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MitraCarrierTracking extends StatefulWidget {
  const _MitraCarrierTracking({required this.order, required this.service});

  final ShopOrder order;
  final MitraShopService service;

  @override
  State<_MitraCarrierTracking> createState() => _MitraCarrierTrackingState();
}

class _MitraCarrierTrackingState extends State<_MitraCarrierTracking> {
  Future<ShopTrackingData>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    if (widget.order.trackingSimulated ||
        widget.order.trackingNumber.trim().isEmpty) {
      return;
    }
    setState(() => _future = widget.service.trackOrder(widget.order.id));
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: GreenLoopColors.surface,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Pembaruan resmi ekspedisi',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ),
            if (widget.order.trackingNumber.isNotEmpty)
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Perbarui resi',
                onPressed: _load,
                icon: const Icon(Icons.refresh, size: 17),
              ),
          ],
        ),
        if (widget.order.trackingSimulated)
          const Text(
            'Pesanan ditandai terkirim melalui simulasi proyek; bukan scan resmi ekspedisi.',
            style: TextStyle(fontSize: 10, color: GreenLoopColors.muted),
          )
        else if (widget.order.trackingNumber.isEmpty)
          const Text(
            'Pelacakan akan tampil setelah admin memasukkan nomor resi.',
            style: TextStyle(fontSize: 10, color: GreenLoopColors.muted),
          )
        else if (_future == null)
          const Text('Menyiapkan pelacakan resi…')
        else
          FutureBuilder<ShopTrackingData>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(8),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              }
              if (snapshot.hasError) {
                return Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Scan resi belum dapat dimuat.',
                        style: TextStyle(
                          fontSize: 10,
                          color: GreenLoopColors.muted,
                        ),
                      ),
                    ),
                    TextButton(onPressed: _load, child: const Text('Coba lagi')),
                  ],
                );
              }
              final tracking = snapshot.data!;
              if (tracking.events.isEmpty) {
                return const Text(
                  'Belum ada pembaruan scan dari ekspedisi.',
                  style: TextStyle(fontSize: 10, color: GreenLoopColors.muted),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${tracking.courier} · ${tracking.awb} · ${tracking.status}',
                    style: const TextStyle(fontSize: 10),
                  ),
                  const SizedBox(height: 6),
                  for (final event in tracking.events)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.radio_button_checked,
                            size: 12,
                            color: GreenLoopColors.forest2,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              [
                                event.description,
                                event.date,
                                event.time,
                                event.location,
                              ].where((value) => value.isNotEmpty).join(' · '),
                              style: const TextStyle(fontSize: 10),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Text(
                    'Lokasi menunjukkan scan paket dari ekspedisi, bukan GPS kurir langsung.',
                    style: TextStyle(fontSize: 9, color: GreenLoopColors.muted),
                  ),
                ],
              );
            },
          ),
      ],
    ),
  );
}

class _OrderTimeline extends StatelessWidget {
  const _OrderTimeline({
    required this.steps,
    required this.currentIndex,
    required this.awaitingPayment,
  });

  final List<String> steps;
  final int currentIndex;
  final bool awaitingPayment;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(11, 11, 11, 5),
    decoration: BoxDecoration(
      color: GreenLoopColors.surface,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Perjalanan pesanan',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        for (var index = 0; index < steps.length; index++)
          _TimelineRow(
            label: awaitingPayment && steps[index] == 'PAID'
                ? 'Menunggu pembayaran'
                : _stepLabel(steps[index]),
            complete: index < currentIndex,
            current: index == currentIndex,
            last: index == steps.length - 1,
          ),
      ],
    ),
  );
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.label,
    required this.complete,
    required this.current,
    required this.last,
  });

  final String label;
  final bool complete;
  final bool current;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final color = complete || current
        ? GreenLoopColors.forest2
        : GreenLoopColors.border;
    final connectorColor = complete
        ? GreenLoopColors.forest2
        : GreenLoopColors.border;
    return SizedBox(
      height: last ? 29 : 34,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22,
            height: last ? 18 : 34,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                if (!last)
                  Positioned(
                    top: 14,
                    bottom: 0,
                    child: Container(width: 2, color: connectorColor),
                  ),
                Container(
                  width: 15,
                  height: 15,
                  decoration: BoxDecoration(
                    color: complete || current
                        ? GreenLoopColors.forest2
                        : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 1.5),
                  ),
                  child: complete
                      ? const Icon(Icons.check, size: 10, color: Colors.white)
                      : current
                      ? Center(
                          child: Container(
                            width: 5,
                            height: 5,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.2,
                  color: complete || current
                      ? GreenLoopColors.textInk
                      : GreenLoopColors.muted,
                  fontWeight: current ? FontWeight.w700 : FontWeight.w500,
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
}

class _CancelledOrderProgress extends StatelessWidget {
  const _CancelledOrderProgress();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: GreenLoopColors.red100,
      borderRadius: BorderRadius.circular(13),
    ),
    child: const Row(
      children: [
        Icon(Icons.cancel_outlined, color: GreenLoopColors.red, size: 19),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'Pesanan dibatalkan',
            style: TextStyle(
              color: GreenLoopColors.red,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.title, required this.message, this.action});
  final String title;
  final String message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: GreenLoopColors.border),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      children: [
        const Icon(
          Icons.receipt_long_outlined,
          color: GreenLoopColors.forest2,
          size: 35,
        ),
        const SizedBox(height: 10),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: GreenLoopColors.muted, fontSize: 12),
        ),
        ?action,
      ],
    ),
  );
}

Widget _detail(IconData icon, String value) => Padding(
  padding: const EdgeInsets.only(bottom: 6),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 15, color: GreenLoopColors.forest2),
      const SizedBox(width: 7),
      Expanded(
        child: Text(
          value,
          style: const TextStyle(fontSize: 11, color: GreenLoopColors.muted),
        ),
      ),
    ],
  ),
);
String _stepLabel(String value) => switch (value) {
  'ORDERED' => 'Pesanan dibuat',
  'PAID' => 'Dibayar',
  'PROCESSING' => 'Diproses',
  'PACKED' => 'Dikemas',
  'READY_FOR_PICKUP' => 'Siap diambil',
  'COURIER_BOOKED' => 'Siap diserahkan',
  'SHIPPED' => 'Dikirim',
  'PICKED_UP' => 'Diambil',
  'DELIVERED' => 'Diterima',
  _ => value,
};

(String, Color) _status(String value) => switch (value) {
  'PENDING' => ('Menunggu bayar', const Color(0xFFB87400)),
  'PAID' => ('Dibayar', GreenLoopColors.forest2),
  'PROCESSING' => ('Diproses', GreenLoopColors.forest2),
  'PACKED' => ('Dikemas', GreenLoopColors.forest2),
  'READY_FOR_PICKUP' => ('Siap diambil', GreenLoopColors.forest2),
  'COURIER_BOOKED' => ('Siap diserahkan', GreenLoopColors.forest2),
  'SHIPPED' => ('Dalam pengiriman', GreenLoopColors.forest2),
  'DELIVERED' => ('Terkirim', GreenLoopColors.forest2),
  'PICKED_UP' => ('Sudah diambil', GreenLoopColors.forest2),
  'CANCELLED' => ('Dibatalkan', Colors.redAccent),
  _ => (value, GreenLoopColors.muted),
};
String _shortId(String value) => value.length > 12
    ? value.substring(0, 12).toUpperCase()
    : value.toUpperCase();
String _formatDate(String value) {
  final date = DateTime.tryParse(value);
  return date == null
      ? value
      : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

String _rupiah(int value) =>
    'Rp ${value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
