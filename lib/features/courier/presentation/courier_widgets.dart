part of 'courier_page.dart';

// Menggambar peta skematis dashboard tanpa memuat tile peta daring.

class _CourierFloatEmoji extends StatefulWidget {
  const _CourierFloatEmoji({
    required this.emoji,
    this.fontSize = 18,
    this.amplitude = 3,
  });
  final String emoji;
  final double fontSize;
  final double amplitude;
  @override
  State<_CourierFloatEmoji> createState() => _CourierFloatEmojiState();
}

class _CourierFloatEmojiState extends State<_CourierFloatEmoji>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat(reverse: true);
  }
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) => Transform.translate(
      offset: Offset(0, -widget.amplitude * Curves.easeInOut.transform(_controller.value)),
      child: Text(widget.emoji, style: TextStyle(fontSize: widget.fontSize)),
    ),
  );
}

String _courierStatusEmoji(String status) => switch (status) {
  'done' || 'Selesai' => '\u{2728}',
  'active' || 'Dalam perjalanan' || 'Menuju' => '\u{1F69A}',
  'scheduled' || 'Dijadwalkan' || 'Berikutnya' => '\u{1F4CD}',
  'cancelled' || 'Dibatalkan' => '\u{274C}',
  'LIVE' => '\u{1F31F}',
  'Sedang Bertugas' => '\u{1F6F5}',
  'Tidak Aktif' => '\u{1F4A4}',
  _ => '\u{1F4E6}',
};

class _RoutePreviewPainter extends CustomPainter {
  const _RoutePreviewPainter({required this.stops});

  final List<CourierStop> stops;

