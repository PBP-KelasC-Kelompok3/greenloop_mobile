import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../data/live_impact_service.dart';

class LiveImpactDashboard extends StatefulWidget {
  const LiveImpactDashboard({
    this.service,
    this.initialData,
    super.key,
  });

  final LiveImpactService? service;
  final LiveImpactData? initialData;

  @override
  State<LiveImpactDashboard> createState() => LiveImpactDashboardState();
}

class LiveImpactDashboardState extends State<LiveImpactDashboard> {
  late final LiveImpactService _service;
  LiveImpactData? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? LiveImpactService();
    if (widget.initialData != null) {
      _data = widget.initialData;
      _loading = false;
    } else {
      load();
    }
  }

  Future<void> load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _service.fetch();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Data Live Impact gagal dimuat. Periksa koneksi ke server.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _data == null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: GreenLoopColors.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Column(
          children: [
            CircularProgressIndicator(color: GreenLoopColors.forest2),
            SizedBox(height: 12),
            Text(
              'Memuat Live Impact Dashboard...',
              style: TextStyle(color: GreenLoopColors.muted, fontSize: 12),
            ),
          ],
        ),
      );
    }

    if (_error != null && _data == null) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFF3B8B6)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.error_outline_rounded, color: GreenLoopColors.red),
                SizedBox(width: 8),
                Text(
                  'Live Impact',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(
                color: GreenLoopColors.textInk,
                fontSize: 12,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: load,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      );
    }

    final data = _data!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: GreenLoopColors.border),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.insights_outlined,
                    color: GreenLoopColors.forest2,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Live Impact',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Dampak nyata, diperbarui setiap penjemputan',
                          style: TextStyle(
                            color: GreenLoopColors.muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Muat ulang Live Impact',
                    onPressed: _loading ? null : load,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      size: 19,
                      color: GreenLoopColors.forest2,
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: GreenLoopColors.red,
                    fontSize: 11,
                  ),
                ),
              ],
              if (data.isEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: GreenLoopColors.mint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Belum ada data penjemputan selesai. Statistik dampak akan bertambah otomatis setelah penjemputan pertama selesai.',
                    style: TextStyle(
                      color: GreenLoopColors.darkGreen,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _ImpactStatCard(
                      label: 'Limbah terkumpul',
                      value: '${formatImpactNumber(data.totalWasteKg)} kg',
                      dark: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ImpactStatCard(
                      label: 'CO₂e dicegah',
                      value:
                          '${formatImpactNumber(data.carbonReductionKg)} kg CO₂e',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ImpactMetricTile(
                      label: 'Mitra aktif',
                      value: '${data.partnerCount}',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ImpactMetricTile(
                      label: 'Pikap selesai',
                      value: '${data.completedPickups}',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ImpactMetricTile(
                      label: 'Tarif poin',
                      value: '+${data.pointsPerKg} / kg',
                    ),
                  ),
                ],
              ),
              if (data.monthly.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text(
                  'Limbah organik terkumpul per bulan (kg)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: GreenLoopColors.textInk,
                  ),
                ),
                const SizedBox(height: 10),
                _MonthlyBars(months: data.monthly),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ImpactStatCard extends StatelessWidget {
  const _ImpactStatCard({
    required this.label,
    required this.value,
    this.dark = false,
  });

  final String label;
  final String value;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: dark ? GreenLoopColors.deepForest : GreenLoopColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: dark ? null : Border.all(color: GreenLoopColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: dark ? const Color(0xFFD8E6DA) : GreenLoopColors.muted,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: dark ? GreenLoopColors.lime : GreenLoopColors.forest,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImpactMetricTile extends StatelessWidget {
  const _ImpactMetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: GreenLoopColors.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: GreenLoopColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: GreenLoopColors.textInk,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: GreenLoopColors.muted),
          ),
        ],
      ),
    );
  }
}

class _MonthlyBars extends StatelessWidget {
  const _MonthlyBars({required this.months});

  final List<LiveImpactMonth> months;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 116,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < months.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    formatImpactNumber(months[i].kg),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: GreenLoopColors.textInk,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 6 + (64 * (months[i].percent.clamp(0, 100) / 100)),
                    decoration: BoxDecoration(
                      color: i == months.length - 1
                          ? GreenLoopColors.forest2
                          : GreenLoopColors.green100,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    months[i].label,
                    style: const TextStyle(
                      fontSize: 10,
                      color: GreenLoopColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
