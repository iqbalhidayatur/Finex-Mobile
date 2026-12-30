import 'package:flutter/material.dart';

import '../controllers/dashboard_controller.dart';
import '../core/app_colors.dart';
import '../core/currency_formatter.dart';
import '../data/transaction_excel_export.dart';
import '../models/models.dart';
import '../widgets/transaction_form_dialog.dart';
import '../widgets/transaction_saver.dart';

enum _SortOption {
  newest('Newer to Latest'),
  oldest('Oldest to Newer'),
  bigToSmall('Big to Small'),
  smallToBig('Small to Big');

  const _SortOption(this.label);
  final String label;
}

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  late final DashboardController _controller = DashboardController.shared;
  final _searchController = TextEditingController();

  static const _pageSize = 15;

  String _search = '';
  String? _selectedWalletId;
  _SortOption _sort = _SortOption.newest;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _controller.ensureInitialized();
    _searchController.addListener(() {
      setState(() {
        _search = _searchController.text.trim().toLowerCase();
        _currentPage = 0;
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Transaction> get _visibleTransactions {
    var list = _controller.transactions.where((t) {
      if (_selectedWalletId != null && t.walletId != _selectedWalletId) {
        return false;
      }
      if (_search.isEmpty) return true;
      final haystack = [
        t.title,
        t.walletName ?? t.walletId,
        t.category ?? '',
        t.note ?? '',
        '${t.amount}',
        t.isIncome ? 'income' : 'outcome',
      ].join(' ').toLowerCase();
      return haystack.contains(_search);
    }).toList();

    switch (_sort) {
      case _SortOption.newest:
        list.sort((a, b) => b.date.compareTo(a.date));
      case _SortOption.oldest:
        list.sort((a, b) => a.date.compareTo(b.date));
      case _SortOption.bigToSmall:
        list.sort((a, b) => b.amount.compareTo(a.amount));
      case _SortOption.smallToBig:
        list.sort((a, b) => a.amount.compareTo(b.amount));
    }
    return list;
  }

  List<WalletOption> get _walletOptions {
    final wallets = _controller.wallets.map(WalletOption.fromWallet).toList();
    return wallets.isEmpty ? defaultWalletOptions : wallets;
  }

  Future<void> _editTransaction(Transaction transaction) async {
    final updated = await showTransactionFormDialog(
      context: context,
      type: transaction.type,
      wallets: _walletOptions,
      initialTransaction: transaction,
    );
    if (updated == null || !mounted) return;

    final saved = await saveTransactionWithBalanceCheck(
      context: context,
      controller: _controller,
      transaction: updated,
      excludeId: transaction.id,
    );
    if (!saved || !mounted) return;
    _toast('Transaksi diperbarui.');
  }

  Future<void> _confirmDelete(Transaction transaction) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Hapus Transaksi?',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Yakin ingin menghapus "${transaction.title}" (${formatRupiah(transaction.amount)})?',
          style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await _controller.deleteTransaction(transaction.id);
      if (!mounted) return;
      _toast('Transaksi dihapus.');
    } catch (_) {
      if (!mounted) return;
      _toast('Gagal menghapus transaksi.');
    }
  }

  Future<void> _exportExcel() async {
    final rows = _visibleTransactions;
    if (rows.isEmpty) {
      _toast('Tidak ada data untuk diexport.');
      return;
    }
    try {
      final savedPath = await exportTransactionsToExcel(rows);
      if (!mounted) return;
      _toast('Berhasil export ${rows.length} transaksi ke: $savedPath');
    } catch (e) {
      if (!mounted) return;
      _toast('Gagal export Excel: $e');
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => Container(
        color: AppColors.reportBg(context),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Report',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: AppColors.onSurface(context),
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'See All of your Reports here',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.subtext(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _buildSearchRow(),
              const SizedBox(height: 14),
              _buildControls(),
              const SizedBox(height: 14),
              _buildTable(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchRow() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.surface(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder(context)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      hintText: 'Search report...',
                      hintStyle:
                          TextStyle(fontSize: 13, color: AppColors.textLight),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.onSurface(context),
                    ),
                  ),
                ),
                if (_search.isNotEmpty)
                  InkWell(
                    onTap: _searchController.clear,
                    child: const Icon(Icons.close_rounded,
                        size: 18, color: AppColors.textLight),
                  )
                else
                  const Icon(Icons.search_rounded,
                      size: 20, color: AppColors.textLight),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        _SquareButton(
          icon: Icons.filter_alt_outlined,
          tooltip: 'Filter wallet',
          onTap: _showWalletFilterSheet,
        ),
        const SizedBox(width: 10),
        _SquareButton(
          icon: Icons.file_download_outlined,
          tooltip: 'Export Excel',
          onTap: _exportExcel,
        ),
      ],
    );
  }

  Widget _buildControls() {
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChip(
                  label: 'All',
                  selected: _selectedWalletId == null,
                  onTap: () => setState(() {
                    _selectedWalletId = null;
                    _currentPage = 0;
                  }),
                ),
                ..._controller.wallets.map(
                  (w) => _FilterChip(
                    label: w.name,
                    selected: _selectedWalletId == w.id,
                    onTap: () => setState(() {
                      _selectedWalletId = w.id;
                      _currentPage = 0;
                    }),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        PopupMenuButton<_SortOption>(
          onSelected: (option) => setState(() {
            _sort = option;
            _currentPage = 0;
          }),
          itemBuilder: (context) => _SortOption.values
              .map(
                (o) => PopupMenuItem<_SortOption>(
                  value: o,
                  child: Text(
                    o.label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                          o == _sort ? FontWeight.w800 : FontWeight.w500,
                      color:
                          o == _sort ? AppColors.primary : AppColors.textDark,
                    ),
                  ),
                ),
              )
              .toList(growable: false),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.surface(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder(context)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.swap_vert_rounded,
                    size: 15, color: AppColors.subtext(context)),
                const SizedBox(width: 4),
                Text(
                  _sort.label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface(context),
                  ),
                ),
                Icon(Icons.keyboard_arrow_down_rounded,
                    size: 15, color: AppColors.subtext(context)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showWalletFilterSheet() async {
    final picked = await showModalBottomSheet<String?>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                'Filter Wallet',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            ListTile(
              title: const Text('All Wallets'),
              leading:
                  const Icon(Icons.wallet_rounded, color: AppColors.primary),
              selected: _selectedWalletId == null,
              onTap: () {
                Navigator.of(sheetContext).pop(null);
                setState(() {
                  _selectedWalletId = null;
                  _currentPage = 0;
                });
              },
            ),
            ..._controller.wallets.map(
              (w) => ListTile(
                title: Text(w.name),
                leading: const Icon(Icons.credit_card_rounded,
                    color: AppColors.textGrey),
                selected: _selectedWalletId == w.id,
                onTap: () {
                  Navigator.of(sheetContext).pop(w.id);
                  setState(() {
                    _selectedWalletId = w.id;
                    _currentPage = 0;
                  });
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedWalletId = picked;
        _currentPage = 0;
      });
    }
  }

  Widget _buildTable() {
    final rows = _visibleTransactions;
    final totalPages = rows.isEmpty ? 1 : (rows.length / _pageSize).ceil();
    final safePage = _currentPage.clamp(0, totalPages - 1);
    final start = safePage * _pageSize;
    final end = (start + _pageSize).clamp(0, rows.length);
    final pageRows =
        rows.isEmpty ? const <Transaction>[] : rows.sublist(start, end);

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 12, 14),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Column(
        children: [
          const Row(
            children: [
              Expanded(flex: 5, child: _HeaderText('AMOUNT')),
              Expanded(flex: 3, child: _HeaderText('BALANCES')),
              Expanded(
                flex: 3,
                child: _HeaderText('DATE', align: TextAlign.right),
              ),
              SizedBox(width: 64),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, thickness: 1, color: AppColors.cardBorder(context)),
          if (pageRows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(
                child: Text(
                  'Belum ada transaksi yang cocok.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textGrey),
                ),
              ),
            )
          else
            ...pageRows.asMap().entries.map((e) {
              final isLast = e.key == pageRows.length - 1;
              return _ReportRow(
                transaction: e.value,
                showDivider: !isLast,
                onEdit: () => _editTransaction(e.value),
                onDelete: () => _confirmDelete(e.value),
              );
            }),
          const SizedBox(height: 12),
          _PaginationBar(
            totalItems: rows.length,
            startIndex: start,
            endIndex: end,
            currentPage: safePage,
            totalPages: totalPages,
            onPageChanged: (page) => setState(() => _currentPage = page),
          ),
        ],
      ),
    );
  }
}

class _PaginationBar extends StatelessWidget {
  const _PaginationBar({
    required this.totalItems,
    required this.startIndex,
    required this.endIndex,
    required this.currentPage,
    required this.totalPages,
    required this.onPageChanged,
  });

  final int totalItems;
  final int startIndex;
  final int endIndex;
  final int currentPage;
  final int totalPages;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    final summary = totalItems == 0
        ? '0 transaksi'
        : 'Menampilkan ${startIndex + 1}–$endIndex dari $totalItems';

    return Row(
      children: [
        Expanded(
          child: Text(
            summary,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: AppColors.textLight),
          ),
        ),
        if (totalPages > 1) ...[
          _PageNavButton(
            icon: Icons.chevron_left_rounded,
            enabled: currentPage > 0,
            onTap: () => onPageChanged(currentPage - 1),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'Hal ${currentPage + 1} / $totalPages',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.onSurface(context),
              ),
            ),
          ),
          _PageNavButton(
            icon: Icons.chevron_right_rounded,
            enabled: currentPage < totalPages - 1,
            onTap: () => onPageChanged(currentPage + 1),
          ),
        ],
      ],
    );
  }
}

