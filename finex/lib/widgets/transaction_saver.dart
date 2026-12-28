import 'package:flutter/material.dart';

import '../controllers/dashboard_controller.dart';
import '../core/app_colors.dart';
import '../models/models.dart';
import 'outcome_confirmation_dialog.dart';

/// Menyimpan transaksi dengan pengecekan saldo wallet:
/// -hasil tidak boleh minus;
/// -jika outcome melebihi saldo wallet, minta konfirmasi untuk mengambil
///  kekurangannya dari wallet utama (Main);
/// -jika Main juga tidak mencukupi, transaksi gagal.
///
/// [excludeId] diisi saat mengedit transaksi agar saldo lama tidak dihitung ulang.
/// Mengembalikan `true` jika transaksi berhasil disimpan.
Future<bool> saveTransactionWithBalanceCheck({
  required BuildContext context,
  required DashboardController controller,
  required Transaction transaction,
  String? excludeId,
}) async {
  // Selalu hitung ulang alokasi Main (jangan pakai nilai lama saat edit).
  final candidate = transaction.copyWith(coveredByMain: null);
  final check = controller.checkOutcome(candidate, excludeId: excludeId);

  if (!check.canProceed) {
    if (!context.mounted) return false;
    await showOutcomeFailedDialog(
      context: context,
      reason: check.reason ?? 'Saldo wallet tidak mencukupi.',
    );
    return false;
  }

  int? coveredByMain;
  if (check.needsMainConfirmation) {
    final main = controller.mainWallet;
    if (main == null || !context.mounted) return false;
    final confirmed = await showOutcomeShortfallDialog(
      context: context,
      walletName: transaction.walletName ?? transaction.walletId,
      walletBalance: controller.walletBalance(
        transaction.walletId,
        excludeId: excludeId,
      ),
      amount: transaction.amount,
      shortfall: check.shortfall,
      mainWalletName: main.name,
      mainBalance: controller.walletBalance(main.id, excludeId: excludeId),
    );
    if (!confirmed || !context.mounted) return false;
    coveredByMain = check.shortfall;
  }

  final toSave = candidate.copyWith(coveredByMain: coveredByMain);
  try {
    if (excludeId == null) {
      await controller.addTransaction(toSave);
    } else {
      await controller.updateTransaction(toSave);
    }
    return true;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal menyimpan transaksi.'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
    return false;
  }
}
