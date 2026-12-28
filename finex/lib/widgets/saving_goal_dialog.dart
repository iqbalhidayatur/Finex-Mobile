import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_colors.dart';
import '../core/currency_formatter.dart';
import '../models/models.dart';

enum SavingGoalDialogMode { editTarget, addSaving, createGoal }

/// Popup untuk edit nominal target, input saving, atau buat goal baru.
/// Mengembalikan map `{'amount': int, 'title': String?}` jika disimpan.
Future<Map<String, dynamic>?> showSavingGoalDialog({
  required BuildContext context,
  required SavingGoalDialogMode mode,
  SavingGoal? goal,
}) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    barrierDismissible: false,
    builder: (_) => SavingGoalDialog(mode: mode, goal: goal),
  );
}

class SavingGoalDialog extends StatefulWidget {
  const SavingGoalDialog({
    super.key,
    required this.mode,
    this.goal,
  });

  final SavingGoalDialogMode mode;
  final SavingGoal? goal;

  @override
  State<SavingGoalDialog> createState() => _SavingGoalDialogState();
}

class _SavingGoalDialogState extends State<SavingGoalDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();

  String get _title {
    switch (widget.mode) {
      case SavingGoalDialogMode.editTarget:
        return 'Edit Nominal Target';
      case SavingGoalDialogMode.addSaving:
        return 'Input Saving';
      case SavingGoalDialogMode.createGoal:
        return 'Buat Saving Goal';
    }
  }

  String get _amountLabel {
    return widget.mode == SavingGoalDialogMode.addSaving
        ? 'Nominal Saving (Rp)'
        : 'Target Nominal (Rp)';
  }

  @override
  void initState() {
    super.initState();
    if (widget.mode == SavingGoalDialogMode.editTarget) {
      _titleController.text = widget.goal?.title ?? '';
      _amountController.text = '${widget.goal?.targetAmount ?? 0}';
    } else if (widget.mode == SavingGoalDialogMode.createGoal) {
      _titleController.text = 'Saving Goals';
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final amount = int.tryParse(_amountController.text) ?? 0;
    Navigator.of(context).pop({
      'amount': amount,
      'title': _titleController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.savings_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded,
                          size: 20, color: AppColors.textGrey),
                      splashRadius: 20,
                    ),
                  ],
                ),
                if (widget.mode == SavingGoalDialogMode.addSaving &&
                    widget.goal != null) ...[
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
                          widget.goal!.title,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tersimpan ${formatRupiah(widget.goal!.savedAmount)} • Sisa ${formatRupiah(widget.goal!.remaining)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (widget.mode != SavingGoalDialogMode.addSaving) ...[
                  const SizedBox(height: 18),
                  const _Label('Nama Goal'),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    decoration: _input(hint: 'Contoh: Saving Goals'),
                    validator: (v) => (v ?? '').trim().isEmpty
                        ? 'Nama goal wajib diisi'
                        : null,
                  ),
                ],
                const SizedBox(height: 16),
                _Label(_amountLabel),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: _input(hint: '0'),
                  validator: (v) {
                    final value = int.tryParse(v ?? '');
                    if (value == null || value <= 0) {
                      return 'Masukkan nominal lebih dari 0';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      widget.mode == SavingGoalDialogMode.addSaving
                          ? 'Simpan Saving'
                          : 'Simpan Nominal',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _input({String? hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: AppColors.textLight),
      filled: true,
      fillColor: AppColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.4),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: AppColors.textDark,
      ),
    );
  }
}
