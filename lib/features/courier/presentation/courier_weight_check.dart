import 'package:flutter/material.dart';

/// Tanyakan dulu bila berat timbangan cukup jauh di atas estimasi Mitra,
/// karena berat ini langsung menjadi poin. Berat di atas dua kali estimasi
/// tidak ditanyakan: server menolaknya dan menjelaskan batasnya.
Future<bool> confirmPickupWeight(
  BuildContext context, {
  required double weight,
  required double estimate,
}) async {
  final willBeRejected = weight > (estimate + .5) * 2;
  if (weight <= estimate * 1.25 || willBeRejected) return true;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Berat sudah benar?'),
      content: Text(
        'Berat ${_kg(weight)} kg lebih besar dari estimasi ${_kg(estimate)} kg. '
        'Poin Mitra dihitung dari berat ini.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Periksa lagi'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Ya, sudah benar'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

String _kg(double value) => value
    .toStringAsFixed(value == value.roundToDouble() ? 0 : 1)
    .replaceAll('.', ',');
