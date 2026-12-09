import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/gl_components.dart';
import '../../../../core/widgets/greenloop_widgets.dart';
import '../../../../shared/theme/greenloop_theme.dart';
import '../../data/reward_service.dart';
import '../../state/reward_controller.dart';
import 'reward_common.dart';

/// Validasi kode voucher di perangkat sebelum dikirim ke server.
String? validateVoucherCode(String? value) {
  final code = (value ?? '').trim().toUpperCase();
  if (code.isEmpty) return 'Masukkan kode voucher.';
  if (!code.startsWith('GLV-')) return 'Kode voucher diawali "GLV-".';
  if (!voucherCodePattern.hasMatch(code)) {
    return 'Setelah "GLV-" isi 8–12 huruf atau angka.';
  }
  return null;
}

/// Ubah ketikan jadi huruf besar dan buang karakter selain huruf, angka, "-".
class _VoucherCodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.toUpperCase().replaceAll(
      RegExp(r'[^A-Z0-9-]'),
      '',
    );
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Jeda setelah berhenti mengetik sebelum kode dicek otomatis ke server.
const voucherAutoCheckDelay = Duration(milliseconds: 500);

/// Form "Cek kode voucher": validasi format langsung saat mengetik. Begitu
/// format benar dan pengguna berhenti mengetik [voucherAutoCheckDelay], kode
/// dicek otomatis ke server (debounce); tombol tetap bisa dipakai manual.
class VoucherCheckSheet extends StatefulWidget {
  const VoucherCheckSheet({required this.onCheck, super.key});

  final Future<VoucherCheckOutcome> Function(String code) onCheck;

  @override
  State<VoucherCheckSheet> createState() => _VoucherCheckSheetState();
}

class _VoucherCheckSheetState extends State<VoucherCheckSheet> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _checking = false;
  String? _serverError;
  VoucherCheckResult? _result;
  Timer? _debounce;

  /// Nomor permintaan terakhir; jawaban permintaan lama diabaikan.
  int _request = 0;

  /// Kode yang terakhir dicek, agar kode yang sama tidak dicek ulang.
  String? _checkedCode;

  bool get _valid => validateVoucherCode(_code.text) == null;

  @override
  void dispose() {
    _debounce?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    setState(() {
      _serverError = null;
      _result = null;
      _checkedCode = null;
      _checking = false;
      _request++; // jawaban untuk kode sebelumnya sudah tidak relevan
    });
    if (validateVoucherCode(value) == null) {
      _debounce = Timer(voucherAutoCheckDelay, () => _check(auto: true));
    }
  }

  Future<void> _submit() => _check(auto: false);

  Future<void> _check({required bool auto}) async {
    _debounce?.cancel();
    final code = _code.text.trim().toUpperCase();
    // Cek otomatis tidak mengulang kode yang sama; tombol manual selalu boleh
    // (mis. mencoba lagi setelah koneksi putus).
    if (_checking || (auto && code == _checkedCode)) return;
    if (auto ? !_valid : !(_formKey.currentState?.validate() ?? false)) return;
    // Cek otomatis tidak menutup keyboard agar pengguna bisa lanjut mengetik.
    if (!auto) FocusScope.of(context).unfocus();
    final request = ++_request;
    setState(() {
      _checking = true;
      _serverError = null;
      _result = null;
    });
    final outcome = await widget.onCheck(code);
    if (!mounted || request != _request) return;
    setState(() {
      _checking = false;
      _checkedCode = code;
      _result = outcome.result;
      _serverError = outcome.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      // Naik mengikuti keyboard supaya kolom dan tombol tidak tertutup.
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + keyboard),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const RewardSheetHandle(),
                const SizedBox(height: 14),
                Text(
                  'Cek Kode Voucher',
                  style: rewardText(
                    18,
                    FontWeight.w700,
                    color: GreenLoopColors.green900,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pastikan voucher masih aktif sebelum dipakai di checkout. '
                  'Mengecek tidak memakai voucher.',
                  style: rewardText(
                    12,
                    FontWeight.w400,
                    color: GreenLoopColors.textMuted,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('voucher-code-field'),
                  controller: _code,
                  autofocus: true,
                  maxLength: 16,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.done,
                  inputFormatters: [_VoucherCodeFormatter()],
                  validator: validateVoucherCode,
                  onChanged: _onChanged,
                  onFieldSubmitted: (_) => _submit(),
                  style: rewardText(15, FontWeight.w600),
                  decoration: InputDecoration(
                    labelText: 'Kode voucher',
                    hintText: 'GLV-XXXXXXXXXXXX',
                    errorText: _serverError,
                    errorMaxLines: 3,
                    prefixIcon: const Icon(LucideIcons.ticket, size: 18),
                    suffixIcon: _checking
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: SizedBox(
                              key: Key('voucher-auto-checking'),
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                if (_result case final result?) ...[
                  const SizedBox(height: 4),
                  _CheckResultCard(result: result),
                ],
                const SizedBox(height: 14),
                GreenLoopButton(
                  key: const Key('voucher-check-submit'),
                  label: 'Cek Voucher',
                  isLoading: _checking,
                  onPressed: _valid && !_checking ? _submit : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckResultCard extends StatelessWidget {
  const _CheckResultCard({required this.result});

  final VoucherCheckResult result;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = switch (result.status) {
      'active' => ('Aktif', GLTone.green),
      'used' => ('Terpakai', GLTone.neutral),
      _ => ('Kedaluwarsa', GLTone.red),
    };
    final voucher = result.voucher;
    final expiresAt = voucher.expiresAt;
    return Container(
      key: const Key('voucher-check-result'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: result.isActive
            ? GreenLoopColors.green100
            : GreenLoopColors.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  voucherDisplayLabel(voucher.title, voucher.valueLabel),
                  style: rewardText(
                    14,
                    FontWeight.w700,
                    color: GreenLoopColors.green900,
                  ),
                ),
              ),
              GLStatusBadge(label: label, tone: tone, fontSize: 11),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              result.message,
              if (expiresAt != null && result.isActive)
                'Berlaku s.d. ${formatShortDate(expiresAt, withYear: true)}.',
            ].join(' '),
            style: rewardText(12, FontWeight.w400, height: 1.45),
          ),
        ],
      ),
    );
  }
}
