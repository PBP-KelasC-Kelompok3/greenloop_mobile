part of 'courier_secondary_pages.dart';

class CourierHistoryPage extends StatefulWidget {
  const CourierHistoryPage({required this.service, super.key});
  final CourierService service;
  @override
  State<CourierHistoryPage> createState() => _CourierHistoryPageState();
}

// Mengelola filter status, unduhan CSV, dan pagination riwayat pickup.
class _CourierHistoryPageState extends State<CourierHistoryPage> {
  Map<String, dynamic>? _data;
  String _filter = 'all';
  final _tableScrollController = ScrollController(keepScrollOffset: false);
  static const _pageSize = 10;
  int _currentPage = 1;
  bool _loading = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  // Muat ulang riwayat saat filter berubah dan reset ke halaman pertama.
  Future<void> _load() async {
    if (_tableScrollController.hasClients) {
      _tableScrollController.jumpTo(0);
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.service.fetchHistory(filter: _filter);
      if (mounted) {
        setState(() {
          _data = data;
          _currentPage = 1;
          _loading = false;
          _error = null;
        });
      }
    } on ApiException catch (error) {
      final message = await widget.service.userFacingError(error);
      if (mounted) {
        setState(() {
          _loading = false;
          _error = message;
        });
        _message(message);
      }
    } catch (_) {
      if (mounted) {
        const message =
            'Riwayat penjemputan gagal dimuat. Periksa koneksi lalu coba lagi.';
        setState(() {
          _loading = false;
          _error = message;
        });
        _message(message);
      }
    }
  }

  @override
  void dispose() {
    _tableScrollController.dispose();
    super.dispose();
  }