  @override
  // Gambar jalan, area hijau, jalur, dan marker secara proporsional pada kanvas.
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xFFF0F2E9), BlendMode.srcOver);

    final parkPaint = Paint()..color = const Color(0xFFDDEBCB);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * .70,
          size.height * .10,
          size.width * .24,
          size.height * .28,
        ),
        const Radius.circular(18),
      ),
      parkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * .06,
          size.height * .69,
          size.width * .27,
          size.height * .18,
        ),
        const Radius.circular(18),
      ),
      parkPaint,
    );

    final roadPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 10
      ..style = PaintingStyle.stroke;
    for (final x in [.30, .72]) {
      canvas.drawLine(
        Offset(size.width * x, 0),
        Offset(size.width * x, size.height),
        roadPaint,
      );
    }
    for (final y in [.43, .76]) {
      canvas.drawLine(
        Offset(0, size.height * y),
        Offset(size.width, size.height * y),
        roadPaint,
      );
    }

    final minorRoad = Paint()
      ..color = const Color(0xFFF7F8F3)
      ..strokeWidth = 4;
    canvas.drawLine(
      Offset(size.width * .51, 0),
      Offset(size.width * .51, size.height * .77),
      minorRoad,
    );
    canvas.drawLine(
      Offset(0, size.height * .59),
      Offset(size.width, size.height * .59),
      minorRoad,
    );

    final mainRoad = Paint()
      ..color = const Color(0xFFF2E5A8)
      ..strokeWidth = 7;
    canvas.drawLine(
      Offset(size.width * .31, 0),
      Offset(size.width * .31, size.height),
      mainRoad,
    );

    final water = ui.Path()
      ..moveTo(0, size.height * .84)
      ..lineTo(size.width, size.height * .92)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height);
    canvas.drawPath(water, Paint()..color = const Color(0xFFC9DDEC));

    final points = _markerPoints(size);
    if (points.length > 1) {
      final route = ui.Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        route.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(
        route,
        Paint()
          ..color = const Color(0xFF317CB5)
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
    }

    final activeIndex = stops.indexWhere((stop) => !stop.isDone);
    for (var index = 0; index < points.length; index++) {
      final point = points[index];
      canvas.drawCircle(
        point.translate(0, 2),
        15,
        Paint()..color = const Color(0x33000000),
      );
      canvas.drawCircle(point, 15, Paint()..color = Colors.white);
      final completed = stops[index].isDone;
      final active = index == activeIndex;
      final fill = completed
          ? const Color(0xFF4F684D)
          : active
          ? _darkGreen
          : const Color(0xFFEAF5EC);
      canvas.drawCircle(point, 12, Paint()..color = fill);
      final textPainter = TextPainter(
        text: TextSpan(
          text: '${index + 1}',
          style: TextStyle(
            color: completed || active ? Colors.white : _darkGreen,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(
        canvas,
        point.translate(-textPainter.width / 2, -textPainter.height / 2),
      );
    }
  }

  // Posisi titik memakai koordinat peta jika tersedia, lalu diskalakan ke kanvas.
  List<Offset> _markerPoints(Size size) {
    if (stops.isEmpty) return const [];
    final geocoded = stops.where(
      (stop) =>
          stop.latitude?.isFinite == true && stop.longitude?.isFinite == true,
    );
    final coordinates = geocoded.toList();
    final minLatitude = coordinates.isEmpty
        ? 0.0
        : coordinates
              .map((stop) => stop.latitude!)
              .reduce((a, b) => a < b ? a : b);
    final maxLatitude = coordinates.isEmpty
        ? 0.0
        : coordinates
              .map((stop) => stop.latitude!)
              .reduce((a, b) => a > b ? a : b);
    final minLongitude = coordinates.isEmpty
        ? 0.0
        : coordinates
              .map((stop) => stop.longitude!)
              .reduce((a, b) => a < b ? a : b);
    final maxLongitude = coordinates.isEmpty
        ? 0.0
        : coordinates
              .map((stop) => stop.longitude!)
              .reduce((a, b) => a > b ? a : b);
    final latitudeSpan = (maxLatitude - minLatitude).abs() < 0.0005
        ? 0.001
        : maxLatitude - minLatitude;
    final longitudeSpan = (maxLongitude - minLongitude).abs() < 0.0005
        ? 0.001
        : maxLongitude - minLongitude;

    return List.generate(stops.length, (index) {
      final stop = stops[index];
      final hasCoordinates =
          stop.latitude?.isFinite == true && stop.longitude?.isFinite == true;
      final fallbackX = stops.length == 1
          ? 0.5
          : 0.18 + 0.64 * index / (stops.length - 1);
      final fallbackY = 0.37 + (index.isEven ? -0.11 : 0.11);
      final x = hasCoordinates
          ? 0.12 + 0.76 * (stop.longitude! - minLongitude) / longitudeSpan
          : fallbackX;
      final y = hasCoordinates
          ? 0.18 + 0.48 * (maxLatitude - stop.latitude!) / latitudeSpan
          : fallbackY;
      return Offset(
        (size.width * x).clamp(18.0, size.width - 18.0),
        (size.height * y).clamp(18.0, size.height - 75.0),
      );
    });
  }

  @override
  // Gambar ulang hanya saat daftar stop berubah.
  bool shouldRepaint(covariant _RoutePreviewPainter oldDelegate) =>
      !identical(oldDelegate.stops, stops);
}

// Kartu angka ringkas yang dipakai ulang pada dashboard.
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.value,
    required this.label,
    this.icon,
    this.emoji,
    this.highlighted = false,
    this.minHeight = 66,
  });
  final String value;
  final String label;
  final IconData? icon;
  final String? emoji;
  final bool highlighted;
  final double minHeight;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minHeight: minHeight),
    padding: EdgeInsets.symmetric(
      horizontal: icon == null ? 9 : 14,
      vertical: icon == null ? 10 : 12,
    ),
    decoration: BoxDecoration(
      color: highlighted ? _darkGreen : Colors.white,
      borderRadius: BorderRadius.circular(13),
      border: highlighted ? null : Border.all(color: _line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon == null) ...[
          if (emoji != null) ...[
            Text(emoji!, style: const TextStyle(fontSize: 17)),
            const SizedBox(height: 3),
          ],
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _ink,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 10),
          ),
        ] else ...[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: highlighted
                  ? const Color(0xFF315F4D)
                  : const Color(0xFFDDF0E0),
              borderRadius: BorderRadius.circular(13),
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              color: highlighted ? const Color(0xFFC5E8D0) : _darkGreen,
              size: 24,
            ),
          ),
          const SizedBox(height: 13),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: highlighted ? Colors.white70 : _muted,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: highlighted ? Colors.white : _ink,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ],
    ),
  );
}
