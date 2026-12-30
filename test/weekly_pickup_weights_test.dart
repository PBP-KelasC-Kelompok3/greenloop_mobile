import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/dashboard_mitra_page.dart';
import 'package:greenloop_mobile/features/mitra/data/mitra_pickup_service.dart';

MitraPickupItem _pickup(
  DateTime date,
  double? weight, {
  String status = 'COMPLETED',
}) => MitraPickupItem(
  id: 1,
  wasteType: 'ORGANIC',
  wasteTypeLabel: 'Organik',
  estimatedWeight: 1,
  actualWeight: weight,
  pickupDate: date,
  timeSlot: '08:00-10:00',
  vehicle: 'MOTOR',
  status: status,
  statusLabel: status,
);

void main() {
  // Rabu; minggu berjalan adalah 21–27 Desember 2026.
  final now = DateTime(2026, 12, 23, 16);

  test('minggu ini masuk batang terakhir dan minggu lalu sebelumnya', () {
    expect(
      weeklyPickupWeights([
        _pickup(DateTime(2026, 12, 21), 1),
        _pickup(DateTime(2026, 12, 23), 2),
        _pickup(DateTime(2026, 12, 20), 10),
        _pickup(DateTime(2026, 12, 14), 20),
      ], now),
      [0, 0, 0, 0, 0, 0, 30, 3],
    );
  });

  test('hanya delapan minggu terakhir yang dihitung', () {
    expect(
      weeklyPickupWeights([
        _pickup(DateTime(2026, 11, 2), 5),
        _pickup(DateTime(2026, 11, 1), 99),
      ], now),
      [5, 0, 0, 0, 0, 0, 0, 0],
    );
  });

  test('pickup yang belum selesai atau tanpa berat diabaikan', () {
    expect(
      weeklyPickupWeights([
        _pickup(now, 5, status: 'APPROVED'),
        _pickup(now, null),
      ], now),
      List.filled(8, 0),
    );
  });
}
