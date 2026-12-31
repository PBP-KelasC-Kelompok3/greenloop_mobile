import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../shared/format_labels.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../data/mitra_pickup_service.dart';

class MitraEditPickupPage extends StatefulWidget {
  const MitraEditPickupPage({
    required this.item,
    required this.service,
    this.isDemo = false,
    super.key,
  });

  final MitraPickupItem item;
  final MitraPickupService service;
  final bool isDemo;

  @override
  State<MitraEditPickupPage> createState() => _MitraEditPickupPageState();
}

class _MitraEditPickupPageState extends State<MitraEditPickupPage> {
  static const _slots = [
    '08:00 - 10:00 WIB',
    '10:00 - 12:00 WIB',
    '13:00 - 15:00 WIB',
    '15:00 - 17:00 WIB',
  ];

  late DateTime _date;
  late String _slot;
  late Set<String> _selectedWasteTypes;
  late String _vehicle;
  late final TextEditingController _weightController;
  final ImagePicker _imagePicker = ImagePicker();
  XFile? _replacementPhoto;
  Uint8List? _replacementPhotoBytes;
  bool _saving = false;

  static const _wasteTypes = <String, String>{
    'ORGANIC_FOOD': 'Sisa Makanan / Dapur',
    'COFFEE_GROUNDS': 'Ampas Kopi',
    'FRUIT_VEG': 'Sisa Buah & Sayur',
    'MIXED_ORGANIC': 'Organik Campuran',
  };