  void _message(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // Ekspor seluruh baris hasil filter ke berkas CSV.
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
    final pageCount = items.isEmpty
        ? 1
        : (items.length + _pageSize - 1) ~/ _pageSize;
    final pageStart = (_currentPage - 1) * _pageSize;
    final pageItems = items.skip(pageStart).take(_pageSize).toList();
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Riwayat Penjemputan',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _data == null
                              ? 'Penjemputan yang kamu tangani'
                              : '${items.length} penjemputan ditangani',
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
                                label: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      entry.$2,
                                      style: TextStyle(
                                        color: _filter == entry.$1
                                            ? Colors.white
                                            : _ink,
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _filter == entry.$1
                                            ? const Color(0xFF39BD83)
                                            : const Color(0xFFF1F4EF),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        _data == null
                                            ? '–'
                                            : entry.$1 == 'all'
                                            ? '${counts.values.fold<int>(0, (sum, n) => sum + (n as int))}'
                                            : '${counts[entry.$1] ?? 0}',
                                        style: const TextStyle(
                                          color: _ink,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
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
              const SizedBox(height: 12),
              if (_loading)
                const Center(child: CircularProgressIndicator(color: _green))
              else if (_error != null)
                _CourierErrorRetryCard(message: _error!, onRetry: _load)
              else ...[
                if (items.isNotEmpty)
                  _historyTable(
                    pageItems,
                    total: items.length,
                    start: pageStart + 1,
                    end: pageStart + pageItems.length,
                    pageCount: pageCount,
                  ),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Tidak ada riwayat untuk filter ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _muted),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // Tabel lebar tetap dapat digeser horizontal pada layar sempit.
  Widget _historyTable(
    List<dynamic> items, {
    required int total,
    required int start,
    required int end,
    required int pageCount,
  }) {
    const widths = [92.0, 170.0, 205.0, 230.0, 105.0, 120.0, 125.0, 155.0];
    Widget heading(String text, int index) => SizedBox(
      width: widths[index],
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: _muted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    DataCell cell(String value, int index, {bool strong = false}) => DataCell(
      SizedBox(
        width: widths[index],
        child: Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: _ink,
            fontSize: 11,
            fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
    );

    String actualLabel(Map<String, dynamic> row) {
      final actual = row['actual_kg'];
      return actual == null || '$actual'.isEmpty || actual == 0
          ? '–'
          : kgLabel(actual);
    }

    final narrow = MediaQuery.sizeOf(context).width < 600;
    final rows = items.whereType<Map>().map((raw) {
      final row = Map<String, dynamic>.from(raw);
      return DataRow(
        cells: [
          cell('${row['code'] ?? '—'}', 0, strong: true),
          cell(_whenLabel(row), 1),
          cell('${row['partner'] ?? '—'}', 2),
          cell('${row['area'] ?? '—'}', 3),
          cell(kgLabel(row['est_kg']), 4),
          cell(actualLabel(row), 5),
          cell('${row['vehicle'] ?? '—'}', 6),
          DataCell(_statusBadge(_status('${row['status'] ?? ''}'))),
        ],
      );
    }).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFC0CCBB)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (narrow)
              for (final (index, raw) in items.whereType<Map>().indexed) ...[
                if (index > 0)
                  const Divider(height: 1, color: Color(0xFFE3E9E0)),
                _historyRow(
                  Map<String, dynamic>.from(raw),
                  actualLabel(Map<String, dynamic>.from(raw)),
                ),
              ]
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                controller: _tableScrollController,
                child: DataTable(
                  horizontalMargin: 16,
                  columnSpacing: 18,
                  headingRowHeight: 44,
                  dataRowMinHeight: 58,
                  dataRowMaxHeight: 66,
                  headingRowColor: const WidgetStatePropertyAll(
                    Color(0xFFF6F8F5),
                  ),
                  dividerThickness: 0.7,
                  columns: [
                    DataColumn(label: heading('ID', 0)),
                    DataColumn(label: heading('Tanggal & Slot', 1)),
                    DataColumn(label: heading('Mitra', 2)),
                    DataColumn(label: heading('Area', 3)),
                    DataColumn(label: heading('Estimasi', 4)),
                    DataColumn(label: heading('Berat Aktual', 5)),
                    DataColumn(label: heading('Armada', 6)),
                    DataColumn(label: heading('Status', 7)),
                  ],
                  rows: rows,
                ),
              ),
            const Divider(height: 1, color: Color(0xFFC0CCBB)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 10,
                spacing: 12,
                children: [
                  Text(
                    'Menampilkan $start–$end dari $total penjemputan',
                    style: const TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 12,
                    ),
                  ),
                  if (pageCount > 1) _pageControls(pageCount),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Di ponsel satu penjemputan jadi satu blok, tanpa menggeser ke samping.
  Widget _historyRow(Map<String, dynamic> row, String actual) => Padding(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                '${row['partner'] ?? '—'}',
                style: const TextStyle(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _statusBadge(_status('${row['status'] ?? ''}')),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          '${row['code'] ?? '—'} · ${_whenLabel(row)}',
          style: const TextStyle(color: _muted, fontSize: 12),
        ),
        if ('${row['area'] ?? ''}'.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            addressLabel(['${row['area']}']),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            for (final (label, value) in [
              ('Estimasi', kgLabel(row['est_kg'])),
              ('Aktual', actual),
              ('Armada', '${row['vehicle'] ?? '—'}'),
            ])
              Text.rich(
                TextSpan(
                  text: '$label ',
                  style: const TextStyle(color: _muted, fontSize: 12),
                  children: [
                    TextSpan(
                      text: value,
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  );

  // Samakan warna dan label status dari kode API untuk riwayat.
  Widget _statusBadge(String status) {
    final (background, foreground) = switch (status) {
      'Selesai' => (const Color(0xFFE6F2E4), const Color(0xFF2E6B3A)),
      'Dalam perjalanan' => (_ink, const Color(0xFFC8F0D2)),
      'Dibatalkan' => (const Color(0xFFFBE6E5), const Color(0xFFB3261E)),
      _ => (const Color(0xFFE3EFFA), const Color(0xFF1D5FA8)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: foreground,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: foreground,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // Kontrol halaman membatasi jumlah baris yang ditampilkan sekaligus.
  Widget _pageControls(int pageCount) {
    final visiblePages = <int>{1, pageCount};
    for (var page = _currentPage - 1; page <= _currentPage + 1; page++) {
      if (page > 0 && page <= pageCount) visiblePages.add(page);
    }
    final pages = visiblePages.toList()..sort();
    final controls = <Widget>[
      _pageButton(
        icon: Icons.chevron_left_rounded,
        label: 'Halaman sebelumnya',
        enabled: _currentPage > 1,
        onTap: () => setState(() => _currentPage--),
      ),
    ];
    var previous = 0;
    for (final page in pages) {
      if (previous != 0 && page - previous > 1) {
        controls.add(
          const SizedBox(
            width: 20,
            height: 30,
            child: Center(
              child: Text('…', style: TextStyle(color: Color(0xFF6B7280))),
            ),
          ),
        );
      }
      controls.add(
        _pageButton(
          text: '$page',
          selected: page == _currentPage,
          onTap: () => setState(() => _currentPage = page),
        ),
      );
      previous = page;
    }
    controls.add(
      _pageButton(
        icon: Icons.chevron_right_rounded,
        label: 'Halaman berikutnya',
        enabled: _currentPage < pageCount,
        onTap: () => setState(() => _currentPage++),
      ),
    );
    return Wrap(spacing: 6, children: controls);
  }

  Widget _pageButton({
    String? text,
    IconData? icon,
    String? label,
    bool selected = false,
    bool enabled = true,
    required VoidCallback onTap,
  }) {
    final foreground = selected ? Colors.white : _ink;
    return Semantics(
      button: true,
      label: label ?? 'Halaman $text',
      selected: selected,
      enabled: enabled,
      child: SizedBox(
        width: 30,
        height: 30,
        child: Material(
          color: selected ? _ink : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: selected ? _ink : const Color(0xFFC0CCBB)),
          ),
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(8),
            child: Center(
              child: icon == null
                  ? Text(
                      text!,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : Icon(
                      icon,
                      color: enabled ? _ink : _muted.withValues(alpha: 0.4),
                      size: 20,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  String _whenLabel(Map<String, dynamic> row) {
    final date = isoDateLabel('${row['date'] ?? row['date_display'] ?? '—'}');
    // Untuk yang selesai, tanggalnya hari penyelesaian, bukan jadwal, jadi
    // jam jadwal tidak ditulis di sebelahnya.
    if (row['status'] == 'done') return date;
    final slot = slotLabel('${row['slot'] ?? ''}');
    return [date, if (slot.isNotEmpty) slot].join(' · ');
  }

  // Petakan status internal API ke label yang terlihat di aplikasi.
  String _status(String status) => switch (status) {
    'scheduled' => 'Dijadwalkan',
    'ongoing' => 'Dalam perjalanan',
    'done' => 'Selesai',
    'cancelled' => 'Dibatalkan',
    _ => 'Semua',
  };
}
