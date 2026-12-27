import 'dart:convert';

import '../../../core/network/api_client.dart';
import '../../auth/services/auth_service.dart';

enum VoucherKind {
  discount('Diskon', 'Diskon'),
  freeShipping('Gratis Ongkir', 'Gratis ongkir'),
  wholesale('Grosir B2B', 'Diskon grosir B2B');

  const VoucherKind(this.label, this.summaryLabel);

  final String label;
  final String summaryLabel;
}

enum VoucherAudience {
  mitra('Khusus Mitra', 'mitra'),
  consumer('Khusus Konsumen', 'consumer'),
  both('Keduanya', 'all');

  const VoucherAudience(this.label, this.apiValue);

  final String label;
  final String apiValue;

  static VoucherAudience fromApi(Object? value) => switch (value) {
    'consumer' => VoucherAudience.consumer,
    'all' => VoucherAudience.both,
    _ => VoucherAudience.mitra,
  };
}

/// Level minimal Mitra yang boleh menukar voucher.
enum VoucherMinTier {
  bronze('Semua', 'Bronze'),
  silver('Silver+', 'Silver'),
  gold('Gold+', 'Gold'),
  platinum('Platinum', 'Platinum');

  const VoucherMinTier(this.label, this.apiValue);

  final String label;
  final String apiValue;

  static VoucherMinTier fromApi(Object? value) => values.firstWhere(
    (tier) => tier.apiValue == value,
    orElse: () => VoucherMinTier.bronze,
  );
}

/// Voucher katalog yang disimpan di backend dan dibagikan ke Mitra.
class AdminRewardVoucher {
  const AdminRewardVoucher({
    this.id,
    required this.code,
    required this.title,
    required this.kind,
    this.audience = VoucherAudience.mitra,
    this.minTier = VoucherMinTier.bronze,
    required this.valueLabel,
    required this.pointsCost,
    this.minimumSubtotal = 0,
    required this.description,
    required this.validDays,
    required this.sortOrder,
    required this.isActive,
  });

  final int? id;
  final String code;
  final String title;
  final VoucherKind kind;
  final VoucherAudience audience;
  final VoucherMinTier minTier;
  final String valueLabel;
  final int pointsCost;
  final int minimumSubtotal;
  final String description;
  final int validDays;
  final int sortOrder;
  final bool isActive;

  factory AdminRewardVoucher.fromJson(Map<String, dynamic> json) =>
      AdminRewardVoucher(
        id: _int(json['id']),
        code: '${json['code'] ?? ''}',
        title: '${json['title'] ?? ''}',
        kind: switch (json['kind']) {
          'shipping' => VoucherKind.freeShipping,
          'wholesale' => VoucherKind.wholesale,
          _ => VoucherKind.discount,
        },
        audience: VoucherAudience.fromApi(json['target']),
        minTier: VoucherMinTier.fromApi(json['min_tier']),
        valueLabel: '${json['value_label'] ?? ''}',
        pointsCost: _int(json['points_cost']),
        minimumSubtotal: _int(json['minimum_subtotal']),
        description: '${json['description'] ?? ''}',
        validDays: _int(json['valid_days'], 30),
        sortOrder: _int(json['sort_order']),
        isActive: json['is_active'] == true,
      );

  Map<String, dynamic> toJson() => {
    'code': code,
    'title': title,
    'kind': switch (kind) {
      VoucherKind.freeShipping => 'shipping',
      VoucherKind.wholesale => 'wholesale',
      VoucherKind.discount => 'discount',
    },
    'target': audience.apiValue,
    'min_tier': minTier.apiValue,
    'value_label': valueLabel,
    'points_cost': pointsCost,
    'minimum_subtotal': minimumSubtotal,
    'description': description,
    'valid_days': validDays,
    'sort_order': sortOrder,
    'is_active': isActive,
  };
}

/// CRUD untuk katalog reward Admin. Penukaran poin tetap ditangani oleh
/// RewardService dan validasi akhir selalu dilakukan backend.
class AdminRewardService {
  AdminRewardService(AuthService auth) : _api = auth.apiClient;

  final ApiClient _api;
  static const _collectionPath = '/api/rewards/admin/vouchers/';

  Future<List<AdminRewardVoucher>> listVouchers() async {
    final payload = _decode(await _api.get(_collectionPath));
    final rows = payload['results'];
    if (rows is! List) return const [];
    final vouchers = rows
        .whereType<Map>()
        .map(
          (row) => AdminRewardVoucher.fromJson(Map<String, dynamic>.from(row)),
        )
        .toList();
    vouchers.sort((a, b) {
      final order = a.sortOrder.compareTo(b.sortOrder);
      return order != 0 ? order : (a.id ?? 0).compareTo(b.id ?? 0);
    });
    return vouchers;
  }

  Future<void> saveVoucher(AdminRewardVoucher voucher) async {
    final response = voucher.id == null
        ? await _api.post(_collectionPath, body: voucher.toJson())
        : await _api.patch(
            '$_collectionPath${voucher.id}/',
            body: voucher.toJson(),
          );
    _decode(response);
  }

  Future<void> archiveVoucher(int id) async {
    _decode(await _api.delete('$_collectionPath$id/'));
  }

  Map<String, dynamic> _decode(dynamic response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final body = response.body;
      if (body.isEmpty) return <String, dynamic>{};
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final detail = decoded['detail'];
        if (detail is String && detail.isNotEmpty) {
          throw ApiException(statusCode: response.statusCode, message: detail);
        }
        final messages = <String>[];
        for (final entry in decoded.entries) {
          final value = entry.value;
          if (value is List) {
            messages.add('${entry.key}: ${value.join(', ')}');
          } else if (value is String) {
            messages.add('${entry.key}: $value');
          }
        }
        if (messages.isNotEmpty) {
          throw ApiException(
            statusCode: response.statusCode,
            message: messages.join('\n'),
          );
        }
      }
    } on ApiException {
      rethrow;
    } catch (_) {
      // Gunakan pesan umum API bila respons tidak berisi JSON validasi.
    }
    throw ApiException.fromResponse(response);
  }
}

int _int(Object? value, [int fallback = 0]) => switch (value) {
  final int number => number,
  final num number => number.toInt(),
  final String text => int.tryParse(text) ?? fallback,
  _ => fallback,
};
