import 'package:flutter/material.dart';
import '../core/app_colors.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          _TitleRow(),
          SizedBox(height: 18),
          _BalanceCard(),
          SizedBox(height: 16),
          _SavingGoalsCard(),
          SizedBox(height: 16),
          _MonthlyStatisticCard(),
          SizedBox(height: 16),
          _RecentActivityCard(),
          SizedBox(height: 20),
          _MyWallets(),
        ],
      ),
    );
  }
}

// ───────────────────────── Title + action buttons
class _TitleRow extends StatelessWidget {
  const _TitleRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dashboard',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                  height: 1.1,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'See All of your Finance Stats here',
                style: TextStyle(fontSize: 12.5, color: AppColors.textGrey),
              ),
            ],
          ),
        ),
        const _ActionButton(icon: Icons.add_rounded, color: AppColors.primary),
        const SizedBox(width: 8),
        const _ActionButton(
            icon: Icons.remove_rounded, color: AppColors.danger),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.25),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 22),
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

// ───────────────────────── Balances
class _BalanceCard extends StatelessWidget {
  const _BalanceCard();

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
            color: AppColors.primary.withOpacity(0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
          SizedBox(height: 6),
          Text(
            'See all of your balances',
            style: TextStyle(fontSize: 12, color: AppColors.primaryLight),
          ),
          SizedBox(height: 28),
          Text(
            'Rp 2.XXX.XXX.XXX',
            style: TextStyle(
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
  const _SavingGoalsCard();

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Saving Goals',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Rp 5.000.000.000',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textGrey,
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: const LinearProgressIndicator(
              value: 0.48,
              minHeight: 13,
              backgroundColor: AppColors.track,
              valueColor: AlwaysStoppedAnimation(AppColors.primary),
            ),
          ),
          const SizedBox(height: 16),
          const Align(
            alignment: Alignment.centerRight,
            child: Text(
              '-Rp 3.XXX.XXX.XXX',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.dangerText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Monthly statistic
class _Bar {
  const _Bar(this.up, this.down, this.label, {this.negative = false});
  final double up; // tinggi di atas garis tengah
  final double down; // tinggi di bawah garis tengah
  final String label;
  final bool negative;
}

class _MonthlyStatisticCard extends StatelessWidget {
  const _MonthlyStatisticCard();

  static const _bars = [
    _Bar(38, 25, '42%'),
    _Bar(20, 44, '42%', negative: true),
    _Bar(35, 21, '37%'),
    _Bar(27, 13, '30%'),
    _Bar(47, 33, '52%'),
  ];

  @override
  Widget build(BuildContext context) {
    const chartHeight = 190.0;
    const lineY = 96.0;

    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Monthly Statistic',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: _bars
                      .map((b) => _buildBar(b, chartHeight, lineY))
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBar(_Bar b, double height, double lineY) {
    final top = lineY - b.up;
    final barHeight = b.up + b.down;
    final color = b.negative ? AppColors.danger : AppColors.primary;
    final radius = b.negative
        ? const BorderRadius.vertical(
            top: Radius.circular(4), bottom: Radius.circular(14))
        : const BorderRadius.vertical(
            top: Radius.circular(14), bottom: Radius.circular(4));

    final labelTop = b.negative ? top - 20 : top + barHeight + 6;

    return SizedBox(
      width: 30,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: top,
            left: 0,
            right: 0,
            height: barHeight,
            child: DecoratedBox(
              decoration: BoxDecoration(color: color, borderRadius: radius),
            ),
          ),
          Positioned(
            top: labelTop,
            left: -12,
            right: -12,
            child: Text(
              b.label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: b.negative ? AppColors.danger : AppColors.primaryDark,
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
  const _RecentActivityCard();

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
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
                        color: AppColors.textDark,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'See All of your transaction history',
                      style:
                          TextStyle(fontSize: 11.5, color: AppColors.textLight),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.only(top: 4),
                child: Icon(Icons.arrow_forward_rounded,
                    size: 20, color: AppColors.textDark),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const _Placeholder(),
          const SizedBox(height: 8),
          const _Placeholder(),
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.placeholder,
        borderRadius: BorderRadius.circular(14),
      ),
    );
  }
}

// ───────────────────────── My wallets
class _MyWallets extends StatelessWidget {
  const _MyWallets();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'My Wallets',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              Text(
                '4 Active',
                style: TextStyle(fontSize: 12, color: AppColors.textLight),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Row(
          children: [
            Expanded(child: _WalletCard()),
            SizedBox(width: 10),
            Expanded(child: _WalletCard()),
          ],
        ),
        const SizedBox(height: 10),
        const Row(
          children: [
            Expanded(child: _WalletCard()),
            SizedBox(width: 10),
            Expanded(child: _WalletCard()),
          ],
        ),
      ],
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Wallet 1',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Description',
            style: TextStyle(fontSize: 10.5, color: AppColors.textLight),
          ),
          SizedBox(height: 14),
          Text(
            'Rp 2.XXX.XXX',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }
}
