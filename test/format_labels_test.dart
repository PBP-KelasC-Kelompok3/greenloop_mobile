import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/shared/format_labels.dart';

void main() {
  test('nilai voucher berupa angka polos ditampilkan sebagai rupiah', () {
    expect(voucherValueLabel('20000'), 'Rp 20.000');
    expect(voucherValueLabel('20.000'), 'Rp 20.000');
    expect(voucherValueLabel('1500000'), 'Rp 1.500.000');
    expect(voucherValueLabel('Rp 10.000'), 'Rp 10.000');
    expect(voucherValueLabel('15%'), '15%');
    expect(
      rewardDescriptionLabel('Tukar voucher 20000'),
      'Tukar voucher Rp 20.000',
    );
    expect(rewardDescriptionLabel('Setoran limbah'), 'Setoran limbah');
  });

  test('perkiraan kirim selalu memakai kata hari', () {
    expect(shippingEtaLabel('2 day'), '2 hari');
    expect(shippingEtaLabel('1-3 days'), '1-3 hari');
    expect(shippingEtaLabel('2'), '2 hari');
    expect(shippingEtaLabel(''), '');
  });

  test('berat ditulis dengan koma dan tanpa nol di belakang', () {
    expect(kgLabel(10.0), '10 kg');
    expect(kgLabel('12.50'), '12,5 kg');
    expect(kgLabel('24,5'), '24,5 kg');
    expect(kgLabel(null), '–');
    expect(gramsLabel(500), '500 g');
    expect(gramsLabel(1250), '1,25 kg');
  });

  test('tanggal dan jam memakai satu bentuk', () {
    expect(isoDateLabel('2026-12-09'), '9 Des 2026');
    expect(isoDateLabel('Hari ini'), 'Hari ini');
    expect(slotLabel('08:00 - 10:00 WIB'), '08.00–10.00');
    expect(slotLabel('10:00-12:00'), '10.00–12.00');
  });

  test('alamat tidak mengulang wilayah dan tidak menampilkan koordinat', () {
    expect(
      addressLabel(['Jl. Margonda 1, Beji, Depok', 'Beji', null, 'Depok']),
      'Jl. Margonda 1, Beji, Depok',
    );
    expect(
      orderAddressLabel('Jl. Margonda 1\nKoordinat pin: -6.36, 106.82'),
      'Jl. Margonda 1',
    );
  });

  test('judul voucher tidak mengulang nilainya', () {
    expect(voucherTitleLabel('Diskon Rp20.000', '20000'), 'Diskon Rp 20.000');
    expect(voucherTitleLabel('Hemat', '20000'), 'Hemat · Rp 20.000');
  });

  test('nomor penjemputan dan nominal di dalam kalimat seragam', () {
    expect(
      rewardDescriptionLabel('Setoran limbah terverifikasi · Pikap #34'),
      'Setoran limbah terverifikasi · PK-0034',
    );
    expect(rupiahTextLabel('Min. belanja Rp20.000'), 'Min. belanja Rp 20.000');
    expect(
      addressLabel(['Jl. Margonda, Kota Depok, 16424', 'Depok, Jawa Barat']),
      'Jl. Margonda, Kota Depok, 16424, Jawa Barat',
    );
  });
}
