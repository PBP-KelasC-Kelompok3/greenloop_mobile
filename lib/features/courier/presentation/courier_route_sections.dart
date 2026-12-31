part of 'courier_page.dart';

// Komponen rute, petunjuk arah, peta, serta tindakan pada tiap pickup.
extension _CourierRouteSections on _CourierDashboardPageState {
  // Pilih instruksi yang sedang aktif agar kartu navigasi dan daftar arah selaras.
  int _activeDirectionIndex(CourierPlan plan) {
    if (plan.directions.isEmpty) return -1;
    final visibleIndexes = <int>[];
    for (var i = 0; i < plan.directions.length; i++) {
      if (_directionLabel(plan.directions[i]).isNotEmpty) visibleIndexes.add(i);
    }
    if (visibleIndexes.isEmpty) return -1;

    final selected = _selectedDirectionIndex;
    if (selected != null) {
      if (selected >= 0 &&
          selected < plan.directions.length &&
          _directionLabel(plan.directions[selected]).isNotEmpty) {
        return selected;
      }
      for (final index in visibleIndexes) {
        if (index >= selected) return index;
      }
      for (final index in visibleIndexes.reversed) {
        if (index < selected) return index;
      }
    }

    final instruction = _normalizeDirectionText(
      _directionLabel({'text': plan.navigation?['instruction']}),
    );
    if (instruction.isNotEmpty) {
      for (final index in visibleIndexes) {
        if (_normalizeDirectionText(_directionLabel(plan.directions[index])) ==
            instruction) {
          return index;
        }
      }
    }

    for (final index in visibleIndexes) {
      if (index > 0) return index;
    }
    return visibleIndexes.first;
  }

  // Rapikan teks agar instruksi API bisa dicocokkan tanpa beda kapital/spasi.
  String _normalizeDirectionText(String value) =>
      value.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
  // Utamakan instruksi belok API; sediakan pesan tujuan jika arahan belum ada.
  Map<String, dynamic>? _navigationFor(CourierPlan plan) {
    if (plan.directions.isEmpty) {
      if (plan.navigation != null) return plan.navigation;
      final pendingStops = plan.stops.where((stop) => !stop.isDone);
      final nextStop = pendingStops.isEmpty ? null : pendingStops.first;
      if (plan.targetId == null && nextStop == null) return null;
      final targetName =
          plan.targetName ?? nextStop?.name ?? 'titik berikutnya';
      return {
        'instruction': 'Menuju $targetName',
        'distance_text': '',
        'target': targetName,
        'notice': plan.origin == null
            ? 'Aktifkan lokasi untuk petunjuk belok dari posisimu.'
            : 'Petunjuk belok belum tersedia untuk rute ini.',
      };
    }
    final index = _activeDirectionIndex(plan);
    final direction = plan.directions[index];
    final distance = direction['distance'];
    return {
      ...?plan.navigation,
      'instruction': direction['text'] ?? 'Lanjutkan rute',
      'distance_text': distance ?? '',
      'target': plan.targetName ?? plan.navigation?['target'] ?? 'tujuan',
    };
  }

