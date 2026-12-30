import 'package:flutter/material.dart';

/// Satu arti untuk setiap warna status, dipakai semua peran:
/// kuning = menunggu, biru = berjalan, hijau = selesai, merah = gagal.
/// Semua pasangan teks dan latar minimal 4,5:1 (WCAG 2.2, 1.4.3).
enum StatusTone {
  waiting(Color(0xFF8A5300), Color(0xFFFDF1DC)),
  progress(Color(0xFF1D5FA8), Color(0xFFE3EFFA)),
  success(Color(0xFF1B6A3C), Color(0xFFE3F3E4)),
  danger(Color(0xFFB3261E), Color(0xFFFBE6E5)),
  neutral(Color(0xFF56655A), Color(0xFFEEF1EC));

  const StatusTone(this.foreground, this.background);

  final Color foreground;
  final Color background;
}

/// Nada warna untuk kode status pesanan dan penjemputan dari API.
StatusTone statusTone(String status) => switch (status) {
  'PENDING' => StatusTone.waiting,
  'APPROVED' ||
  'SCHEDULED' ||
  'IN_PROGRESS' ||
  'PAID' ||
  'PROCESSING' ||
  'PACKED' ||
  'READY_FOR_PICKUP' ||
  'COURIER_BOOKED' ||
  'SHIPPED' => StatusTone.progress,
  'COMPLETED' || 'DELIVERED' || 'PICKED_UP' => StatusTone.success,
  'REJECTED' || 'CANCELLED' => StatusTone.danger,
  _ => StatusTone.neutral,
};
