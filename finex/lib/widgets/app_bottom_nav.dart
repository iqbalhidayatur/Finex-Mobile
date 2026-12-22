import 'package:flutter/material.dart';
import '../core/app_colors.dart';

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const _items = <_NavItem>[
    _NavItem('Dashboard', Icons.dashboard_outlined),
    _NavItem('Report', Icons.assessment_outlined),
    _NavItem('Management', Icons.account_balance_wallet_outlined),
    _NavItem('Analytics', Icons.analytics_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 8),
          child: Row(
            children: List.generate(_items.length, (i) {
              final item = _items[i];
              final active = i == currentIndex;
              // Dashboard & Report: label hijau. Management & Analytics: label hitam.
              final activeLabelColor =
                  i <= 1 ? AppColors.primary : AppColors.textDark;
              return Expanded(
                child: InkWell(
                  onTap: () => onTap(i),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 26,
                        child: Center(child: _icon(i, item, active)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w500,
                          color:
                              active ? activeLabelColor : AppColors.textLight,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _icon(int index, _NavItem item, bool active) {
    if (!active) {
      return Icon(item.icon, size: 22, color: AppColors.textLight);
    }
    switch (index) {
      case 0:
        // Pill hijau
        return Container(
          width: 36,
          height: 22,
          decoration: const BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(11),
              bottomLeft: Radius.circular(11),
              topRight: Radius.circular(5),
              bottomRight: Radius.circular(5),
            ),
          ),
        );
      case 1:
        // Ikon hijau + titik
        return SizedBox(
          width: 30,
          height: 26,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.assessment_rounded,
                  size: 22, color: AppColors.primary),
              Positioned(
                top: -2,
                right: 0,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
        );
      case 2:
        // Setengah lingkaran hijau + ikon kartu hijau
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            _HalfCircle(),
            SizedBox(width: 3),
            Icon(Icons.credit_card_rounded, size: 22, color: AppColors.primary),
          ],
        );
      default:
        // Pill kecil hijau + ikon tren hitam
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            _SmallPill(),
            SizedBox(width: 4),
            Icon(Icons.trending_up_rounded,
                size: 22, color: AppColors.textDark),
          ],
        );
    }
  }
}

class _HalfCircle extends StatelessWidget {
  const _HalfCircle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: 10,
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.horizontal(right: Radius.circular(5)),
      ),
    );
  }
}

class _SmallPill extends StatelessWidget {
  const _SmallPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 14,
      decoration: BoxDecoration(
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon);
  final String label;
  final IconData icon;
}
