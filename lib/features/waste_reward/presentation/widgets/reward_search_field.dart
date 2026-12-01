import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../shared/theme/greenloop_theme.dart';
import 'reward_common.dart';

/// Kolom cari dengan debounce: [onChanged] baru dipanggil setelah pengguna
/// berhenti mengetik selama [debounce], supaya daftar tidak difilter ulang
/// di setiap ketukan. Tombol enter atau hapus langsung menerapkan nilai.
class RewardSearchField extends StatefulWidget {
  const RewardSearchField({
    required this.onChanged,
    this.hint = 'Cari voucher atau riwayat',
    this.debounce = const Duration(milliseconds: 300),
    super.key,
  });

  final ValueChanged<String> onChanged;
  final String hint;
  final Duration debounce;

  @override
  State<RewardSearchField> createState() => _RewardSearchFieldState();
}

class _RewardSearchFieldState extends State<RewardSearchField> {
  final _text = TextEditingController();
  Timer? _timer;

  void _schedule(String value) {
    _timer?.cancel();
    _timer = Timer(widget.debounce, () => widget.onChanged(value));
    setState(() {}); // tampilkan/sembunyikan tombol hapus
  }

  void _apply(String value) {
    _timer?.cancel();
    widget.onChanged(value);
  }

  void _clear() {
    _text.clear();
    _apply('');
    setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color),
    );
    return TextField(
      key: const Key('reward-search'),
      controller: _text,
      onChanged: _schedule,
      onSubmitted: _apply,
      textInputAction: TextInputAction.search,
      style: rewardText(13, FontWeight.w500),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        hintText: widget.hint,
        hintStyle: rewardText(
          13,
          FontWeight.w400,
          color: GreenLoopColors.textMuted,
        ),
        prefixIcon: const Icon(
          LucideIcons.search,
          size: 18,
          color: GreenLoopColors.textMuted,
        ),
        suffixIcon: _text.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                onPressed: _clear,
                icon: const Icon(
                  LucideIcons.x,
                  size: 16,
                  color: GreenLoopColors.textMuted,
                ),
              ),
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        border: border(GreenLoopColors.cardBorder),
        enabledBorder: border(GreenLoopColors.cardBorder),
        focusedBorder: border(GreenLoopColors.green700),
      ),
    );
  }
}
