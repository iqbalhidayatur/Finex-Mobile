import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/currency_formatter.dart';

/// Konfirmasi saat saldo wallet tujuan kurang dan kekurangan akan
/// diambil dari wallet utama (Main).
Future<bool> showOutcomeShortfallDialog({
  required BuildContext context,
  required String walletName,
  required int walletBalance,
  required int amount,
  required int shortfall,
  required String mainWalletName,
  required int mainBalance,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Saldo Wallet Tidak Cukup',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Outcome ${formatRupiah(amount)} melebihi saldo $walletName (${formatRupiah(walletBalance)}).',
            style: const TextStyle(fontSize: 13, color: AppColors.textDark),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kekurangan: ${formatRupiah(shortfall)}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.danger,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Akan diambil dari $mainWalletName (tersedia ${formatRupiah(mainBalance)}).',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textGrey,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: const Text('Kurangi dari Main'),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Notifikasi saat transaksi tidak bisa disimpan karena wallet utama punya
/// saldo yang tidak mencukupi.
Future<void> showOutcomeFailedDialog({
  required BuildContext context,
  required String reason,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 22),
          SizedBox(width: 8),
          Text(
            'Transaksi Gagal',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ],
      ),
      content: Text(
        reason,
        style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: Colors.white,
          ),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
