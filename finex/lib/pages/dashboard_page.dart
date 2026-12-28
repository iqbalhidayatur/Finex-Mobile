import 'package:flutter/material.dart';

import '../controllers/dashboard_controller.dart';
import '../core/app_colors.dart';
import '../core/currency_formatter.dart';
import '../models/models.dart';
import '../widgets/saving_goal_dialog.dart';
import '../widgets/transaction_form_dialog.dart';
import '../widgets/transaction_saver.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, DashboardController? controller})
      : _controller = controller;

  final DashboardController? _controller;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final DashboardController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget._controller ?? DashboardController.shared;
    _controller.ensureInitialized();
  }

  Future<void> _openTransactionForm(TransactionType type) async {
    final wallets = _controller.wallets
        .map(WalletOption.fromWallet)
        .toList(growable: false);
    final transaction = await showTransactionFormDialog(
      context: context,
      type: type,
      wallets: wallets.isEmpty ? defaultWalletOptions : wallets,
    );
    if (transaction == null || !mounted) return;

    final saved = await saveTransactionWithBalanceCheck(
      context: context,
      controller: _controller,
      transaction: transaction,
    );
    if (!saved || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${transaction.isIncome ? 'Income' : 'Outcome'} tersimpan: ${formatRupiah(transaction.amount)}',
        ),
      ),
    );
  }

  Future<void> _openSavingGoalDialog(SavingGoalDialogMode mode) async {
    final result = await showSavingGoalDialog(
      context: context,
      mode: mode,
      goal: _controller.primaryGoal,
    );
    if (result == null || !mounted) return;

    final amount = result['amount'] as int;
    final title = result['title'] as String?;
    final goal = _controller.primaryGoal;

    try {
      switch (mode) {
        case SavingGoalDialogMode.editTarget:
          if (goal != null) {
            await _controller.updateGoalTarget(
              goal.id,
              targetAmount: amount,
              title: title,
            );
          } else {
            await _controller.createGoal(
              title: title ?? 'Saving Goals',
              targetAmount: amount,
            );
          }
        case SavingGoalDialogMode.addSaving:
          if (goal != null) {
            await _controller.addSaving(goal.id, amount);
          }
        case SavingGoalDialogMode.createGoal:
          await _controller.createGoal(
            title: title ?? 'Saving Goals',
            targetAmount: amount,
          );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saving goals tersimpan.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menyimpan saving goals.')),
      );
    }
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
            _TitleRow(
              onIncome: () => _openTransactionForm(TransactionType.income),
              onExpense: () => _openTransactionForm(TransactionType.expense),
            ),
            const SizedBox(height: 18),
            _BalanceCard(balance: _controller.balance),
            const SizedBox(height: 16),
            _SavingGoalsCard(
              goal: _controller.primaryGoal,
              onEditTarget: () =>
                  _openSavingGoalDialog(SavingGoalDialogMode.editTarget),
              onAddSaving: () =>
                  _openSavingGoalDialog(SavingGoalDialogMode.addSaving),
            ),
            const SizedBox(height: 16),
            _MonthlyStatisticCard(stats: _controller.monthlyStats()),
            const SizedBox(height: 16),
            _RecentActivityCard(
                transactions: _controller.recentTransactions(limit: 5)),
            const SizedBox(height: 20),
            _MyWallets(
              wallets: _controller.wallets,
              balanceOf: _controller.walletBalance,
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Title + action buttons
class _TitleRow extends StatelessWidget {
  const _TitleRow({
    required this.onIncome,
    required this.onExpense,
  });

  final VoidCallback onIncome;
  final VoidCallback onExpense;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dashboard',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.onSurface(context),
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'See All of your Finance Stats here',
                style:
                    TextStyle(fontSize: 12.5, color: AppColors.subtext(context)),
              ),
            ],
          ),
        ),
        _ActionButton(
          icon: Icons.add_rounded,
          color: AppColors.primary,
          onTap: onIncome,
          tooltip: 'Add Income',
        ),
        const SizedBox(width: 8),
        _ActionButton(
          icon: Icons.remove_rounded,
          color: AppColors.danger,
          onTap: onExpense,
          tooltip: 'Add Outcome',
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.color,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.25),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

