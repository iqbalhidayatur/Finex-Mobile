import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_colors.dart';
import '../data/receipt_ocr_service.dart';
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
  late bool _useLiveDate;
  Timer? _liveTimer;
  bool _saving = false;
  bool _scanning = false;
  Uint8List? _receiptBytes;
  ReceiptScanResult? _scanResult;
  Set<String> _lowConfidenceFields = const <String>{};
  String? _ocrRawText;
  String? _ocrStatus;
  bool _showRawText = false;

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
    _useLiveDate = initial == null;
    if (_useLiveDate) {
      _liveTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _useLiveDate) {
          setState(() => _date = DateTime.now());
        }
      });
    }
    _titleController.text = initial?.title ?? '';
    _amountController.text = initial != null ? '${initial.amount}' : '';
    _categoryController.text = initial?.category ?? '';
    _noteController.text = initial?.note ?? '';
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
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
      setState(() {
        _useLiveDate = false;
        _date = picked;
      });
    }
  }

  void _resetToLiveDate() {
    setState(() {
      _useLiveDate = true;
      _date = DateTime.now();
    });
    _liveTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _useLiveDate) {
        setState(() => _date = DateTime.now());
      }
    });
  }

  String _formatDateLabel(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    final hour = d.hour.toString().padLeft(2, '0');
    final minute = d.minute.toString().padLeft(2, '0');
    if (_useLiveDate) {
      final second = d.second.toString().padLeft(2, '0');
      return '$day/$month/${d.year} • $hour:$minute:$second';
    }
    return '$day/$month/${d.year}';
  }

  Future<void> _scanFromSource({required bool useCamera}) async {
    if (_scanning) return;
    try {
      final image = await pickReceiptImage(useCamera: useCamera);
      if (image == null || !mounted) return;

      setState(() {
        _scanning = true;
        _receiptBytes = image.bytes;
        _scanResult = null;
        _lowConfidenceFields = const <String>{};
        _ocrStatus = null;
        _ocrRawText = null;
      });

      final result = await scanReceipt(image);
      if (!mounted) return;

      setState(() {
        _scanning = false;
        _scanResult = result;
        _lowConfidenceFields = Set<String>.from(result.lowConfidenceFields);
        _ocrRawText = result.rawText.trim();
        if (result.title != null && result.title!.isNotEmpty) {
          _titleController.text = result.title!;
        }
        if (result.amount != null && result.amount! > 0) {
          _amountController.text = '${result.amount}';
        }
        if (result.category != null && result.category!.isNotEmpty) {
          _categoryController.text = result.category!;
        }
        if (_noteController.text.trim().isEmpty) {
          _noteController.text = result.items.isNotEmpty
              ? 'Hasil scan bon OCR (${result.items.length} item)'
              : 'Hasil scan bon OCR';
        }
        _ocrStatus = result.hasAnyField
            ? 'Data bon terisi otomatis (${result.confidence.toStringAsFixed(0)}%). Periksa & validasi sebelum menyimpan.'
            : 'Teks bon terbaca, silakan lengkapi field secara manual.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _ocrStatus = 'Gagal membaca bon: $e';
      });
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
      date: _useLiveDate ? DateTime.now() : _date,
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
      backgroundColor: AppColors.surface(context),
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
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.onSurface(context),
                            ),
                          ),
                          Text(
                            _isIncome
                                ? 'Catat pemasukan baru'
                                : 'Catat pengeluaran baru',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.subtext(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close_rounded,
                          size: 20, color: AppColors.subtext(context)),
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
                const SizedBox(height: 14),
                _buildOcrSection(accent),
                const SizedBox(height: 16),
                _FieldHeader(
                  label: 'Title',
                  lowConfidence: _lowConfidenceFields.contains('title'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) {
                    if (_lowConfidenceFields.contains('title')) {
                      setState(() => _lowConfidenceFields.remove('title'));
                    }
                  },
                  decoration: _input(
                    hint: 'Contoh: Gaji / Makan siang',
                    warn: _lowConfidenceFields.contains('title'),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? 'Judul transaksi wajib diisi'
                      : null,
                ),
                const SizedBox(height: 14),
                _FieldHeader(
                  label: 'Amount (Rp)',
                  lowConfidence: _lowConfidenceFields.contains('amount'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.next,
                  onChanged: (_) {
                    if (_lowConfidenceFields.contains('amount')) {
                      setState(() => _lowConfidenceFields.remove('amount'));
                    }
                  },
                  decoration: _input(
                    hint: '0',
                    warn: _lowConfidenceFields.contains('amount'),
                  ),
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
                    if (_useLiveDate)
                      Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'LIVE',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      )
                    else
                      GestureDetector(
                        onTap: _resetToLiveDate,
                        child: Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.scaffoldBg(context),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: AppColors.cardBorder(context)),
                          ),
                          child: const Text(
                            'Gunakan Live',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    GestureDetector(
                      onTap: _pickDate,
                      child: Row(
                        children: [
                          Text(
                            _formatDateLabel(_date),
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

  Widget _buildOcrSection(Color accent) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.scaffoldBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.document_scanner_outlined, size: 17, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Scan Bon / Struk (OCR)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface(context),
                  ),
                ),
              ),
              if (_scanResult != null)
                GestureDetector(
                  onTap: () => setState(() => _showRawText = !_showRawText),
                  child: Text(
                    _showRawText ? 'Tutup Detail' : 'Lihat Detail OCR',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _scanning ? null : () => _scanFromSource(useCamera: true),
                  icon: const Icon(Icons.photo_camera_outlined, size: 16),
                  label: const Text(
                    'Ambil Foto',
                    style:
                        TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.onSurface(context),
                    side: BorderSide(color: AppColors.cardBorder(context)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _scanning
                      ? null
                      : () => _scanFromSource(useCamera: false),
                  icon: const Icon(Icons.photo_library_outlined, size: 16),
                  label: const Text(
                    'Pilih Foto',
                    style:
                        TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.onSurface(context),
                    side: BorderSide(color: AppColors.cardBorder(context)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_scanning) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child:
                      CircularProgressIndicator(strokeWidth: 2, color: accent),
                ),
                const SizedBox(width: 8),
                Text(
                  'Membaca teks bon...',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.subtext(context),
                  ),
                ),
              ],
            ),
          ],
          if (_receiptBytes != null && !_scanning) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    _receiptBytes!,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _ocrStatus ?? '',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.subtext(context),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (_showRawText && _scanResult != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 140),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.cardBorder(context)),
              ),
              child: SingleChildScrollView(
                child: Text(
                  '${_scanResult!.usedConfig}\n'
                  'JSON:\n${const JsonEncoder.withIndent('  ').convert(_scanResult!.toJson())}\n\n'
                  'Teks OCR:\n${_ocrRawText ?? ''}',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.subtext(context),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _input({String? hint, bool warn = false}) {
    final borderColor = warn ? const Color(0xFFF59E0B) : AppColors.border;
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: AppColors.textLight),
      filled: true,
      fillColor: AppColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor, width: warn ? 1.3 : 1),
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

class _FieldHeader extends StatelessWidget {
  const _FieldHeader({
    required this.label,
    required this.lowConfidence,
  });

  final String label;
  final bool lowConfidence;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _Label(label)),
        if (lowConfidence)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'Perlu dicek',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Color(0xFFB45309),
              ),
            ),
          ),
      ],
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