  // Kartu instruksi aktif dan jarak menuju belokan/tujuan berikutnya.
  Widget _routeNavigationCard(
    Map<String, dynamic> navigation,
    CourierPlan plan,
  ) {
    final activeIndex = _activeDirectionIndex(plan);
    final direction = activeIndex >= 0 && activeIndex < plan.directions.length
        ? plan.directions[activeIndex]
        : null;
    final iconName = '${direction?['icon'] ?? ''}';
    final icon = switch (iconName) {
      'arrow-left' => Icons.arrow_back_rounded,
      'arrow-right' => Icons.arrow_forward_rounded,
      'rotate-cw' => Icons.refresh_rounded,
      'map-pin' => Icons.location_on_outlined,
      _ => Icons.arrow_upward_rounded,
    };
    final distanceText = '${navigation['distance_text'] ?? ''}'.trim();
    final instruction = '${navigation['instruction'] ?? 'Lanjutkan rute'}';
    final hasArrived = instruction.trim().toLowerCase() == 'tiba di tujuan';
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: _darkGreen,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFF315F4D),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white, size: 25),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  distanceText.isEmpty ? instruction : distanceText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                if (!hasArrived)
                  Text(
                    navigation['notice']?.toString() ??
                        (distanceText.isEmpty
                            ? 'Petunjuk langkah belum tersedia.'
                            : instruction),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
              ],
            ),
          ),
          if (plan.directions.isNotEmpty) ...[
            const SizedBox(width: 8),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Langkah ${activeIndex + 1} dari ${plan.directions.length}',
                  style: const TextStyle(color: Colors.white70, fontSize: 10),
                ),
                const SizedBox(height: 5),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _routeStepButton(
                      icon: Icons.chevron_left_rounded,
                      onPressed: activeIndex <= 0
                          ? null
                          : () => _update(
                              () => _selectedDirectionIndex = activeIndex - 1,
                            ),
                    ),
                    const SizedBox(width: 5),
                    _routeStepButton(
                      icon: Icons.chevron_right_rounded,
                      onPressed: activeIndex >= plan.directions.length - 1
                          ? null
                          : () => _update(
                              () => _selectedDirectionIndex = activeIndex + 1,
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _routeStepButton({required IconData icon, VoidCallback? onPressed}) =>
      Material(
        color: onPressed == null
            ? const Color(0xFF153F30)
            : const Color(0xFF315F4D),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, color: Colors.white, size: 22),
          ),
        ),
      );

  // Preview ringkas rute untuk dashboard, dengan ukuran mengikuti lebar kolom.
  Widget _routePreview(
    CourierPlan plan,
    List<CourierStop> stops,
    int completedCount,
  ) {
    final pending = stops.where((stop) => !stop.isDone).toList();
    final nextStop = pending.isEmpty ? null : pending.first;
    return LayoutBuilder(
      builder: (context, constraints) {
        final previewWidth = constraints.maxWidth;
        final previewHeight = (previewWidth * 0.42)
            .clamp(270.0, 600.0)
            .toDouble();
        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            width: double.infinity,
            height: previewHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _RoutePreviewPainter(stops: stops)),
                Positioned(
                  top: 13,
                  left: 13,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: const [
                        BoxShadow(color: Color(0x180F3D2A), blurRadius: 9),
                      ],
                    ),
                    child: Text(
                      stops.isEmpty
                          ? 'Belum ada tugas'
                          : '$completedCount dari ${stops.length} titik selesai${_plan?.demoMode == true ? '' : ' · Depok'}',
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 13,
                  right: 13,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
                    decoration: BoxDecoration(
                      color: _darkGreen,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                stops.isEmpty
                                    ? 'Rute hari ini'
                                    : nextStop == null
                                    ? 'Semua titik selesai'
                                    : 'Berikutnya · ${nextStop.slot}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                stops.isEmpty
                                    ? 'Belum ada penjemputan'
                                    : nextStop == null
                                    ? 'Kerja bagus hari ini!'
                                    : nextStop.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: nextStop == null
                              ? widget.onOpenHistory
                              : widget.onOpenRoute,
                          style: FilledButton.styleFrom(
                            backgroundColor: _accent,
                            foregroundColor: _darkGreen,
                            padding: const EdgeInsets.symmetric(horizontal: 13),
                            minimumSize: const Size(0, 33),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                          child: Text(
                            nextStop == null ? 'Riwayat' : 'Buka Rute',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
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
      },
    );
  }

  // Rangkuman performa rute disusun dari statistik respons plan.
  Widget _performanceSummary(List<Map> summary) => Container(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
    decoration: BoxDecoration(
      color: _darkGreen,
      borderRadius: BorderRadius.circular(19),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'RINGKASAN PERFORMA',
          style: TextStyle(
            color: Color(0xFFA6E34E),
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        for (final item in summary) ...[
          const SizedBox(height: 11),
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFF315F4D),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  switch ('${item['icon'] ?? ''}') {
                    'truck' => Icons.local_shipping_outlined,
                    'calendar' => Icons.calendar_month_outlined,
                    _ => Icons.eco_outlined,
                  },
                  color: const Color(0xFFC5E8D0),
                  size: 21,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item['value'] ?? '–'}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${item['caption'] ?? ''}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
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
  );

  // Peta interaktif menampilkan titik pickup, jalur, dan posisi kurir.
  Widget _routeMap(CourierPlan plan) {
    final routePoints = plan.geometry
        .where((point) => point.length >= 2)
        .map((point) => LatLng(point[0], point[1]))
        .toList();
    final markers = <Marker>[];
    for (var index = 0; index < plan.stops.length; index++) {
      final stop = plan.stops[index];
      if (stop.latitude == null || stop.longitude == null) continue;
      markers.add(
        Marker(
          point: LatLng(stop.latitude!, stop.longitude!),
          width: 38,
          height: 38,
          child: CircleAvatar(
            backgroundColor: stop.isDone ? _green : _routeGreen,
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      );
    }
    final currentPosition = _lastRoutePosition;
    final origin = plan.origin;
    if (currentPosition != null &&
        _isInsideDepok(currentPosition.latitude, currentPosition.longitude)) {
      markers.add(
        Marker(
          point: LatLng(currentPosition.latitude, currentPosition.longitude),
          width: 24,
          height: 24,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF4285F4),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(color: Color(0x44000000), blurRadius: 5),
              ],
            ),
          ),
        ),
      );
    } else if (currentPosition == null &&
        origin != null &&
        origin.length >= 2) {
      markers.add(
        Marker(
          point: LatLng(origin[0], origin[1]),
          width: 38,
          height: 38,
          child: const Icon(Icons.my_location, color: Colors.blue, size: 28),
        ),
      );
    }
    final boundary = plan.boundary
        .where((point) => point.length >= 2)
        .map((point) => LatLng(point[0], point[1]))
        .toList(growable: false);
    final fitPoints = <LatLng>[
      ...routePoints,
      ...markers.map((marker) => marker.point),
    ];
    final center = routePoints.isNotEmpty
        ? routePoints.first
        : markers.isNotEmpty
        ? markers.first.point
        : boundary.isNotEmpty
        ? boundary[boundary.length ~/ 2]
        : const LatLng(-6.4025, 106.7942);
    return LayoutBuilder(
      builder: (context, constraints) {
        final mapWidth = constraints.maxWidth;
        final mapHeight = (mapWidth * 0.58).clamp(390.0, 740.0).toDouble();
        return ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: SizedBox(
            width: double.infinity,
            height: mapHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                FlutterMap(
                  mapController: _routeMapController,
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: 12,
                    initialCameraFit: fitPoints.length > 1
                        ? CameraFit.coordinates(
                            coordinates: fitPoints,
                            padding: const EdgeInsets.all(28),
                            maxZoom: 14,
                          )
                        : null,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'id.greenloop.mobile',
                      // Tile yang batal dimuat saat peta bergeser bisa tersangkut kosong.
                      tileProvider: NetworkTileProvider(
                        abortObsoleteRequests: false,
                      ),
                    ),
                    if (boundary.length > 2)
                      PolygonLayer(
                        polygons: [
                          Polygon(
                            points: boundary,
                            color: const Color(0x10145238),
                            borderColor: _routeGreen,
                            borderStrokeWidth: 1.4,
                          ),
                        ],
                      ),
                    if (routePoints.length > 1)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: routePoints,
                            color: const Color(0xFF3168EC),
                            strokeWidth: 5,
                            pattern: const StrokePattern.solid(),
                          ),
                        ],
                      ),
                    MarkerLayer(markers: markers),
                    RichAttributionWidget(
                      attributions: [
                        TextSourceAttribution(
                          '© OpenStreetMap contributors',
                          onTap: () => launchUrl(
                            Uri.https('www.openstreetmap.org', '/copyright'),
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (plan.routeSummary?.isNotEmpty == true)
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x22000000),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            plan.routeSummary!,
                            style: const TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _refreshingLocation ? null : _refreshFromLocation,
                      borderRadius: BorderRadius.circular(15),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x22000000),
                              blurRadius: 10,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: _refreshingLocation
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _green,
                                ),
                              )
                            : const Icon(
                                Icons.my_location,
                                color: _green,
                                size: 21,
                              ),
                      ),
                    ),
                  ),
                ),
                if (_navigationFor(plan) case final navigation?)
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: _routeNavigationCard(navigation, plan),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Gunakan satu controller per tugas agar input berat tetap tersimpan saat rebuild.
  TextEditingController _weightInputFor(CourierStop stop) =>
      _weightInputs.putIfAbsent(
        stop.id,
        // Mode demo: berat terisi dari estimasi, tetap bisa diubah.
        () => TextEditingController(
          text: stop.isDemo ? _kg(stop.estimatedKg) : '',
        ),
      );

  double? _distanceToStop(CourierStop stop) {
    final position = _lastRoutePosition;
    if (position == null || stop.latitude == null || stop.longitude == null) {
      return null;
    }
    return Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      stop.latitude!,
      stop.longitude!,
    );
  }

  // Urutkan tampilan pickup dengan tugas aktif berada di posisi yang jelas.
  Widget _pickupOrder(List<CourierStop> stops) {
    final activeIndex = stops.indexWhere((stop) => !stop.isDone);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 3, bottom: 8),
            child: Text(
              'Urutan Penjemputan',
              style: TextStyle(
                color: _ink,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          for (var index = 0; index < stops.length; index++) ...[
            if (index > 0) const SizedBox(height: 7),
            _pickupOrderItem(stops[index], index, activeIndex),
          ],
        ],
      ),
    );
  }

  // Penanda activeIndex membedakan tugas yang sedang dikerjakan dari antrean.
  Widget _pickupOrderItem(CourierStop stop, int index, int activeIndex) {
    final isCurrent = index == activeIndex;
    final label = stop.isDone
        ? 'Selesai'
        : isCurrent
        ? 'Menuju'
        : 'Berikutnya';
    final pillColor = stop.isDone
        ? const Color(0xFFEAF5EC)
        : isCurrent
        ? const Color(0xFFE5EEFF)
        : const Color(0xFFF0F3F0);
    final pillText = stop.isDone
        ? _green
        : isCurrent
        ? const Color(0xFF2864D8)
        : _muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCurrent ? _accent : _line,
          width: isCurrent ? 1.2 : 1,
        ),
        boxShadow: isCurrent
            ? const [
                BoxShadow(
                  color: Color(0x183DBE7E),
                  blurRadius: 0,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: isCurrent
                ? const Color(0xFF2864F0)
                : const Color(0xFFEAF5EC),
            child: Text(
              '${index + 1}',
              style: TextStyle(
                color: isCurrent ? Colors.white : _darkGreen,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stop.name,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${stop.slot} · est. ${_kg(stop.estimatedKg)} kg',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: pillColor,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: pillText,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Daftar instruksi lengkap; arah yang aktif disorot agar mudah diikuti.
  Widget _fullDirections(CourierPlan plan) {
    final pendingStops = plan.stops.where((stop) => !stop.isDone);
    final nextStop = pendingStops.isEmpty ? null : pendingStops.first;
    final targetName = plan.targetName ?? nextStop?.name ?? 'tujuan';
    final activeIndex = _activeDirectionIndex(plan);
    final visibleDirections = plan.directions.asMap().entries.where(
      (entry) => _directionLabel(entry.value).isNotEmpty,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 15, 15, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 3, bottom: 8),
            child: Text(
              'Petunjuk Arah ke $targetName',
              style: const TextStyle(
                color: _ink,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          for (final entry in visibleDirections)
            _directionItem(entry.value, entry.key == activeIndex),
        ],
      ),
    );
  }

  // Ambil teks instruksi dari beberapa bentuk respons API yang didukung.
  String _directionLabel(Map<String, dynamic> direction) {
    final text = direction['text']?.toString();
    final instruction = direction['instruction']?.toString();
    final raw = text != null && text.trim().isNotEmpty
        ? text
        : instruction ?? '';
    return raw
        .replaceAll(
          RegExp(
            r'[\u00a0\u00ad\u034f\u061c\u200b-\u200f\u2028-\u202f\u2060-\u206f\ufeff]',
          ),
          '',
        )
        .trim();
  }

  Widget _directionItem(Map<String, dynamic> direction, bool active) {
    final label = _directionLabel(direction);
    if (label.isEmpty) return const SizedBox.shrink();
    final icon = switch ('${direction['icon'] ?? ''}') {
      'arrow-left' => Icons.arrow_back_rounded,
      'arrow-right' => Icons.arrow_forward_rounded,
      'rotate-cw' => Icons.refresh_rounded,
      'map-pin' => Icons.location_on_outlined,
      _ => Icons.arrow_upward_rounded,
    };
    final distance =
        direction['distance_text']?.toString() ??
        direction['distance']?.toString() ??
        '';
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
      decoration: BoxDecoration(
        color: active ? const Color(0xFFEAF5EC) : Colors.white,
        borderRadius: BorderRadius.circular(13),
        // Satu warna saja: Flutter menolak borderRadius pada border beda warna.
        border: active
            ? const Border(left: BorderSide(color: _accent, width: 3))
            : const Border(bottom: BorderSide(color: Color(0xFFE8F0E8))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: active ? _darkGreen : const Color(0xFFEAF5EC),
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              color: active ? Colors.white : _darkGreen,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (distance.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    distance,
                    style: const TextStyle(color: _muted, fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Kartu detail mitra menyediakan aksi mulai atau selesaikan pickup.
  Widget _routeStopCard(CourierStop stop, int index, int total) {
    final weightController = _weightInputFor(stop);
    final weight =
        double.tryParse(weightController.text.replaceAll(',', '.')) ?? 0;
    final points = (weight * 10).round() * stop.pointsPerKg ~/ 10;
    final distance = _distanceToStop(stop);
    final canStart = !_saving && !stop.isActive;
    final canFinish =
        stop.isActive && (stop.isDemo || (distance != null && distance <= 100));
    final finishLabel = stop.isDemo
        ? 'Selesaikan Penjemputan (Mode Demo)'
        : 'Selesai Pikap';
    // Label mode demo panjang, jadi di mode demo kedua tombol ditumpuk.
    final startButton = SizedBox(
      width: double.infinity,
      height: 44,
      child: OutlinedButton.icon(
        onPressed: !canStart ? null : () => _startPickup(stop),
        style: OutlinedButton.styleFrom(
          backgroundColor: canStart ? _green : Colors.transparent,
          foregroundColor: canStart ? Colors.white : GreenLoopColors.muted,
          disabledForegroundColor: GreenLoopColors.muted,
          side: BorderSide(
            color: canStart ? _green : GreenLoopColors.fieldBorder,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: const Icon(Icons.near_me_outlined, size: 16),
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Mulai Perjalanan',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
    final finishButton = SizedBox(
      width: double.infinity,
      height: 44,
      child: FilledButton.icon(
        onPressed: !_saving && canFinish
            ? () => _finishPickup(stop, weightInput: weightController.text)
            : null,
        style: FilledButton.styleFrom(
          backgroundColor: _green,
          disabledBackgroundColor: const Color(0xFFEEF1EC),
          foregroundColor: Colors.white,
          disabledForegroundColor: GreenLoopColors.muted,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: _saving
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.check_rounded, size: 16),
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _saving ? 'Menyimpan...' : finishLabel,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF5EC),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Text(
              'Titik ${index + 1} dari $total',
              style: const TextStyle(
                color: _green,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            stop.name,
            style: const TextStyle(
              color: _ink,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (stop.address.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              addressLabel([stop.address]),
              style: const TextStyle(color: _muted, fontSize: 12, height: 1.4),
            ),
          ],
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Tanggal dan jam ditulis di dua baris supaya tidak terpotong.
                _routeFact('Slot', stop.slot.replaceFirst(' · ', '\n')),
                const SizedBox(width: 8),
                _routeFact('Estimasi', '${_kg(stop.estimatedKg)} kg'),
                const SizedBox(width: 8),
                _routeFact('Armada', stop.vehicle),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _pickupPhoto(stop),
          if (stop.photoNote.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Catatan mitra: ${stop.photoNote.trim()}',
              style: const TextStyle(color: _muted, fontSize: 12, height: 1.4),
            ),
          ],
          if (!stop.isDone && _plan?.isApproved == true) ...[
            const SizedBox(height: 16),
            const Text(
              'Berat bersih aktual (kg)',
              style: TextStyle(
                color: _ink,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 7),
            TextField(
              controller: weightController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: InputDecoration(
                hintText: 'mis. 2,0',
                suffixText: 'kg',
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: GreenLoopColors.fieldBorder,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: GreenLoopColors.fieldBorder,
                  ),
                ),
              ),
              onChanged: (_) => _update(() {}),
            ),
            const SizedBox(height: 7),
            Text(
              points > 0
                  ? '= $points Waste Points untuk mitra'
                  : 'Isi berat untuk melihat Waste Points.',
              style: const TextStyle(
                color: _green,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              stop.isDemo
                  ? stop.isActive
                        ? 'Mode demo: penjemputan bisa langsung diselesaikan tanpa pindah ke lokasi mitra.'
                        : 'Mode demo: tekan Mulai Perjalanan, lalu penjemputan bisa langsung diselesaikan dari mana saja.'
                  : distance == null
                  ? 'Aktifkan lokasi agar kedatangan di lokasi mitra bisa diverifikasi.'
                  : 'Selesaikan penjemputan setelah tiba dalam radius 100 m. Jarak saat ini sekitar ${distance.round()} m.',
              style: const TextStyle(color: _ink, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 12),
            if (stop.isDemo) ...[
              startButton,
              const SizedBox(height: 9),
              finishButton,
            ] else
              Row(
                children: [
                  Expanded(child: startButton),
                  const SizedBox(width: 9),
                  Expanded(child: finishButton),
                ],
              ),
          ],
        ],
      ),
    );
  }

  // Foto pengajuan membantu kurir mengenali limbah sebelum pickup.
  Widget _pickupPhoto(CourierStop stop) {
    final photoUrl = stop.photoUrl?.trim() ?? '';
    final hasPhoto = photoUrl.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: _line, style: BorderStyle.solid),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: hasPhoto ? () => _showFullPickupPhoto(photoUrl) : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: SizedBox(
                width: 54,
                height: 54,
                child: hasPhoto
                    ? Image.network(
                        photoUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            _pickupPhotoPlaceholder(),
                      )
                    : _pickupPhotoPlaceholder(),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasPhoto ? 'Foto limbah mitra' : 'Foto tidak tersedia',
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  hasPhoto
                      ? 'Ketuk foto untuk melihat ukuran penuh'
                      : 'Mitra belum mengunggah foto untuk penjemputan ini.',
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Buka foto pickup dalam layar penuh dan izinkan kurir memperbesar gambar.
  void _showFullPickupPhoto(String photoUrl) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4,
                child: SizedBox.expand(
                  child: Image.network(
                    photoUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) => const Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white70,
                        size: 48,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: SafeArea(
                child: IconButton(
                  tooltip: 'Tutup foto',
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  icon: const Icon(Icons.close_rounded),
                  color: Colors.white,
                  iconSize: 30,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pickupPhotoPlaceholder() => Container(
    color: const Color(0xFFEAF5EC),
    alignment: Alignment.center,
    child: const Icon(Icons.image_outlined, color: _green, size: 24),
  );

  Widget _routeFact(String label, String value) => Expanded(
    child: Container(
      constraints: const BoxConstraints(minHeight: 61),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF5EC),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 11),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _ink,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}
