part of 'courier_secondary_pages.dart';

class CourierFinishPickupPage extends StatefulWidget {
  const CourierFinishPickupPage({required this.stop, super.key});
  final CourierStop stop;

  @override
  State<CourierFinishPickupPage> createState() =>
      _CourierFinishPickupPageState();
}

class _CourierFinishPickupPageState extends State<CourierFinishPickupPage> {
  late double _weight = widget.stop.estimatedKg.clamp(.1, 5000).toDouble();
  late final TextEditingController _weightController;
  bool _weightValid = true;

  @override
  void initState() {
    super.initState();
    _weightController = TextEditingController(text: _formatWeight(_weight));
  }

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  // Pakai koma sebagai pemisah desimal sesuai format yang umum di Indonesia.
  String _formatWeight(double value) =>
      value.toStringAsFixed(1).replaceAll('.', ',');

  // Terima angka desimal dengan koma atau titik, dalam batas berat pickup.
  void _onWeightChanged(String value) {
    final normalized = value.trim().replaceAll(',', '.');
    final parsed = double.tryParse(normalized);
    final valid =
        RegExp(r'^\d{1,4}([.,]\d)?$').hasMatch(value.trim()) &&
        parsed != null &&
        parsed >= .1 &&
        parsed <= 5000;
    setState(() {
      _weightValid = valid;
      if (valid) _weight = parsed;
    });
  }

  // Tombol +/- memperbarui berat sekaligus posisi kursor input.
  void _adjust(double amount) {
    final adjusted = (_weight + amount).clamp(.1, 5000).toDouble();
    setState(() {
      _weight = adjusted;
      _weightValid = true;
      _weightController.value = TextEditingValue(
        text: _formatWeight(adjusted),
        selection: TextSelection.collapsed(
          offset: _formatWeight(adjusted).length,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    appBar: AppBar(
      backgroundColor: _bg,
      title: const Text(
        'Selesaikan Pikap',
        style: TextStyle(color: _ink, fontWeight: FontWeight.w800),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          '${widget.stop.name} · ${widget.stop.slot}',
          style: const TextStyle(color: _muted),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('\u{2696}\u{FE0F}', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 7),
                  const Text(
                    'Berat Aktual Timbangan',
                    style: TextStyle(color: _ink, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 6),
                  const _CourierSecondaryFloatEmoji(emoji: '\u{1F4A7}', size: 17),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  SizedBox(
                    width: 180,
                    child: TextField(
                      controller: _weightController,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
                        LengthLimitingTextInputFormatter(6),
                      ],
                      onChanged: _onWeightChanged,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                      style: const TextStyle(
                        color: _green,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Text(
                    'kg',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              if (!_weightValid)
                const Text(
                  'Masukkan berat 0,1–5.000 kg, maksimal 1 angka desimal.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.red, fontSize: 12),
                ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _adjust(-1),
                      child: const Text('−1 kg'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _adjust(1),
                      child: const Text('+1 kg'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _accent,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Text(
            'Mitra mendapat +${(_weight * 5).round()} poin · 5 poin/kg',
            style: const TextStyle(color: _ink, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Berat akan dicatat setelah lokasi mitra terverifikasi.',
          style: TextStyle(color: _muted, fontSize: 13),
        ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.all(16),
      child: FilledButton(
        onPressed: _weightValid
            ? () => Navigator.pop(context, _weight.toStringAsFixed(1))
            : null,
        style: FilledButton.styleFrom(
          backgroundColor: _green,
          minimumSize: const Size.fromHeight(48),
        ),
        child: const Text('Konfirmasi Selesai'),
      ),
    ),
  );
}
