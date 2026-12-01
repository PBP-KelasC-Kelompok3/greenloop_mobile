part of 'courier_page.dart';

extension _CourierDashboardSections on _CourierDashboardPageState {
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

  Widget _analyticsSection(Map<String, dynamic> data) {
    final kpis = data['kpis'] as List? ?? const [];
    final chart = data['chart'] as Map? ?? const {};
    final bars = chart['bars'] as List? ?? const [];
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
                ('7', '7 Hari'),
                ('30', '30 Hari'),
                ('365', '12 Bulan'),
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in kpis.asMap().entries)
                if (entry.value is Map)
                  SizedBox(
                    width: (MediaQuery.sizeOf(context).width - 44) / 2,
                    child: _StatCard(
                      value: '${(entry.value as Map)['value'] ?? '–'}',
                      label: '${(entry.value as Map)['label'] ?? ''}',
                      icon: _kpiIcon('${(entry.value as Map)['label'] ?? ''}'),
                      highlighted: entry.key == 0,
                      minHeight: 130,
                    ),
                  ),
            ],
          ),
        if (bars.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            '${data['chart_title'] ?? 'Limbah terkumpul'}',
            style: const TextStyle(
              color: _ink,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 142,
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _line),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final raw in bars)
                  if (raw is Map)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: Container(
                                  height:
                                      (raw['height'] as num? ?? 0).toDouble() *
                                      .85,
                                  decoration: BoxDecoration(
                                    color: _accent,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                            if ('${raw['label'] ?? ''}'.isNotEmpty)
                              Text(
                                '${raw['label']}',
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: const TextStyle(
                                  fontSize: 7,
                                  color: _muted,
                                ),
                              ),
                          ],
                        ),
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

  Widget _heading(UserProfile? user, CourierPlan? plan) {
    final name = user?.user.displayName ?? 'Kurir';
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
                        : 'Halo, $name 👋',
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
                label: 'Live',
                background: const Color(0xFFD7F1E4),
                foreground: _darkGreen,
                dotColor: _darkGreen,
              ),
              _statusBadge(
                label: plan?.isOnDuty == true
                    ? 'Sedang Bertugas'
                    : 'Tidak Aktif',
                background: _accent,
                foreground: _darkGreen,
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _statusBadge({
    required String label,
    required Color background,
    required Color foreground,
    Color? dotColor,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: BoxDecoration(
      color: background,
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

  Widget _approvalNotice() => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF4DE),
      borderRadius: BorderRadius.circular(14),
    ),
    child: const Row(
      children: [
        Icon(Icons.hourglass_top_rounded, color: Color(0xFFAA6B00), size: 19),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'Akun Kurir menunggu persetujuan admin. Pickup belum dapat dimulai.',
            style: TextStyle(
              color: Color(0xFF77520C),
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );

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
            color: const Color(0xFFFFF2D8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            weather.isRaining ? Icons.cloudy_snowing : Icons.wb_sunny_rounded,
            color: const Color(0xFFE89A1C),
            size: 21,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Depok · ${weather.temperature}° ${weather.description}',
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
        if (!plan.isApproved)
          const Padding(
            padding: EdgeInsets.only(top: 7),
            child: Text(
              'Status bertugas dapat diaktifkan setelah akun disetujui admin.',
              style: TextStyle(color: Colors.white, fontSize: 11, height: 1.45),
            ),
          ),
      ],
    ),
  );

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