class _PageNavButton extends StatelessWidget {
  const _PageNavButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? AppColors.scaffoldBg(context) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: enabled
                ? AppColors.cardBorder(context)
                : AppColors.cardBorder(context).withValues(alpha: 0.4),
          ),
        ),
        child: Icon(
          icon,
          size: 18,
          color: enabled ? AppColors.onSurface(context) : AppColors.textLight,
        ),
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.surface(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.cardBorder(context)),
        ),
        child: Icon(icon, size: 20, color: AppColors.onSurface(context)),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surface(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : AppColors.cardBorder(context),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? Colors.white : AppColors.onSurface(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderText extends StatelessWidget {
  const _HeaderText(this.text, {this.align = TextAlign.left});
  final String text;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: align,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: AppColors.textLight,
      ),
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({
    required this.transaction,
    required this.showDivider,
    required this.onEdit,
    required this.onDelete,
  });

  final Transaction transaction;
  final bool showDivider;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final color = transaction.isIncome ? AppColors.primary : AppColors.danger;
    final date =
        '${transaction.date.day}/${transaction.date.month}/${transaction.date.year}';

    return Container(
      constraints: const BoxConstraints(minHeight: 62),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: showDivider
            ? Border(bottom: BorderSide(color: AppColors.cardBorder(context)))
            : null,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Row(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        transaction.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.onSurface(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatRupiah(transaction.signedAmount),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.walletName ?? transaction.walletId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(fontSize: 12, color: AppColors.textGrey),
                ),
                if ((transaction.coveredByMain ?? 0) > 0)
                  Text(
                    'Main −${formatRupiah(transaction.coveredByMain!)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              date,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey),
            ),
          ),
          SizedBox(
            width: 64,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  onPressed: onEdit,
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined,
                      size: 18, color: AppColors.textGrey),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints.tightFor(width: 30, height: 30),
                  splashRadius: 18,
                ),
                IconButton(
                  onPressed: onDelete,
                  tooltip: 'Hapus',
                  icon: const Icon(Icons.delete_outline_rounded,
                      size: 18, color: AppColors.danger),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints.tightFor(width: 30, height: 30),
                  splashRadius: 18,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
