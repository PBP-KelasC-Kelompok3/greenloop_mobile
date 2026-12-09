import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../services/auth_service.dart';
import 'auth_pages.dart' show WelcomePage;

/// Destructive account-deactivation action shared by the role profile pages.
class DeleteAccountAction extends StatelessWidget {
  const DeleteAccountAction({
    required this.authService,
    this.foregroundColor = const Color(0xFFB3261E),
    this.outlined = false,
    super.key,
  });

  final AuthService authService;
  final Color foregroundColor;
  final bool outlined;

  Future<void> _openDialog(BuildContext context) async {
    final result = await showDialog<AccountDeactivationResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteAccountDialog(authService: authService),
    );
    if (result == null || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) =>
            WelcomePage(authService: authService, skipSessionCheck: true),
      ),
      (_) => false,
    );
    messenger.showSnackBar(SnackBar(content: Text(_successMessage(result))));
  }

  String _successMessage(AccountDeactivationResult result) {
    if (result.storageError != null) {
      return 'Akun dinonaktifkan, tetapi sesi tersimpan gagal dibersihkan.';
    }
    return 'Akun berhasil dinonaktifkan.';
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: outlined
        ? OutlinedButton.icon(
            key: const Key('delete-account-button'),
            onPressed: () => _openDialog(context),
            icon: const Icon(Icons.person_remove_outlined),
            label: const Text('Hapus Akun'),
            style: OutlinedButton.styleFrom(
              foregroundColor: foregroundColor,
              side: BorderSide(color: foregroundColor),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          )
        : TextButton.icon(
            key: const Key('delete-account-button'),
            onPressed: () => _openDialog(context),
            icon: const Icon(Icons.person_remove_outlined),
            label: const Text('Hapus Akun'),
            style: TextButton.styleFrom(
              foregroundColor: foregroundColor,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
  );
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.authService});

  final AuthService authService;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _passwordController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _error = 'Masukkan kata sandi saat ini.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await widget.authService.deleteAccount(password: password);
      if (mounted) Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = _errorMessage(error);
      });
    } finally {
      _passwordController.clear();
    }
  }

  String _errorMessage(Object error) {
    if (error is ApiException) {
      if (error.statusCode == 0) {
        return 'Koneksi bermasalah. Akun belum tentu dinonaktifkan; periksa '
            'status sesi sebelum mencoba lagi.';
      }
      return error.message;
    }
    return 'Koneksi bermasalah. Akun belum tentu dinonaktifkan; periksa '
        'status sesi sebelum mencoba lagi.';
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_submitting,
    child: AlertDialog(
      constraints: const BoxConstraints(maxWidth: 480),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: const Text('Nonaktifkan akun?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Akun akan dinonaktifkan dan kamu tidak dapat login kembali. '
              'Riwayat transaksi dan aktivitas tetap disimpan.',
            ),
            const SizedBox(height: 18),
            TextField(
              key: const Key('delete-account-password'),
              controller: _passwordController,
              obscureText: true,
              enabled: !_submitting,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: _submitting ? null : (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Kata sandi saat ini',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                key: const Key('delete-account-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('delete-account-submit'),
          onPressed: _submitting ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFB3261E),
          ),
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Nonaktifkan akun'),
        ),
      ],
    ),
  );
}
