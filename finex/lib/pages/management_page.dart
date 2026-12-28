import 'package:flutter/material.dart';

import '../controllers/dashboard_controller.dart';
import '../core/app_colors.dart';
import '../core/currency_formatter.dart';
import '../models/models.dart';
import '../widgets/wallet_form_dialog.dart';

enum _WalletSort {
  categoryAsc('Category A–Z'),
  categoryDesc('Category Z–A'),
  nameAsc('Name A–Z');

  const _WalletSort(this.label);
  final String label;
}

class ManagementPage extends StatefulWidget {
  const ManagementPage({super.key});

  @override
  State<ManagementPage> createState() => _ManagementPageState();
}

class _ManagementPageState extends State<ManagementPage> {
  late final DashboardController _controller = DashboardController.shared;
  final _searchController = TextEditingController();

  String _search = '';
  WalletType? _selectedType;
  _WalletSort _sort = _WalletSort.categoryAsc;

  static const _softShadow = [
    BoxShadow(
      color: Color(0x0F0F172A),
      blurRadius: 14,
      offset: Offset(0, 4),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _controller.ensureInitialized();
    _searchController.addListener(() {
      setState(() => _search = _searchController.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Wallet> get _visibleWallets {
    var list = _controller.wallets.where((w) {
      if (_selectedType != null && w.type != _selectedType) return false;
      if (_search.isEmpty) return true;
      return '${w.name} ${w.type.label}'.toLowerCase().contains(_search);
    }).toList();

    switch (_sort) {
      case _WalletSort.categoryAsc:
        list.sort((a, b) => a.type.label.compareTo(b.type.label));
      case _WalletSort.categoryDesc:
        list.sort((a, b) => b.type.label.compareTo(a.type.label));
      case _WalletSort.nameAsc:
        list.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    return list;
  }

  Future<void> _openWalletForm({Wallet? initial}) async {
    final result =
        await showWalletFormDialog(context: context, initial: initial);
    if (result == null || !mounted) return;

    try {
      if (initial == null) {
        await _controller.addWallet(
          name: result.name,
          type: result.type,
        );
      } else {
        await _controller.updateWallet(
          initial.id,
          name: result.name,
          type: result.type,
        );
      }
      if (!mounted) return;
      _toast(initial == null ? 'Wallet ditambahkan.' : 'Wallet diperbarui.');
    } catch (_) {
      if (!mounted) return;
      _toast('Gagal menyimpan wallet.');
    }
  }

  Future<void> _confirmDelete(Wallet wallet) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Hapus Wallet?',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Yakin ingin menghapus "${wallet.name}"? Riwayat transaksi yang terkait tetap tersimpan di Report.',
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
      await _controller.deleteWallet(wallet.id);
      if (!mounted) return;
      _toast('Wallet dihapus.');
    } catch (_) {
      if (!mounted) return;
      _toast('Gagal menghapus wallet.');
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
      builder: (context, _) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Management',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.onSurface(context),
                height: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'See All of your Pocket here',
              style:
                  TextStyle(fontSize: 12.5, color: AppColors.subtext(context)),
            ),
            const SizedBox(height: 18),
            _buildSearch(),
            const SizedBox(height: 18),
            _buildTabs(),
            const SizedBox(height: 18),
            _buildGrid(),
          ],
        ),
      ),
    );
  }

  Widget _buildSearch() {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder(context)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0F172A),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search...',
                hintStyle:
                    TextStyle(fontSize: 13.5, color: AppColors.textLight),
                border: InputBorder.none,
                isDense: true,
              ),
              style: TextStyle(
                  fontSize: 13.5, color: AppColors.onSurface(context)),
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
                size: 22, color: AppColors.textLight),
        ],
      ),
    );
  }

  Widget _buildTabs() {
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _TabChip(
                  label: 'All',
                  selected: _selectedType == null,
                  onTap: () => setState(() => _selectedType = null),
                ),
                ...WalletType.values.map(
                  (t) => _TabChip(
                    label: t.label,
                    selected: _selectedType == t,
                    onTap: () => setState(() => _selectedType = t),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        PopupMenuButton<_WalletSort>(
          onSelected: (option) => setState(() => _sort = option),
          itemBuilder: (context) => _WalletSort.values
              .map(
                (o) => PopupMenuItem<_WalletSort>(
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
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.surface(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.cardBorder(context)),
              boxShadow: _softShadow,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.swap_vert_rounded,
                    size: 15, color: AppColors.subtext(context)),
                const SizedBox(width: 3),
                Text(
                  _sort.label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface(context),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: () => _openWalletForm(),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _buildGrid() {
    final items = <Widget>[
      ..._visibleWallets.map(
        (w) => _WalletTile(
          wallet: w,
          amount: _controller.walletBalance(w.id),
          onEdit: () => _openWalletForm(initial: w),
          onDelete: () => _confirmDelete(w),
        ),
      ),
      _AddTile(onTap: () => _openWalletForm()),
    ];

    // Pakai Column + Row (bukan GridView shrinkWrap di dalam
    // SingleChildScrollView) agar tidak ada render box tanpa ukuran saat hit test.
    final rows = <Widget>[];
    for (int i = 0; i < items.length; i += 2) {
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: SizedBox(
            height: 200,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: items[i]),
                const SizedBox(width: 16),
                Expanded(
                  child: i + 1 < items.length
                      ? items[i + 1]
                      : const SizedBox(),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.surface(context) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            color: selected
                ? AppColors.onSurface(context)
                : AppColors.subtext(context),
          ),
        ),
      ),
    );
  }
}

class _TileBox extends StatelessWidget {
  const _TileBox({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder(context)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _WalletTile extends StatelessWidget {
  const _WalletTile({
    required this.wallet,
    required this.amount,
    required this.onEdit,
    required this.onDelete,
  });

  final Wallet wallet;
  final int amount;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return _TileBox(
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 36, 14, 14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(Icons.credit_card_rounded,
                      size: 42, color: AppColors.onSurface(context)),
                  const SizedBox(height: 10),
                  Text(
                    wallet.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onSurface(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    wallet.type.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textLight,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    formatRupiah(amount),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.onSurface(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: _WalletTileActions(
              onEdit: onEdit,
              onDelete: onDelete,
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletTileActions extends StatelessWidget {
  const _WalletTileActions({
    required this.onEdit,
    required this.onDelete,
  });

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: onEdit,
          tooltip: 'Edit wallet',
          icon: const Icon(Icons.edit_outlined,
              size: 17, color: AppColors.textGrey),
          splashRadius: 16,
          visualDensity: VisualDensity.compact,
        ),
        IconButton(
          onPressed: onDelete,
          tooltip: 'Hapus wallet',
          icon: const Icon(Icons.delete_outline_rounded,
              size: 17, color: AppColors.danger),
          splashRadius: 16,
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _TileBox(
      child: Center(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(32),
          child: Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 38),
          ),
        ),
      ),
    );
  }
}
