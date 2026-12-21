part of 'courier_secondary_pages.dart';

class CourierRecapPage extends StatefulWidget {
  const CourierRecapPage({required this.service, super.key});
  final CourierService service;
  @override
  State<CourierRecapPage> createState() => _CourierRecapPageState();
}

// Mengelola rekap berat, pencarian, rentang tanggal, dan halaman data.
class _CourierRecapPageState extends State<CourierRecapPage> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;
  String _period = 'month';
  String _query = '';
  String _start = '';
  String _end = '';
  final TextEditingController _searchController = TextEditingController();
  int _page = 1;
  int _requestGeneration = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Ambil rekap sesuai filter yang sedang dipilih.
  Future<void> _load() async {
    final requestGeneration = ++_requestGeneration;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.service.fetchRecap(
        period: _period,
        query: _query,
        page: _page,
        start: _start,
        end: _end,
      );
      if (mounted && requestGeneration == _requestGeneration) {
        setState(() {
          _data = data;
          _loading = false;
          _error = null;
        });
      }
    } on ApiException catch (error) {
      final message = await widget.service.userFacingError(error);
      if (mounted && requestGeneration == _requestGeneration) {
        setState(() {
          _loading = false;
          _error = message;
        });
        _show(message);
      }
    } catch (_) {
      if (mounted && requestGeneration == _requestGeneration) {
        const message =
            'Rekap timbangan gagal dimuat. Periksa koneksi lalu coba lagi.';
        setState(() {
          _loading = false;
          _error = message;
        });
        _show(message);
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Pilih tanggal awal/akhir dan aktifkan rentang kustom.
  Future<void> _pickDate({required bool start}) async {
    final now = DateTime.now();
    final current = DateTime.tryParse(start ? _start : _end) ?? now;
    final selected = await showDatePicker(
      context: context,
      initialDate: current.isAfter(now) ? now : current,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (selected == null) return;
    final value = selected.toIso8601String().substring(0, 10);
    setState(() {
      _period = 'custom';
      if (start) {
        _start = value;
      } else {
        _end = value;
      }
      _page = 1;
    });
    _load();
  }

  void _show(String value) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));

  @override
  Widget build(BuildContext context) {
    final summary = _data?['summary'] as Map? ?? const {};
    final items = _data?['items'] as List? ?? const [];
    final pagination = _data?['pagination'] as Map? ?? const {};
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text(
                'Rekap Timbangan',
                style: TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 21,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Catatan berat tiap penjemputan',
                style: TextStyle(color: _muted, fontSize: 13),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: GreenLoopColors.forest,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _darkMetric(
                        '${summary['total_kg'] ?? 0} kg',
                        _periodLabel,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _darkMetric('${summary['count'] ?? 0}', 'Pikap'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _darkMetric(
                        '${summary['points'] ?? 0}',
                        'Poin mitra',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children:
                      [
                            ('today', 'Hari ini'),
                            ('week', 'Minggu ini'),
                            ('month', 'Bulan ini'),
                            ('all', 'Semua'),
                            ('custom', 'Pilih tanggal'),
                          ]
                          .map(
                            (entry) => Padding(
                              padding: const EdgeInsets.only(right: 7),
                              child: ChoiceChip(
                                label: Text(entry.$2),
                                selected: _period == entry.$1,
                                selectedColor: const Color(0xFF0F3D2A),
                                backgroundColor: Colors.white,
                                showCheckmark: false,
                                side: const BorderSide(
                                  color: Color(0xFFC0CCBB),
                                ),
                                shape: const StadiumBorder(),
                                visualDensity: VisualDensity.compact,
                                labelStyle: TextStyle(
                                  color: _period == entry.$1
                                      ? Colors.white
                                      : _ink,
                                  fontSize: 12,
                                ),
                                onSelected: (_) {
                                  setState(() {
                                    _period = entry.$1;
                                    _page = 1;
                                  });
                                  if (entry.$1 == 'custom') {
                                    _pickDate(start: true);
                                  } else {
                                    _load();
                                  }
                                },
                              ),
                            ),
                          )
                          .toList(),
                ),
              ),
              if (_period == 'custom') ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _dateRangeButton(
                        label: _start.isEmpty
                            ? 'Dari tanggal'
                            : _displayDate(_start),
                        onPressed: () => _pickDate(start: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _dateRangeButton(
                        label: _end.isEmpty
                            ? 'Sampai tanggal'
                            : _displayDate(_end),
                        onPressed: () => _pickDate(start: false),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  labelText: 'Cari nama mitra',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.search),
                    onPressed: () {
                      _query = _searchController.text.trim();
                      _page = 1;
                      _load();
                    },
                  ),
                ),
                onSubmitted: (v) {
                  _query = v;
                  _page = 1;
                  _load();
                },
              ),
              const SizedBox(height: 12),
              const SizedBox(height: 12),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(25),
                    child: CircularProgressIndicator(color: _green),
                  ),
                )
              else if (_error != null)
                _CourierErrorRetryCard(message: _error!, onRetry: _load)
              else ...[
                for (final raw in items)
                  if (raw is Map) _logCard(Map<String, dynamic>.from(raw)),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(22),
                    child: Text(
                      'Belum ada catatan pada periode ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _muted),
                    ),
                  ),
                if ((pagination['pages'] as int? ?? 1) > 1)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        onPressed: _page > 1
                            ? () {
                                _page--;
                                _load();
                              }
                            : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text('Halaman $_page / ${pagination['pages']}'),
                      IconButton(
                        onPressed: _page < (pagination['pages'] as int)
                            ? () {
                                _page++;
                                _load();
                              }
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _darkMetric(String value, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Text(
        value,
        maxLines: 1,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 14,
        ),
      ),
      Text(
        label,
        maxLines: 2,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: _bg, fontSize: 10, height: 1.2),
      ),
    ],
  );

  // Label tanggal pada kartu ringkasan mengikuti filter periode aktif.
  String get _periodLabel {
    final today = DateTime.now();
    const monthNames = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    String format(DateTime date) =>
        '${date.day} ${monthNames[date.month - 1]} ${date.year}';
    final responseFilters = _data?['filters'];
    if (responseFilters is Map && responseFilters['period'] == _period) {
      final label = _data?['period_label']?.toString().trim();
      if (label != null && label.isNotEmpty) return label;
    }
    switch (_period) {
      case 'today':
        return format(DateTime(today.year, today.month, today.day));
      case 'week':
        final start = DateTime(
          today.year,
          today.month,
          today.day,
        ).subtract(Duration(days: today.weekday - DateTime.monday));
        return '${format(start)} – ${format(start.add(const Duration(days: 6)))}';
      case 'month':
        final start = DateTime(today.year, today.month, 1);
        final end = DateTime(today.year, today.month + 1, 0);
        return '${format(start)} – ${format(end)}';
      case 'all':
        return 'Semua periode';
      case 'custom':
        final start = DateTime.tryParse(_start);
        final end = DateTime.tryParse(_end);
        if (start != null && end != null) {
          return '${format(start)} – ${format(end)}';
        }
        if (start != null) return 'Mulai ${format(start)}';
        if (end != null) return 'Sampai ${format(end)}';
        return 'Pilih tanggal';
      default:
        return 'Periode ini';
    }
  }

  // Tombol ini menampilkan dan membuka pemilih tanggal kustom.
  Widget _dateRangeButton({
    required String label,
    required VoidCallback onPressed,
  }) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: const Icon(Icons.calendar_month_outlined, size: 16),
    label: Text(
      label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        inherit: false,
        fontFamily: GreenLoopTypography.fontFamily,
        fontSize: 11,
        height: 1,
        fontWeight: FontWeight.w500,
        color: _green,
      ),
    ),
    style: OutlinedButton.styleFrom(
      foregroundColor: _green,
      minimumSize: const Size(0, 42),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: const TextStyle(
        fontFamily: GreenLoopTypography.fontFamily,
        fontSize: 11,
        height: 1,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  // Tanggal ISO ditampilkan dengan format lokal yang lebih mudah dibaca.
  String _displayDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    return '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';
  }

  // Satu kartu riwayat berat dari hasil rekap API.
  Widget _logCard(Map<String, dynamic> item) {
    final status = '${item['status'] ?? ''}';
    final actual = item['actual_kg'];
    final date = _displayDate('${item['date'] ?? ''}');
    final slot = '${item['slot'] ?? ''}';
    final weight = actual == null || '$actual'.isEmpty
        ? '${item['est_kg']} kg estimasi'
        : '$actual kg aktual';
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFC0CCBB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on_rounded, color: _green, size: 19),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item['partner'] ?? 'Mitra'}',
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    if ('${item['area'] ?? ''}'.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        '${item['area']}',
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          color: _muted,
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          date,
                          style: const TextStyle(color: _muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _historyStatus(status),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: Color(0xFFC0CCBB)),
          ),
          Wrap(
            spacing: 12,
            runSpacing: 7,
            children: [
              _historyDetail(
                Icons.confirmation_number_outlined,
                '${item['code']}',
              ),
              if (slot.isNotEmpty)
                _historyDetail(Icons.access_time_rounded, slot),
              _historyDetail(Icons.scale_outlined, weight),
              if ('${item['vehicle'] ?? ''}'.isNotEmpty)
                _historyDetail(
                  Icons.local_shipping_outlined,
                  '${item['vehicle']}',
                ),
            ],
          ),
          if ('${item['note'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 9),
            Text(
              'Catatan mitra: ${item['note']}',
              style: const TextStyle(color: _muted, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _historyDetail(IconData icon, String value) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: _muted, size: 15),
      const SizedBox(width: 4),
      Text(
        value,
        style: const TextStyle(
          color: _ink,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );

  // Badge konsisten untuk status pickup pada kartu rekap.
  Widget _historyStatus(String status) {
    final (label, foreground, background) = switch (status) {
      'scheduled' => (
        'Dijadwalkan',
        const Color(0xFF2F6FDB),
        const Color(0xFFE8F0FE),
      ),
      'ongoing' => ('Dalam perjalanan', _green, _bg),
      'done' => ('Selesai', _green, _bg),
      'cancelled' => ('Dibatalkan', _danger, const Color(0xFFFDE8E8)),
      _ => ('Semua', _muted, _bg),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w700,
          fontSize: 10,
        ),
      ),
    );
  }
}
