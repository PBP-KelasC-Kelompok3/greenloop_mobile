import 'package:flutter/services.dart';

/// Melengkapi label nilai voucher yang di server hanya berupa angka:
/// '20000' menjadi 'Rp 20.000'. Label lain, misalnya '15%', tidak diubah.
String voucherValueLabel(String value) {
  final label = value.trim().replaceFirst(RegExp(r'^Rp\s*(?=\d)'), 'Rp ');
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
///
/// Nomor 'Pikap #34' ditulis 'PK-0034' seperti di halaman lain.
String rewardDescriptionLabel(String value) {
  const prefix = 'Tukar voucher ';
  return value.startsWith(prefix)
      ? '$prefix${voucherValueLabel(value.substring(prefix.length))}'
      : value.replaceAllMapped(
          RegExp(r'Pikap #(\d+)'),
          (match) => 'PK-${match[1]!.padLeft(4, '0')}',
        );
}

/// Nominal di dalam kalimat: 'min. Rp20.000' menjadi 'min. Rp 20.000'.
String rupiahTextLabel(String value) =>
    value.replaceAllMapped(RegExp(r'\bRp\s?(?=\d)'), (_) => 'Rp ');

/// Perkiraan kirim dari kurir, misalnya '2 day' atau '2', menjadi '2 hari'.
String shippingEtaLabel(String value) {
  final days = value
      .replaceAll(RegExp(r'\s*\b(days?|hari)\b', caseSensitive: false), '')
      .trim();
  return days.isEmpty ? '' : '$days hari';
}

/// Angka dengan koma desimal dan tanpa nol di belakang: 10.0 menjadi '10',
/// 7.5 menjadi '7,5'.
String decimalLabel(num value, {int maxDecimals = 1}) {
  final fixed = value.toStringAsFixed(maxDecimals);
  final trimmed = fixed.contains('.')
      ? fixed.replaceFirst(RegExp(r'\.?0+$'), '')
      : fixed;
  return trimmed.replaceAll('.', ',');
}

/// Berat dari server: angka, teks angka, atau kosong.
String kgLabel(Object? value) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty) return '–';
  final number = num.tryParse(text);
  // Teks yang sudah memakai koma ('24,5') dipakai apa adanya.
  return '${number == null ? text : decimalLabel(number)} kg';
}

/// Berat produk: di bawah 1 kg ditulis dalam gram.
String gramsLabel(int grams) => grams < 1000
    ? '$grams g'
    : '${decimalLabel(grams / 1000, maxDecimals: 2)} kg';

const _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', //
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// Tanggal seperti '25 Des 2026'.
String dateLabel(DateTime date) =>
    '${date.day} ${_monthNames[date.month - 1]} ${date.year}';

/// Tanggal ISO dari server menjadi '25 Des 2026'; teks lain tidak diubah.
String isoDateLabel(String value) {
  final date = DateTime.tryParse(value);
  return date == null ? value : dateLabel(date);
}

/// Slot jam yang tersimpan beragam ('08:00 - 10:00 WIB', '10:00-12:00')
/// menjadi satu bentuk: '08.00–10.00'.
String slotLabel(String value) => value
    .replaceAll(RegExp(r'\s*WIB', caseSensitive: false), '')
    .trim()
    .replaceAll(RegExp(r'\s*[-–]\s*'), '–')
    .replaceAllMapped(
      RegExp(r'(\d{1,2}):(\d{2})'),
      (match) => '${match[1]}.${match[2]}',
    );

/// Menggabungkan bagian alamat tanpa mengulang wilayah yang sudah tertulis,
/// misalnya saat alamat jalan sudah memuat kelurahan sampai provinsi.
String addressLabel(Iterable<String?> parts) {
  final seen = <String>{};
  return [
    for (final part in parts)
      for (final piece in (part ?? '').split(','))
        if (piece.trim().isNotEmpty && seen.add(_regionKey(piece)))
          piece.trim(),
  ].join(', ');
}

/// 'Kota Depok' dan 'Depok' dianggap wilayah yang sama.
String _regionKey(String piece) => piece.trim().toLowerCase().replaceFirst(
  RegExp(r'^(kota|kabupaten|kecamatan|kelurahan)\s+'),
  '',
);

/// Alamat pesanan tanpa baris koordinat yang ditambahkan saat checkout.
String orderAddressLabel(String value) => value
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('Koordinat pin:'))
    .map((line) => line.trim())
    .where((line) => line.isNotEmpty)
    .join('\n');

/// Judul voucher dari admin; nominalnya ditulis seperti harga lain dan
/// nilainya hanya ditambahkan kalau belum ada di judul.
String voucherTitleLabel(String title, [String value = '']) {
  final label = rupiahTextLabel(title.trim());
  final amount = voucherValueLabel(value);
  return amount.isEmpty || label.contains(amount) ? label : '$label · $amount';
}

/// Nomor pesanan ringkas untuk daftar: UUID cukup ditulis bagian depannya.
/// Nomor lengkap tetap ada di halaman detail.
String orderCodeLabel(String id) {
  final isUuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}$').hasMatch(id);
  return '#GL-${(isUuid ? id.substring(0, 8) : id).toUpperCase()}';
}

/// Angka saat diketik di form: '10000' menjadi '10.000'.
class ThousandsInputFormatter extends TextInputFormatter {
  const ThousandsInputFormatter();

  static String format(String value) => value
      .replaceAll(RegExp(r'\D'), '')
      .replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+$)'),
        (match) => '${match[1]}.',
      );

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = format(newValue.text);
    // Kursor tetap di belakang angka yang sama walau titik bertambah.
    final caret = newValue.selection.end.clamp(0, newValue.text.length);
    final digitsBefore = newValue.text
        .substring(0, caret)
        .replaceAll(RegExp(r'\D'), '')
        .length;
    var offset = 0;
    for (var digits = 0; digits < digitsBefore; offset++) {
      if (text[offset] != '.') digits++;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
