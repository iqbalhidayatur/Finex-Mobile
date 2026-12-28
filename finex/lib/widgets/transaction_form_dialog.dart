import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_colors.dart';
import '../models/models.dart';

/// Opsi wallet yang selaras dengan data contoh di halaman dashboard/management.
class WalletOption {
  const WalletOption(this.id, this.name);

  WalletOption.fromWallet(Wallet wallet)
      : id = wallet.id,
        name = wallet.name;

  final String id;
  final String name;
}

const defaultWalletOptions = <WalletOption>[
  WalletOption('wallet-main', 'Main'),
  WalletOption('wallet-1', 'Wallet 1'),
  WalletOption('wallet-2', 'Wallet 2'),
  WalletOption('wallet-3', 'Wallet 3'),
];

/// Menampilkan popup form transaksi. Mengembalikan [Transaction] jika disimpan.
Future<Transaction?> showTransactionFormDialog({
  required BuildContext context,
  required TransactionType type,
  List<WalletOption> wallets = defaultWalletOptions,
  Transaction? initialTransaction,
}) {
  return showDialog<Transaction>(
    context: context,
    barrierDismissible: false,
    builder: (_) => TransactionFormDialog(
      type: type,
      wallets: wallets,
      initialTransaction: initialTransaction,
    ),
  );
}

class TransactionFormDialog extends StatefulWidget {
  const TransactionFormDialog({
    super.key,
    required this.type,
    required this.wallets,
    this.initialTransaction,
  });

  final TransactionType type;
  final List<WalletOption> wallets;
  final Transaction? initialTransaction;

  @override
  State<TransactionFormDialog> createState() => _TransactionFormDialogState();
}

class _TransactionFormDialogState extends State<TransactionFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _categoryController = TextEditingController();
  final _noteController = TextEditingController();

  late String _walletId;
  late DateTime _date;
  bool _saving = false;

  late TransactionType _type = widget.initialTransaction?.type ?? widget.type;

  bool get _isEditing => widget.initialTransaction != null;
  bool get _isIncome => _type == TransactionType.income;
  String get _title => _isEditing
      ? (_isIncome ? 'Edit Income' : 'Edit Outcome')
      : (_isIncome ? 'Add Income' : 'Add Outcome');

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTransaction;
    _walletId =
        initial != null && widget.wallets.any((w) => w.id == initial.walletId)
            ? initial.walletId
            : widget.wallets.first.id;
    _date = initial?.date ?? DateTime.now();
    _titleController.text = initial?.title ?? '';
    _amountController.text = initial != null ? '${initial.amount}' : '';
    _categoryController.text = initial?.category ?? '';
    _noteController.text = initial?.note ?? '';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _categoryController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final wallet = widget.wallets.firstWhere(
      (w) => w.id == _walletId,
      orElse: () => widget.wallets.first,
    );
    final amount = int.tryParse(
          _amountController.text.replaceAll(RegExp(r'[^0-9]'), ''),
        ) ??
        0;

    final transaction = Transaction(
      id: widget.initialTransaction?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      title: _titleController.text.trim(),
      amount: amount,
      type: _type,
      walletId: wallet.id,
      walletName: wallet.name,
      date: _date,
      category: _categoryController.text.trim().isEmpty
          ? null
          : _categoryController.text.trim(),
      note: _noteController.text.trim().isEmpty
          ? null
          : _noteController.text.trim(),
    );

    setState(() => _saving = true);
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    Navigator.of(context).pop(transaction);
  }

  @override
  Widget build(BuildContext context) {
    final accent = _isIncome ? AppColors.primary : AppColors.danger;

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
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        _isIncome ? Icons.add_rounded : Icons.remove_rounded,
                        color: accent,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textDark,
                            ),
                          ),
                          Text(
                            _isIncome
                                ? 'Catat pemasukan baru'
                                : 'Catat pengeluaran baru',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textGrey,
                            ),
                          ),
                        ],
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
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _TypeChoice(
                        label: 'Income',
                        selected: _isIncome,
                        color: AppColors.primary,
                        onTap: () =>
                            setState(() => _type = TransactionType.income),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TypeChoice(
                        label: 'Outcome',
                        selected: !_isIncome,
                        color: AppColors.danger,
                        onTap: () =>
                            setState(() => _type = TransactionType.expense),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const _Label('Title'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  decoration: _input(hint: 'Contoh: Gaji / Makan siang'),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? 'Judul transaksi wajib diisi'
                      : null,
                ),
                const SizedBox(height: 14),
                const _Label('Amount (Rp)'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.next,
                  decoration: _input(hint: '0'),
                  validator: (v) {
                    final value = int.tryParse(v ?? '');
                    if (value == null || value <= 0) {
                      return 'Masukkan nominal lebih dari 0';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                const _Label('Wallet'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _walletId,
                  decoration: _input(),
                  items: widget.wallets
                      .map(
                        (w) => DropdownMenuItem<String>(
                          value: w.id,
                          child: Text(w.name),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _walletId = v!),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(child: _Label('Date')),
                    GestureDetector(
                      onTap: _pickDate,
                      child: Row(
                        children: [
                          Text(
                            '${_date.day}/${_date.month}/${_date.year}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.calendar_today_outlined,
                              size: 16, color: AppColors.primary),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const _Label('Category (opsional)'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _categoryController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: _input(hint: 'Contoh: Gaji, Makan, Transport'),
                ),
                const SizedBox(height: 14),
                const _Label('Note (opsional)'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _noteController,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: _input(hint: 'Catatan tambahan'),
                  maxLines: 2,
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      _isEditing
                          ? 'Save Changes'
                          : (_isIncome ? 'Save Income' : 'Save Outcome'),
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

class _TypeChoice extends StatelessWidget {
  const _TypeChoice({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? color : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textGrey,
          ),
        ),
      ),
    );
  }
}
