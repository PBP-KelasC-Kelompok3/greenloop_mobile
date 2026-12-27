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
}
