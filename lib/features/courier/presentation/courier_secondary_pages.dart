import 'dart:async';
import 'dart:convert';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../auth/presentation/auth_pages.dart'
    show WelcomePage, logoutResultMessage;
import '../../auth/presentation/delete_account_action.dart';
import '../../auth/services/auth_service.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../data/courier_service.dart';

// Halaman pendukung kurir dipisah agar tiap alur lebih mudah dirawat.
part 'courier_finish_pickup_page.dart';
part 'courier_recap_page.dart';
part 'courier_history_page.dart';
part 'courier_profile_page.dart';

const _green = GreenLoopColors.forest2;
const _bg = GreenLoopColors.mint;
const _accent = GreenLoopColors.accent;
const _danger = GreenLoopColors.red;
const _ink = GreenLoopColors.forest;
const _muted = GreenLoopColors.darkGreen;

class _CourierErrorRetryCard extends StatelessWidget {
  const _CourierErrorRetryCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF3B8B6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline_rounded, color: _danger, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}

class _CourierSecondaryFloatEmoji extends StatefulWidget {
  const _CourierSecondaryFloatEmoji({required this.emoji, this.size = 22});
  final String emoji;
  final double size;

  @override
  State<_CourierSecondaryFloatEmoji> createState() =>
      _CourierSecondaryFloatEmojiState();
}

class _CourierSecondaryFloatEmojiState
    extends State<_CourierSecondaryFloatEmoji>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) => Transform.translate(
      offset: Offset(0, -3 * Curves.easeInOut.transform(_controller.value)),
      child: Text(widget.emoji, style: TextStyle(fontSize: widget.size)),
    ),
  );
}

String _courierSecondaryEmoji(String value) => switch (value) {
  'done' || 'Selesai' => '\u{2728}',
  'ongoing' || 'Dalam perjalanan' => '\u{1F69A}',
  'scheduled' || 'Dijadwalkan' => '\u{1F4CD}',
  'cancelled' || 'Dibatalkan' => '\u{274C}',
  _ => '\u{1F4E6}',
};
