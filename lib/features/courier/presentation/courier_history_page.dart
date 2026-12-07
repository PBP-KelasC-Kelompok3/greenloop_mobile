part of 'courier_secondary_pages.dart';

class CourierHistoryPage extends StatefulWidget {
  const CourierHistoryPage({
    required this.service,
    super.key,
  });
  final CourierService service;
  @override
  State<CourierHistoryPage> createState() => _CourierHistoryPageState();
}

class _CourierHistoryPageState extends State<CourierHistoryPage> {
  Map<String, dynamic>? _data;
  String _filter = 'all';
  final _date = TextEditingController();
  Timer? _dateSearchDebounce;
  bool _loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final dateInput = _date.text.trim();
    final apiDate = _apiDate(dateInput);
    if (dateInput.isNotEmpty && apiDate == null) {
      _message('Gunakan format tanggal dd-mm-yyyy yang valid.');
      return;
    }
    setState(() => _loading = true);
    try {
      final data = await widget.service.fetchHistory(
        filter: _filter,
        date: apiDate ?? '',
      );
      if (mounted) {
        setState(() {
          _data = data;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _message(e.toString());
        });
      }
    }
  }

  String? _apiDate(String input) {
    if (input.isEmpty) return '';
    final match = RegExp(r'^(\d{2})-(\d{2})-(\d{4})$').firstMatch(input);
    if (match == null) return null;
    final day = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final year = int.parse(match.group(3)!);
    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
  }

  void _onDateChanged(String value) {
    _dateSearchDebounce?.cancel();
    _dateSearchDebounce = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      if (value.trim().isEmpty || _apiDate(value.trim()) != null) _load();
    });
  }

  @override
  void dispose() {
    _dateSearchDebounce?.cancel();
    _date.dispose();
    super.dispose();
  }

  void _message(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _exportCsv() async {
    final rows = _data?['items'] as List? ?? const [];
    if (rows.isEmpty) {
      _message('Tidak ada baris riwayat untuk diunduh.');
      return;
    }
    String cell(Object? value) => '"${'${value ?? ''}'.replaceAll('"', '""')}"';
    final csvRows = <List<Object?>>[
      [
        'Kode',
        'Tanggal',
        'Slot',
        'Mitra',
        'Area',
        'Estimasi (kg)',
        'Aktual (kg)',
        'Armada',
        'Status',
        'Catatan',
      ],
      for (final raw in rows)
        if (raw is Map)
          [
            raw['code'],
            raw['date'],
            raw['slot'],
            raw['partner'],
            raw['area'],
            raw['est_kg'],
            raw['actual_kg'],
            raw['vehicle'],
            _status('${raw['status']}'),
            raw['note'],
          ],
    ];
    final contents = csvRows.map((row) => row.map(cell).join(',')).join('\r\n');
    try {
      await FileSaver.instance.saveFile(
        name: 'riwayat-pikap',
        bytes: Uint8List.fromList(utf8.encode('\uFEFF$contents')),
        fileExtension: 'csv',
        mimeType: MimeType.csv,
      );
      if (mounted) _message('CSV riwayat pikap berhasil disiapkan.');
    } catch (error) {
      if (mounted) _message('CSV gagal disimpan: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _data?['items'] as List? ?? const [];
    final counts = _data?['counts'] as Map? ?? const {};
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 42,
                    height: 42,
                    child: Material(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                        side: const BorderSide(color: Color(0xFFC0CCBB)),
                      ),
                      child: InkWell(
                        onTap: () => Navigator.of(context).maybePop(),
                        borderRadius: BorderRadius.circular(15),
                        child: const Icon(
                          Icons.arrow_back_rounded,
                          color: _green,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Riwayat Pikap',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${counts.values.fold<int>(0, (sum, n) => sum + (n as int))} penjemputan ditangani',
                          style: const TextStyle(color: _muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 42,
                    height: 42,
                    child: Material(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                        side: const BorderSide(color: Color(0xFFC0CCBB)),
                      ),
                      child: InkWell(
                        onTap: _loading ? null : _exportCsv,
                        borderRadius: BorderRadius.circular(15),
                        child: const Icon(
                          Icons.file_download_outlined,
                          color: _green,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children:
                      [
                            ('all', 'Semua'),
                            ('scheduled', 'Dijadwalkan'),
                            ('ongoing', 'Berjalan'),
                            ('done', 'Selesai'),
                            ('cancelled', 'Dibatalkan'),
                          ]
                          .map(
                            (entry) => Padding(
                              padding: const EdgeInsets.only(right: 7),
                              child: ChoiceChip(
                                label: Text(
                                  entry.$1 == 'all'
                                      ? '${entry.$2} ${counts.values.fold<int>(0, (sum, n) => sum + (n as int))}'
                                      : '${entry.$2} ${counts[entry.$1] ?? 0}',
                                ),
                                selected: _filter == entry.$1,
                                selectedColor: const Color(0xFF0F3D2A),
                                backgroundColor: Colors.white,
                                showCheckmark: false,
                                side: const BorderSide(
                                  color: Color(0xFFC0CCBB),
                                ),
                                shape: const StadiumBorder(),
                                visualDensity: VisualDensity.compact,
                                labelStyle: TextStyle(
                                  color: _filter == entry.$1
                                      ? Colors.white
                                      : _ink,
                                  fontSize: 11,
                                ),
                                onSelected: (_) {
                                  setState(() => _filter = entry.$1);
                                  _load();
                                },
                              ),
                            ),
                          )
                          .toList(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _date,
                keyboardType: TextInputType.datetime,
                maxLength: 10,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9-]')),
                ],
                decoration: InputDecoration(
                  labelText: 'Tanggal (dd-mm-yyyy)',
                  counterText: '',
                  suffixIcon: IconButton(
                    onPressed: _load,
                    icon: const Icon(Icons.search),
                  ),
                ),
                onChanged: _onDateChanged,
                onSubmitted: (_) => _load(),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Center(child: CircularProgressIndicator(color: _green)),
              for (final row in items)
                if (row is Map) _historyCard(Map<String, dynamic>.from(row)),
              if (!_loading && items.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Tidak ada riwayat untuk filter ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _historyCard(Map<String, dynamic> row) {
    final status = _status(row['status']?.toString() ?? '');
    final date = _historyDate(row['date'] ?? row['date_display']);
    final weight = row['actual_kg'] == null || '${row['actual_kg']}'.isEmpty
        ? '${row['est_kg'] ?? '—'} kg estimasi'
        : '${row['actual_kg']} kg aktual';
    final address = '${row['area'] ?? ''}';
    final note = '${row['note'] ?? ''}';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFC0CCBB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on_rounded, color: _green, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${row['partner'] ?? 'Mitra'}',
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    if (address.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        address,
                        style: const TextStyle(color: _muted, fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: _bg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: const TextStyle(
                    color: _green,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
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
              _historyMeta(
                Icons.confirmation_number_outlined,
                '${row['code'] ?? '—'}',
              ),
              _historyMeta(
                Icons.schedule_rounded,
                '${row['slot'] ?? '—'} · $date',
              ),
              _historyMeta(Icons.scale_outlined, weight),
              _historyMeta(
                Icons.local_shipping_outlined,
                '${row['vehicle'] ?? '—'}',
              ),
            ],
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 9),
            Text(note, style: const TextStyle(color: _muted, fontSize: 11)),
          ],
        ],
      ),
    );
  }

  Widget _historyMeta(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: _muted, size: 14),
      const SizedBox(width: 4),
      Text(
        text,
        style: const TextStyle(
          color: _ink,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );

  String _historyDate(Object? raw) {
    final parsed = DateTime.tryParse('$raw');
    if (parsed == null) return '${raw ?? '—'}';
    final day = parsed.day.toString().padLeft(2, '0');
    final month = parsed.month.toString().padLeft(2, '0');
    return '$day-$month-${parsed.year}';
  }

  String _status(String status) => switch (status) {
    'scheduled' => 'Dijadwalkan',
    'ongoing' => 'Dalam perjalanan',
    'done' => 'Selesai',
    'cancelled' => 'Dibatalkan',
    _ => 'Semua',
  };
}
