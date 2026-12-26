/// Melengkapi label nilai voucher yang di server hanya berupa angka:
/// '20000' menjadi 'Rp 20.000'. Label lain, misalnya '15%', tidak diubah.
String voucherValueLabel(String value) {
  final label = value.trim();
  if (!RegExp(r'^(\d+|\d{1,3}(\.\d{3})+)$').hasMatch(label)) return label;
  final grouped = label
      .replaceAll('.', '')
      .replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+$)'),
        (match) => '${match[1]}.',
      );
  return 'Rp $grouped';
}

/// Keterangan riwayat poin: 'Tukar voucher 20000' menjadi
/// 'Tukar voucher Rp 20.000'.
String rewardDescriptionLabel(String value) {
  const prefix = 'Tukar voucher ';
  return value.startsWith(prefix)
      ? '$prefix${voucherValueLabel(value.substring(prefix.length))}'
      : value;
}

/// Perkiraan kirim dari kurir, misalnya '2 day' atau '2', menjadi '2 hari'.
String shippingEtaLabel(String value) {
  final days = value
      .replaceAll(RegExp(r'\s*\b(days?|hari)\b', caseSensitive: false), '')
      .trim();
  return days.isEmpty ? '' : '$days hari';
}