// ───────────────────────── Shared white card
class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: child,
    );
  }
}

// ───────────────────────── Balances
class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.balance});
  final int balance;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryDark, AppColors.primary],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Balances',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              Icon(Icons.visibility_off_outlined,
                  size: 20, color: Color(0xFFB7D9C0)),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'See all of your balances',
            style: TextStyle(fontSize: 12, color: AppColors.primaryLight),
          ),
          const SizedBox(height: 28),
          Text(
            formatRupiah(balance),
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Saving goals
class _SavingGoalsCard extends StatelessWidget {
  const _SavingGoalsCard({
    required this.goal,
    required this.onEditTarget,
    required this.onAddSaving,
  });

  final SavingGoal? goal;
  final VoidCallback onEditTarget;
  final VoidCallback onAddSaving;

  @override
  Widget build(BuildContext context) {
    final title = goal?.title ?? 'Saving Goals';
    final target = goal?.targetAmount ?? 0;
    final saved = goal?.savedAmount ?? 0;
    final remaining = goal?.remaining ?? 0;
    final progress = goal?.progress ?? 0.0;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface(context),
                  ),
                ),
              ),
              InkWell(
                onTap: onEditTarget,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.scaffoldBg(context),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.cardBorder(context)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit_outlined,
                          size: 14, color: AppColors.subtext(context)),
                      const SizedBox(width: 5),
                      Text(
                        'Edit Nominal',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.onSurface(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            formatRupiah(target),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textGrey,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tersimpan ${formatRupiah(saved)} (${(progress * 100).toStringAsFixed(0)}%)',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 13,
              backgroundColor: AppColors.trackColor(context),
              valueColor: const AlwaysStoppedAnimation(AppColors.primary),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  remaining == 0
                      ? 'Target tercapai'
                      : '-${formatRupiah(remaining)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: remaining == 0
                        ? AppColors.primary
                        : AppColors.dangerText,
                  ),
                ),
              ),
              InkWell(
                onTap: onAddSaving,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded, size: 15, color: Colors.white),
                      SizedBox(width: 4),
                      Text(
                        'Input Saving',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Monthly statistic
class _MonthlyStatisticCard extends StatelessWidget {
  const _MonthlyStatisticCard({required this.stats});
  final List<MonthlyStat> stats;

  static const chartHeight = 190.0;
  static const lineY = 90.0;
  static const maxUp = 74.0;
  static const maxDown = 66.0;

  @override
  Widget build(BuildContext context) {
    final totalIncome = stats.fold(0, (sum, s) => sum + s.income);
    final totalExpense = stats.fold(0, (sum, s) => sum + s.expense);
    final hasActivity = stats.any((s) => s.hasActivity);
    final maxValue = stats.fold<int>(
      0,
      (max, s) =>
          s.income > max ? s.income : (s.expense > max ? s.expense : max),
    );

    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Monthly Statistic',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface(context),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '5 bulan terakhir',
            style: TextStyle(fontSize: 11.5, color: AppColors.textLight),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const _LegendDot(AppColors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Income ${formatRupiah(totalIncome)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
              const _LegendDot(AppColors.danger),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Outcome ${formatRupiah(totalExpense)}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.danger,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: chartHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: lineY,
                  child: CustomPaint(
                    size: const Size(double.infinity, 1),
                    painter: _DashedLinePainter(),
                  ),
                ),
                if (!hasActivity)
                  const Center(
                    child: Text(
                      'Belum ada transaksi 5 bulan terakhir',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textLight,
                      ),
                    ),
                  )
                else
                  Row(
                    children: stats
                        .map(
                          (s) => Expanded(
                            child: _MonthlyBar(
                              stat: s,
                              maxValue: maxValue,
                              chartHeight: chartHeight,
                              lineY: lineY,
                              maxUp: maxUp,
                              maxDown: maxDown,
                            ),
                          ),
                        )
                        .toList(growable: false),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}

class _MonthlyBar extends StatelessWidget {
  const _MonthlyBar({
    required this.stat,
    required this.maxValue,
    required this.chartHeight,
    required this.lineY,
    required this.maxUp,
    required this.maxDown,
  });

  final MonthlyStat stat;
  final int maxValue;
  final double chartHeight;
  final double lineY;
  final double maxUp;
  final double maxDown;

  @override
  Widget build(BuildContext context) {
    final up = maxValue == 0 ? 0.0 : (stat.income / maxValue) * maxUp;
    final down = maxValue == 0 ? 0.0 : (stat.expense / maxValue) * maxDown;

    return SizedBox(
      height: chartHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (up > 0)
            Positioned(
              left: 12,
              right: 12,
              top: lineY - up,
              height: up,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(10),
                  ),
                ),
              ),
            ),
          if (down > 0)
            Positioned(
              left: 12,
              right: 12,
              top: lineY,
              height: down,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.danger,
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(10),
                  ),
                ),
              ),
            ),
          Positioned(
            top: chartHeight - 20,
            left: 0,
            right: 0,
            child: Text(
              stat.label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textGrey,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..strokeWidth = 1.2;
    const dash = 5.0, gap = 4.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + dash, 0), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ───────────────────────── Recent activity
class _RecentActivityCard extends StatelessWidget {
  const _RecentActivityCard({required this.transactions});
  final List<Transaction> transactions;

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recent Activity',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.onSurface(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      '5 transaksi terakhir',
                      style:
                          TextStyle(fontSize: 11.5, color: AppColors.textLight),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Icon(Icons.arrow_forward_rounded,
                    size: 20, color: AppColors.onSurface(context)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (transactions.isEmpty)
            const _Placeholder(
              message: 'Belum ada transaksi. Tekan + atau − untuk menambah.',
            )
          else
            ...transactions.asMap().entries.map(
                  (e) => Padding(
                    padding: EdgeInsets.only(
                      bottom: e.key == transactions.length - 1 ? 0 : 8,
                    ),
                    child: _ActivityTile(transaction: e.value),
                  ),
                ),
        ],
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.transaction});
  final Transaction transaction;

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.isIncome;
    final color = isIncome ? AppColors.primary : AppColors.danger;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.mutedSurface(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${transaction.walletName ?? transaction.walletId} • ${transaction.date.day}/${transaction.date.month}/${transaction.date.year}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textGrey,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatRupiah(transaction.signedAmount),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({this.message});
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.mutedSurface(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message ?? '',
        style: TextStyle(fontSize: 11.5, color: AppColors.subtext(context)),
      ),
    );
  }
}

// ───────────────────────── My wallets
class _MyWallets extends StatelessWidget {
  const _MyWallets({
    required this.wallets,
    required this.balanceOf,
  });

  final List<Wallet> wallets;
  final int Function(String walletId) balanceOf;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (int i = 0; i < wallets.length; i += 2) {
      final left = wallets[i];
      final right = i + 1 < wallets.length ? wallets[i + 1] : null;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _WalletCard(
                    name: left.name,
                    type: left.type,
                    amount: balanceOf(left.id),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: right == null
                      ? const SizedBox.shrink()
                      : _WalletCard(
                          name: right.name,
                          type: right.type,
                          amount: balanceOf(right.id),
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'My Wallets',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onSurface(context),
                ),
              ),
              Text(
                '${wallets.length} Active',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textLight,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          const _Placeholder(message: 'Belum ada wallet.')
        else
          ...rows,
      ],
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.name,
    required this.type,
    required this.amount,
  });

  final String name;
  final WalletType type;
  final int amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            type.label,
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.textLight,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            formatRupiah(amount),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: AppColors.onSurface(context),
            ),
          ),
        ],
      ),
    );
  }
}