  @override
  void initState() {
    super.initState();
    _date = widget.item.pickupDate;
    _selectedWasteTypes = widget.item.wasteTypes
        .where(_wasteTypes.containsKey)
        .toSet();
    if (_selectedWasteTypes.isEmpty) {
      final legacyType = _wasteTypes.containsKey(widget.item.wasteType)
          ? widget.item.wasteType
          : _wasteTypes.entries
                .firstWhere(
                  (entry) => entry.value == widget.item.wasteTypeLabel,
                  orElse: () => _wasteTypes.entries.last,
                )
                .key;
      _selectedWasteTypes = {legacyType};
    }
    _vehicle = widget.item.vehicle.trim().isEmpty
        ? 'Pickup Bak'
        : widget.item.vehicle;
    _weightController = TextEditingController(
      text: widget.item.estimatedWeight.toString(),
    );
    final normalizedSlot = _normalizeSlot(widget.item.timeSlot);
    _slot = _slots.firstWhere(
      (slot) => _normalizeSlot(slot) == normalizedSlot,
      orElse: () => _slots.first,
    );
  }

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  bool get _canEdit => widget.item.status.toUpperCase() == 'PENDING';
  double get _weight => double.tryParse(_weightController.text) ?? 0;

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstAvailableDate = _firstDateWithAvailableSlot(today);
    final initial = !_date.isBefore(today) && _hasAvailableSlot(_date)
        ? _date
        : firstAvailableDate;
    final selected = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(now.year + 1, now.month, now.day),
      selectableDayPredicate: _hasAvailableSlot,
      helpText: 'Pilih tanggal penjemputan',
    );
    if (selected != null) setState(() => _date = selected);
  }

  bool _isSlotAvailable(DateTime date, String slot) {
    // Pemilih tanggal sudah menolak hari yang lewat.
    if (widget.isDemo) return true;
    if (date.weekday == DateTime.sunday) return false;
    final time = slot.substring(0, 5).split(':');
    final start = DateTime(
      date.year,
      date.month,
      date.day,
      int.parse(time[0]),
      int.parse(time[1]),
    );
    return !start.isBefore(DateTime.now().add(const Duration(minutes: 60)));
  }

  bool _hasAvailableSlot(DateTime date) =>
      _slots.any((slot) => _isSlotAvailable(date, slot));

  DateTime _firstDateWithAvailableSlot(DateTime date) {
    var candidate = date;
    while (!_hasAvailableSlot(candidate)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }

  Future<void> _choosePhoto() async {
    final file = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (file == null) return;
    final lowerName = file.name.toLowerCase();
    if (!(lowerName.endsWith('.jpg') ||
        lowerName.endsWith('.jpeg') ||
        lowerName.endsWith('.png'))) {
      _message('Format foto harus JPG atau PNG.');
      return;
    }
    if (await file.length() > 5 * 1024 * 1024) {
      _message('Ukuran foto maksimal 5 MB.');
      return;
    }
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _replacementPhoto = file;
      _replacementPhotoBytes = bytes;
    });
  }

  Future<void> _save() async {
    if (!_canEdit) {
      _message('Pengajuan hanya dapat diedit sebelum diverifikasi admin.');
      return;
    }
    if (!widget.isDemo && _date.weekday == DateTime.sunday) {
      _message('Penjemputan tidak tersedia pada hari Minggu.');
      return;
    }
    if (!_isSlotAvailable(_date, _slot)) {
      _message('Pilih slot minimal satu jam dari sekarang.');
      return;
    }
    if (_weight < 5 || _weight > 120) {
      _message('Estimasi berat harus antara 5 sampai 120 kg.');
      return;
    }
    if (_selectedWasteTypes.isEmpty) {
      _message('Pilih setidaknya satu jenis limbah.');
      return;
    }
    if (_vehicle == 'Motor Box' && _weight > 20) {
      _message('Motor Box maksimal 20 kg. Pilih Pickup Bak untuk berat ini.');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.service.updatePending(
        pickupId: widget.item.id,
        date: _date,
        timeSlot: _slot,
        wasteTypes: _selectedWasteTypes.toList(growable: false),
        estimatedWeight: _weight.toString(),
        vehicle: _vehicle,
        notes: widget.item.notes,
        photoBytes: _replacementPhotoBytes,
        filename: _replacementPhoto?.name,
      );
      if (mounted) Navigator.of(context).pop('updated');
    } catch (error) {
      if (mounted) _message('Perubahan pengajuan gagal disimpan: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    if (!_canEdit) {
      _message('Pengajuan hanya dapat dihapus sebelum diverifikasi admin.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus pengajuan?'),
        content: Text('Pengajuan ${widget.item.code} akan dibatalkan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _saving = true);
    try {
      await widget.service.cancel(widget.item.id);
      if (mounted) Navigator.of(context).pop('deleted');
    } catch (error) {
      if (mounted) _message('Pengajuan gagal dihapus: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: GreenLoopColors.surface,
    appBar: AppBar(
      backgroundColor: GreenLoopColors.surface,
      leading: IconButton(
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.chevron_left),
      ),
      titleSpacing: 4,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Edit Penjemputan',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          Text(
            '${widget.item.code} · ${widget.item.statusLabel}',
            style: const TextStyle(
              color: GreenLoopColors.muted,
              fontSize: 10,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF5DF),
            border: Border.all(color: const Color(0xFFF1C66D)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 16, color: Color(0xFFB9750D)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Jenis, berat, jadwal, armada, dan foto dapat diubah selama pengajuan menunggu verifikasi admin.',
                  style: TextStyle(
                    color: GreenLoopColors.ink,
                    fontSize: 10,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const _EditFieldLabel('Jenis sampah · pilih satu atau lebih'),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 7,
          childAspectRatio: 3.5,
          children: [
            for (final type in const [
              'Sisa Makanan / Dapur',
              'Ampas Kopi',
              'Sisa Buah & Sayur',
              'Organik Campuran',
            ])
              _StaticChoice(
                label: type,
                selected: _selectedWasteTypes.contains(
                  _wasteTypes.entries
                      .firstWhere((entry) => entry.value == type)
                      .key,
                ),
                onTap: _canEdit
                    ? () => setState(() {
                        final code = _wasteTypes.entries
                            .firstWhere((entry) => entry.value == type)
                            .key;
                        if (!_selectedWasteTypes.add(code)) {
                          _selectedWasteTypes.remove(code);
                        }
                      })
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 13),
        Row(
          children: [
            const Expanded(child: _EditFieldLabel('Estimasi Berat')),
            const SizedBox(width: 8),
            const Expanded(child: _EditFieldLabel('Tanggal')),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _EditValueTile(
                icon: Icons.scale_outlined,
                label: '',
                child: TextField(
                  controller: _weightController,
                  enabled: _canEdit,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {
                    if (_weight > 20 && _vehicle == 'Motor Box') {
                      _vehicle = 'Pickup Bak';
                    }
                  }),
                  decoration: const InputDecoration(
                    hintText: 'Min. 5 kg',
                    suffixText: 'kg',
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _EditValueTile(
                icon: Icons.calendar_month_outlined,
                label: _dateLabel(_date),
                onTap: _canEdit ? _chooseDate : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        if (_weight > 0 && _weight < 5)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Minimal estimasi berat penjemputan 5 kg.',
              style: TextStyle(fontSize: 10, color: Colors.red),
            ),
          ),
        const _EditFieldLabel('Slot Waktu (WIB)'),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 7,
          childAspectRatio: 4.1,
          children: [
            for (final slot in _slots)
              _SlotChoice(
                label: slotLabel(slot),
                selected: _slot == slot,
                enabled: _canEdit && _isSlotAvailable(_date, slot),
                onTap: () => setState(() => _slot = slot),
              ),
          ],
        ),
        const SizedBox(height: 13),
        const _EditFieldLabel('Armada'),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _VehicleChoice(
                label: 'Motor Box',
                selected: _vehicle == 'Motor Box',
                enabled: _canEdit && _weight >= 5 && _weight <= 20,
                onTap: () => setState(() => _vehicle = 'Motor Box'),
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _VehicleChoice(
                label: 'Pickup Bak',
                selected: _vehicle == 'Pickup Bak',
                enabled: _canEdit && _weight >= 5 && _weight <= 120,
                onTap: () => setState(() => _vehicle = 'Pickup Bak'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        const _EditFieldLabel('Foto Limbah'),
        const SizedBox(height: 6),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: _canEdit ? _choosePhoto : null,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: GreenLoopColors.border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.image_outlined,
                    size: 16,
                    color: GreenLoopColors.forest2,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _replacementPhoto?.name ?? 'Foto limbah yang dikirim',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    _replacementPhoto == null ? 'Ganti foto' : 'Terpilih',
                    style: const TextStyle(
                      color: GreenLoopColors.forest2,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        if (_weight > 20)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'Motor Box maksimal 20 kg; armada harus Pickup Bak.',
              style: TextStyle(fontSize: 10, color: GreenLoopColors.muted),
            ),
          ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
        decoration: BoxDecoration(
          color: GreenLoopColors.surface,
          border: const Border(top: BorderSide(color: GreenLoopColors.border)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x10000000),
              blurRadius: 8,
              offset: Offset(0, -3),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              flex: 1,
              child: OutlinedButton(
                onPressed: _saving ? null : _delete,
                style: OutlinedButton.styleFrom(
                  foregroundColor: GreenLoopColors.red,
                  backgroundColor: GreenLoopColors.red100,
                  side: BorderSide.none,
                  minimumSize: const Size.fromHeight(46),
                ),
                child: const Text('Hapus'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: GreenLoopColors.forest2,
                  minimumSize: const Size.fromHeight(46),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Simpan Perubahan'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _EditFieldLabel extends StatelessWidget {
  const _EditFieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
  );
}

class _StaticChoice extends StatelessWidget {
  const _StaticChoice({
    required this.label,
    required this.selected,
    this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? GreenLoopColors.forest2 : Colors.white,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? GreenLoopColors.forest2 : GreenLoopColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : GreenLoopColors.ink,
            fontSize: 9,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ),
  );
}

class _EditValueTile extends StatelessWidget {
  const _EditValueTile({
    required this.icon,
    required this.label,
    this.onTap,
    this.child,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(11),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: GreenLoopColors.border),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: GreenLoopColors.muted),
            const SizedBox(width: 7),
            Expanded(
              child:
                  child ??
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SlotChoice extends StatelessWidget {
  const _SlotChoice({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? GreenLoopColors.forest2 : Colors.white,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(
            color: selected ? GreenLoopColors.forest2 : GreenLoopColors.border,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: !enabled
                ? GreenLoopColors.muted.withValues(alpha: .45)
                : selected
                ? Colors.white
                : GreenLoopColors.ink,
            fontSize: 9,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}

class _VehicleChoice extends StatelessWidget {
  const _VehicleChoice({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected
        ? const Color(0xFFE5F2E3)
        : (enabled ? Colors.white : const Color(0xFFF0F2F0)),
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        alignment: Alignment.center,
        constraints: const BoxConstraints(minHeight: 36),
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: Border.all(
            color: selected ? GreenLoopColors.forest2 : GreenLoopColors.border,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: enabled ? GreenLoopColors.forest2 : GreenLoopColors.muted,
            fontSize: 9,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    ),
  );
}

String _normalizeSlot(String slot) => slot.replaceAll(' WIB', '').trim();

String _dateLabel(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
