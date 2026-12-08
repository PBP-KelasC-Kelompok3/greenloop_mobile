import 'dart:convert';

import '../../../core/network/api_client.dart';
import '../../auth/services/auth_service.dart';

class MitraPickupItem {
  const MitraPickupItem({
    required this.id,
    required this.wasteType,
    required this.wasteTypeLabel,
    required this.estimatedWeight,
    this.actualWeight,
    this.courierName,
    this.wasteTypes = const [],
    required this.pickupDate,
    required this.timeSlot,
    required this.vehicle,
    required this.status,
    required this.statusLabel,
    this.points,
    this.notes = '',
    this.photoUrl,
    this.cancellationReason = '',
  });

  final int id;
  final String wasteType;
  final String wasteTypeLabel;
  final List<String> wasteTypes;
  final double estimatedWeight;
  final double? actualWeight;
  final String? courierName;
  final DateTime pickupDate;
  final String timeSlot;
  final String vehicle;
  final String status;
  final String statusLabel;
  final int? points;
  final String notes;
  final String? photoUrl;
  final String cancellationReason;

  int get pointsEarned {
    if (points != null) return points!;
    final weight = actualWeight;
    if (weight == null) return 0;
    // Keep parity with the backend rule: round verified weight down to 0.1 kg,
    // then award 5 points per kilogram.
    final tenthsOfKg = (weight * 10).floor();
    return (tenthsOfKg * 5) ~/ 10;
  }

  String get code => 'PK-${id.toString().padLeft(4, '0')}';

  factory MitraPickupItem.fromJson(Map<String, dynamic> json) =>
      MitraPickupItem(
        id: json['id'] as int,
        wasteType: json['waste_type'] as String? ?? '',
        wasteTypeLabel: json['waste_type_label'] as String? ?? 'Limbah organik',
        wasteTypes: (json['waste_types'] as List<dynamic>?)
                ?.whereType<String>()
                .toList(growable: false) ??
            [json['waste_type'] as String? ?? ''],
        estimatedWeight: (json['estimated_weight'] as num).toDouble(),
        actualWeight: (json['actual_weight'] as num?)?.toDouble(),
        courierName: json['courier_name'] as String?,
        pickupDate: DateTime.parse(json['pickup_date'] as String),
        timeSlot: json['pickup_time_slot'] as String? ?? '',
        vehicle: json['armada'] as String? ?? '',
        status: json['status'] as String? ?? 'PENDING',
        statusLabel: json['status_label'] as String? ?? 'Menunggu Verifikasi',
        points: (json['points'] as num?)?.toInt(),
        notes: json['notes'] as String? ?? '',
        photoUrl: json['photo_url'] as String?,
        cancellationReason: json['cancellation_reason'] as String? ?? '',
      );
}

class MitraPickupService {
  MitraPickupService(this._authService);

  final AuthService _authService;

  Future<MitraPickupItem> create({
    required Map<String, String> fields,
    required List<int> photoBytes,
    required String filename,
  }) async {
    final response = await _authService.apiClient.postMultipart(
      '/api/pickups/',
      fields: fields,
      fileField: 'waste_photo',
      fileBytes: photoBytes,
      filename: filename,
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      return MitraPickupItem.fromJson(
        payload['pickup'] as Map<String, dynamic>,
      );
    }
    throw ApiException.fromResponse(response);
  }

  Future<List<MitraPickupItem>> history() async {
    final response = await _authService.apiClient.get('/api/pickups/');
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final items = payload['results'] as List<dynamic>? ?? const [];
      return items
          .cast<Map<String, dynamic>>()
          .map(MitraPickupItem.fromJson)
          .toList(growable: false);
    }
    throw ApiException.fromResponse(response);
  }

  Future<void> reschedule({
    required int pickupId,
    required DateTime date,
    required String timeSlot,
  }) async {
    final response = await _authService.apiClient.postForm(
      '/api/pickups/$pickupId/reschedule/',
      fields: {'pickup_date': _formatDate(date), 'pickup_time_slot': timeSlot},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException.fromResponse(response);
    }
  }

  Future<void> updatePending({
    required int pickupId,
    required DateTime date,
    required String timeSlot,
    required List<String> wasteTypes,
    required String estimatedWeight,
    required String vehicle,
    String notes = '',
    List<int>? photoBytes,
    String? filename,
  }) async {
    final fields = <String, String>{
      'pickup_date': _formatDate(date),
      'pickup_time_slot': timeSlot,
      'waste_type': wasteTypes.first,
      'waste_types': jsonEncode(wasteTypes),
      'estimated_weight': estimatedWeight,
      'armada': vehicle,
      'notes': notes,
    };
    final response = photoBytes == null
        ? await _authService.apiClient.postForm(
            '/api/pickups/$pickupId/reschedule/',
            fields: fields,
          )
        : await _authService.apiClient.postMultipart(
            '/api/pickups/$pickupId/reschedule/',
            fields: fields,
            fileField: 'waste_photo',
            fileBytes: photoBytes,
            filename: filename ?? 'foto_limbah.jpg',
          );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException.fromResponse(response);
    }
  }

  Future<void> cancel(int pickupId) async {
    final response = await _authService.apiClient.postForm(
      '/api/pickups/$pickupId/cancel/',
      fields: const {},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException.fromResponse(response);
    }
  }

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
