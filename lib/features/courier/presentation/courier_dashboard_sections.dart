part of 'courier_page.dart';

// Bagian tampilan dashboard: statistik, cuaca, status, dan daftar tugas.
extension _CourierDashboardSections on _CourierDashboardPageState {
  // Pilih ikon KPI dari label yang dikirim API.
  IconData _kpiIcon(String label) {
    final normalized = label.toLowerCase();
    if (normalized.contains('limbah') || normalized.contains('berat')) {
      return Icons.eco_outlined;
    }
    if (normalized.contains('selesai') || normalized.contains('pickup')) {
      return Icons.inventory_2_outlined;
    }
    if (normalized.contains('point')) return Icons.star_outline_rounded;
    if (normalized.contains('mitra')) return Icons.push_pin_outlined;
    return Icons.eco_outlined;
  }

  // Server kadang butuh lama; beri tahu kurir daripada bagian ini kosong.
  Widget _analyticsPlaceholder() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _line),
    ),
    child: Row(
      children: [
        if (_dashboardError == null)
          const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: _green),
          )
        else
          const Icon(Icons.cloud_off_outlined, color: _green, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            _dashboardError ?? 'Memuat statistik…',
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
        ),
        if (_dashboardError != null)
          TextButton(onPressed: _loadDashboard, child: const Text('Coba lagi')),
      ],
    ),
  );

  // Grafik dan ringkasan statistik mengikuti rentang yang dipilih kurir.
  Widget _analyticsSection(Map<String, dynamic> data) {
    final kpis = data['kpis'] as List? ?? const [];
    final chart = data['chart'] as Map? ?? const {};
    final bars = chart['bars'] as List? ?? const [];
    final ticks = chart['ticks'] as List? ?? const [];
    final composition = data['composition'] as List? ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: const Color(0xFFDDEBDD),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Row(
            children: [
              for (final range in const [
                ('7', 'Per Minggu'),
                ('30', 'Per Bulan'),
                ('365', 'Per Tahun'),
              ])
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      if (_dashboardRange != range.$1) {
                        _update(() => _dashboardRange = range.$1);
                        _loadDashboard();
                      }
                    },
                    child: AnimatedContainer(
                      duration: Duration.zero,
                      alignment: Alignment.center,
                      height: 29,
                      decoration: BoxDecoration(
                        color: _dashboardRange == range.$1
                            ? Colors.white
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: _dashboardRange == range.$1
                            ? const [
                                BoxShadow(
                                  color: Color(0x180F3D2A),
                                  blurRadius: 5,
                                  offset: Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        range.$2,
                        maxLines: 1,
                        style: TextStyle(
                          color: _dashboardRange == range.$1
                              ? _darkGreen
                              : _muted,
                          fontSize: 11,
                          fontWeight: _dashboardRange == range.$1
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (kpis.isNotEmpty) const SizedBox(height: 9),
        if (kpis.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in kpis.asMap().entries)
                  if (entry.value is Map)
                    SizedBox(
                      width: (constraints.maxWidth - 8) / 2,
                      child: _StatCard(
                        value: '${(entry.value as Map)['value'] ?? '–'}',
                        label: '${(entry.value as Map)['label'] ?? ''}',
                        icon: _kpiIcon(
                          '${(entry.value as Map)['label'] ?? ''}',
                        ),
                        highlighted: entry.key == 0,
                        minHeight: 130,
                      ),
                    ),
              ],
            ),
          ),
        if (bars.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${data['chart_title'] ?? 'Limbah terkumpul'}',
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if ('${chart['subtitle'] ?? ''}'.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${chart['subtitle']}',
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  height: 283,
                  child: Column(
                    children: [
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              width: 26,
                              child: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  for (final raw in ticks.reversed)
                                    if (raw is Map)
                                      Text(
                                        '${raw['value'] ?? ''}',
                                        style: const TextStyle(
                                          color: _muted,
                                          fontSize: 10,
                                        ),
                                      ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Stack(
                                children: [
                                  for (final raw in ticks)
                                    if (raw is Map)
                                      Align(
                                        alignment: Alignment(
                                          0,
                                          1 -
                                              2 *
                                                  ((raw['bottom'] as num? ?? 0)
                                                          .toDouble() /
                                                      100),
                                        ),
                                        child: Container(
                                          height: 1,
                                          color: const Color(0xFFE8EEE6),
                                        ),
                                      ),
                                  Positioned.fill(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (final raw in bars)
                                          if (raw is Map)
                                            Expanded(
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 1,
                                                    ),
                                                child: Align(
                                                  alignment:
                                                      Alignment.bottomCenter,
                                                  child: FractionallySizedBox(
                                                    heightFactor:
                                                        ((raw['height'] as num? ??
                                                                        0)
                                                                    .toDouble() /
                                                                100)
                                                            .clamp(0.0, 1.0),
                                                    widthFactor: 0.6,
                                                    alignment:
                                                        Alignment.bottomCenter,
                                                    child: DecoratedBox(
                                                      decoration: BoxDecoration(
                                                        color:
                                                            raw['is_last'] ==
                                                                true
                                                            ? _darkGreen
                                                            : _accent,
                                                        borderRadius:
                                                            const BorderRadius.vertical(
                                                              top:
                                                                  Radius.circular(
                                                                    5,
                                                                  ),
                                                            ),
                                                      ),
                                                      child:
                                                          const SizedBox.expand(),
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
                        ),
                      ),
                      SizedBox(
                        height: 22,
                        child: Row(
                          children: [
                            const SizedBox(width: 26),
                            Expanded(
                              child: Row(
                                children: [
                                  for (final raw in bars)
                                    if (raw is Map)
                                      Expanded(
                                        // Label tanggal lebih lebar dari
                                        // batangnya dan boleh melewatinya.
                                        child: OverflowBox(
                                          minWidth: 0,
                                          maxWidth: 80,
                                          child: Text(
                                            '${raw['label'] ?? ''}',
                                            maxLines: 1,
                                            softWrap: false,
                                            style: const TextStyle(
                                              color: _muted,
                                              fontSize: 9,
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
                  ),
                ),
              ],
            ),
          ),
        ],
        if (composition.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text(
            'Sumber mitra',
            style: TextStyle(
              color: _ink,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          for (final raw in composition)
            if (raw is Map)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${raw['label']}',
                        style: const TextStyle(color: _muted, fontSize: 11),
                      ),
                    ),
                    Text(
                      '${raw['percent']}%',
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ],
    );
  }

  // Sapaan dan badge status dashboard mengikuti informasi di web.
  Widget _heading(UserProfile? user, CourierPlan? plan) {
    final name = user?.user.displayName ?? 'Kurir';
    // Jam perangkat saat data diterima; jam server bisa berbeda beberapa menit.
    final updated = _dashboardLoadedAt?.toUtc().add(const Duration(hours: 7));
    final liveLabel = updated == null
        ? 'Live'
        : 'Live · ${dateLabel(updated)}, '
              '${'${updated.hour}'.padLeft(2, '0')}.'
              '${'${updated.minute}'.padLeft(2, '0')} WIB';
    final vehicle = _vehicleDisplayName(plan?.vehicleType ?? '');
    final plate = plan?.plateNumber.trim() ?? '';
    final vehicleLabel = [
      if (vehicle.isNotEmpty) vehicle,
      if (plate.isNotEmpty) plate,
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.mode == CourierPageMode.route
                        ? 'Rute Hari Ini'
                        : 'Halo, $name',
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 20,
                    ),
                  ),
                  if (widget.mode != CourierPageMode.route) ...[
                    const SizedBox(height: 3),
                    const Text(
                      'Kurir GreenLoop',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (widget.mode != CourierPageMode.route) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              _statusBadge(
                label: liveLabel,
                background: const Color(0xFFD7F1E4),
                foreground: _darkGreen,
                dotColor: _darkGreen,
              ),
              _statusBadge(
                label: plan?.isOnDuty == true
                    ? 'Sedang Bertugas'
                    : 'Tidak Bertugas',
                background: plan?.isOnDuty == true ? _accent : Colors.white,
                foreground: plan?.isOnDuty == true ? _darkGreen : _muted,
                borderColor: plan?.isOnDuty == true ? null : _line,
              ),
              if (vehicleLabel.isNotEmpty)
                _statusBadge(
                  label: vehicleLabel,
                  background: const Color(0xFFD7F1E4),
                  foreground: _darkGreen,
                ),
            ],
          ),
        ],
      ],
    );
  }

  // Ubah kode armada API menjadi label yang sama dengan profil web.
  String _vehicleDisplayName(String value) {
    switch (value.trim().toLowerCase()) {
      case 'pickup_bak':
        return 'Pickup Bak';
      case 'motor_box':
        return 'Motor Box';
      default:
        return value.trim();
    }
  }

  // Badge status dipakai untuk menunjukkan kondisi tugas secara ringkas.
  Widget _statusBadge({
    required String label,
    required Color background,
    required Color foreground,
    Color? dotColor,
    Color? borderColor,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: BoxDecoration(
      color: background,
      border: borderColor == null ? null : Border.all(color: borderColor),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dotColor != null) ...[
          Icon(Icons.circle, size: 6, color: dotColor),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: TextStyle(
            color: foreground,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  // Nama ikon mengikuti kode cuaca yang dikirim server.
  IconData _weatherIcon(CourierWeather weather) => switch (weather.icon) {
    'sun' => Icons.wb_sunny_rounded,
    'cloud-sun' => Icons.wb_cloudy_outlined,
    'cloud-fog' => Icons.foggy,
    'cloud-lightning' => Icons.thunderstorm_rounded,
    _ => weather.isRaining ? Icons.cloudy_snowing : Icons.cloud_rounded,
  };

  // Kartu cuaca memakai ikon dan label yang sudah dipetakan model.
  Widget _weatherCard(CourierWeather weather) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _line),
    ),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: weather.icon == 'sun'
                ? const Color(0xFFFFF2D8)
                : const Color(0xFFE6F0F7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            _weatherIcon(weather),
            color: weather.icon == 'sun'
                ? const Color(0xFFE89A1C)
                : const Color(0xFF4F7FA8),
            size: 21,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${weather.location ?? 'Depok'} · ${weather.temperature}° ${weather.description}',
                style: const TextStyle(
                  color: _ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                weather.isRaining
                    ? 'Cuaca hujan · via Open-Meteo'
                    : 'Cuaca terkini · via Open-Meteo',
                style: const TextStyle(color: _muted, fontSize: 10),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: weather.isRaining ? const Color(0xFFFFF0E6) : _page,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            weather.isRaining ? 'Waspada' : 'Aman',
            style: TextStyle(
              color: weather.isRaining ? const Color(0xFFB76617) : _green,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );

  // Toggle ini mengubah status bertugas melalui aksi server.
  Widget _dutyCard(CourierPlan plan) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 11, 12),
    decoration: BoxDecoration(
      color: _darkGreen,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _green,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                plan.isOnDuty
                    ? Icons.power_settings_new_rounded
                    : Icons.power_off_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Status bertugas',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                  Text(
                    plan.isOnDuty ? 'Sedang Bertugas' : 'Tidak Bertugas',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            Transform.scale(
              scale: 0.82,
              alignment: Alignment.centerRight,
              child: Switch(
                value: plan.isOnDuty,
                onChanged: _saving || !plan.isApproved ? null : _changeDuty,
                activeTrackColor: _accent,
              ),
            ),
          ],
        ),
      ],
    ),
  );

  // Ringkasan jumlah pickup, penyelesaian, estimasi, dan berat aktual.
  Widget _stats(int count, int done, double estimate, double weighed) => Row(
    children: [
      Expanded(
        child: _StatCard(value: '$count', label: 'Tugas hari ini'),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _StatCard(value: '$done', label: 'Selesai'),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _StatCard(
          value: '${_kg(weighed > 0 ? weighed : estimate)} kg',
          label: weighed > 0 ? 'Berat aktual' : 'Estimasi tugas',
        ),
      ),
    ],
  );

  Widget _sectionTitle(
    String title, {
    String? subtitle,
    VoidCallback? onOpenRoute,
  }) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            color: _ink,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      if (onOpenRoute != null)
        TextButton(
          onPressed: onOpenRoute,
          style: TextButton.styleFrom(
            minimumSize: Size.zero,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('Lihat rute', style: TextStyle(fontSize: 11)),
        )
      else if (subtitle != null)
        Text(subtitle, style: const TextStyle(color: _muted, fontSize: 11)),
    ],
  );

  // Tampilkan hasil pickup selesai termasuk berat aktual yang tercatat.
  Widget _completedCard(CourierStop stop) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: _line),
    ),
    child: Row(
      children: [
        const Icon(Icons.check_circle_rounded, color: _green),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                stop.name,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                stop.code,
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ),
        ),
        Text(
          '${_kg(stop.actualKg ?? 0)} kg',
          style: const TextStyle(
            color: _green,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );

  // Keadaan kosong saat belum ada tugas untuk ditampilkan.
  Widget _emptyCard(String title, String subtitle) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: _line),
    ),
    child: Column(
      children: [
        const Icon(Icons.route_outlined, color: _green, size: 27),
        const SizedBox(height: 8),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _ink,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, fontSize: 11, height: 1.45),
        ),
      ],
    ),
  );

  // Keadaan gagal memuat disertai pesan yang bisa dipahami pengguna.
  Widget _errorCard(String message) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFEAE8),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Row(
      children: [
        const Icon(Icons.error_outline_rounded, color: _danger, size: 19),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: _danger, fontSize: 12),
          ),
        ),
        TextButton(onPressed: _load, child: const Text('Ulangi')),
      ],
    ),
  );
}
