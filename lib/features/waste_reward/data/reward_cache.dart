import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Respons `/api/rewards/` terakhir yang tersimpan di perangkat.
class CachedRewardSummary {
  const CachedRewardSummary({required this.json, required this.savedAt});

  final Map<String, dynamic> json;
  final DateTime savedAt;
}

/// Penyimpanan ringkasan reward untuk dipakai saat offline.
abstract interface class RewardCache {
  Future<CachedRewardSummary?> read(String key);

  Future<void> write(String key, Map<String, dynamic> json, DateTime savedAt);
}

/// Cache di memori, untuk test.
class MemoryRewardCache implements RewardCache {
  final _entries = <String, CachedRewardSummary>{};

  @override
  Future<CachedRewardSummary?> read(String key) async => _entries[key];

  @override
  Future<void> write(
    String key,
    Map<String, dynamic> json,
    DateTime savedAt,
  ) async => _entries[key] = CachedRewardSummary(json: json, savedAt: savedAt);
}

/// Cache persisten memakai shared_preferences (satu entri per akun).
class SharedPreferencesRewardCache implements RewardCache {
  const SharedPreferencesRewardCache();

  @override
  Future<CachedRewardSummary?> read(String key) async {
    final raw = (await SharedPreferences.getInstance()).getString(key);
    if (raw == null) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return null;
    final savedAt = DateTime.tryParse(decoded['saved_at'] as String? ?? '');
    final json = decoded['summary'];
    if (savedAt == null || json is! Map<String, dynamic>) return null;
    return CachedRewardSummary(json: json, savedAt: savedAt);
  }

  @override
  Future<void> write(
    String key,
    Map<String, dynamic> json,
    DateTime savedAt,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      key,
      jsonEncode({'saved_at': savedAt.toIso8601String(), 'summary': json}),
    );
  }
}
