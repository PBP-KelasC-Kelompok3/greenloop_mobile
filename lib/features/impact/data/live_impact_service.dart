import 'dart:convert';

import '../../../core/network/api_client.dart';
import '../../auth/services/auth_service.dart';

class LiveImpactMonth {
  const LiveImpactMonth({
    required this.label,
    required this.year,
    required this.month,
    required this.kg,
    required this.percent,
  });

  final String label;
  final int year;
  final int month;
  final double kg;
  final int percent;

  factory LiveImpactMonth.fromJson(Map<String, dynamic> json) {
    return LiveImpactMonth(
      label: json['label'] as String? ?? '',
      year: (json['year'] as num?)?.toInt() ?? 0,
      month: (json['month'] as num?)?.toInt() ?? 0,
      kg: (json['kg'] as num?)?.toDouble() ?? 0,
      percent: (json['percent'] as num?)?.toInt() ?? 0,
    );
  }
}

class LiveImpactData {
  const LiveImpactData({
    required this.totalWasteKg,
    required this.carbonReductionKg,
    required this.partnerCount,
    required this.completedPickups,
    required this.pointsPerKg,
    required this.monthly,
  });

  final double totalWasteKg;
  final double carbonReductionKg;
  final int partnerCount;
  final int completedPickups;
  final int pointsPerKg;
  final List<LiveImpactMonth> monthly;

  bool get isEmpty =>
      totalWasteKg <= 0 && partnerCount <= 0 && completedPickups <= 0;

  factory LiveImpactData.fromJson(Map<String, dynamic> json) {
    final rawMonthly = json['monthly'];
    final monthlyList = rawMonthly is List
        ? rawMonthly
            .whereType<Map>()
            .map((e) => LiveImpactMonth.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false)
        : const <LiveImpactMonth>[];

    return LiveImpactData(
      totalWasteKg: (json['total_waste_kg'] as num?)?.toDouble() ?? 0,
      carbonReductionKg: (json['carbon_reduction_kg'] as num?)?.toDouble() ?? 0,
      partnerCount: (json['partner_count'] as num?)?.toInt() ?? 0,
      completedPickups: (json['completed_pickups'] as num?)?.toInt() ?? 0,
      pointsPerKg: (json['points_per_kg'] as num?)?.toInt() ?? 5,
      monthly: monthlyList,
    );
  }
}

/// Formats numbers in Indonesian style (`1250` -> `1.250`, `30.5` -> `30,5`).
String formatImpactNumber(double value) {
  final rounded = (value * 10).round() / 10;
  final isWhole = (rounded - rounded.roundToDouble()).abs() < 1e-9;
  if (isWhole) {
    return _groupThousands(rounded.round().toString());
  }
  final fixed = rounded.toStringAsFixed(1);
  final parts = fixed.split('.');
  return '${_groupThousands(parts[0])},${parts[1]}';
}

String _groupThousands(String digits) {
  final negative = digits.startsWith('-');
  final raw = negative ? digits.substring(1) : digits;
  final buf = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    if (i > 0 && (raw.length - i) % 3 == 0) {
      buf.write('.');
    }
    buf.write(raw[i]);
  }
  return negative ? '-$buf' : buf.toString();
}

class LiveImpactService {
  LiveImpactService({ApiClient? apiClient})
    : _apiClient = apiClient ?? defaultAuthService.apiClient;

  final ApiClient _apiClient;

  Future<LiveImpactData> fetch() async {
    final response = await _apiClient.get('/api/impact/');
    if (response.statusCode >= 200 && response.statusCode < 300) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return LiveImpactData.fromJson(decoded);
        }
      } catch (_) {
        // Fall through to invalid payload error.
      }
      throw const ApiException(
        statusCode: 502,
        message: 'Format data Live Impact dari server tidak valid.',
      );
    }
    throw ApiException.fromResponse(response);
  }
}
