import 'package:flutter/material.dart';
import '../core/app_colors.dart';

class _ReportItem {
  const _ReportItem(this.amount, this.wallet, this.date,
      {this.expense = false});
  final String amount;
  final String wallet;
  final String date;
  final bool expense;
}

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  static const _filters = [
    'All',
    'Newer to Latest',
    'Big to Small',
    'Main Wallet'
  ];
  int _selected = 0;

  static const _items = [
    _ReportItem('Rp 2.000.000', 'Main', '19 Oct 2026'),
    _ReportItem('Rp 2.000.000', 'Wallet 1', '19 Oct 2026', expense: true),
    _ReportItem('Rp 2.000.000', 'Wallet 2', '19 Oct 2026'),
    _ReportItem('Rp 2.000.000', 'Main', '19 Oct 2026'),
    _ReportItem('Rp 2.000.000', 'Main', '19 Oct 2026'),
    _ReportItem('Rp 2.000.000', 'Main', '19 Oct 2026'),
    _ReportItem('Rp 2.000.000', 'Main', '19 Oct 2026'),
    _ReportItem('Rp 2.000.000', 'Main', '19 Oct 2026'),
    _ReportItem('Rp 2.000.000', 'Main', '19 Oct 2026'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.reportBackground,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Report',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                      height: 1.1,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'See All of your Reports here',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textGrey),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildSearchRow(),
            const SizedBox(height: 14),
            _buildChips(),
            const SizedBox(height: 14),
            _buildTable(),
          ],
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
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: const Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search report...',
                      hintStyle:
                          TextStyle(fontSize: 13, color: AppColors.textLight),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                    style: TextStyle(fontSize: 13, color: AppColors.textDark),
                  ),
                ),
                Icon(Icons.search_rounded,
                    size: 20, color: AppColors.textLight),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        const _SquareButton(icon: Icons.filter_alt_outlined),
        const SizedBox(width: 10),
        const _SquareButton(icon: Icons.file_download_outlined),
      ],
    );
  }

  Widget _buildChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(_filters.length, (i) {
          final selected = i == _selected;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => setState(() => _selected = i),
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: selected ? AppColors.primary : AppColors.border,
                  ),
                ),
                child: Text(
                  _filters[i],
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? Colors.white : AppColors.textDark,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildTable() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        children: [
          const Row(
            children: [
              Expanded(flex: 5, child: _HeaderText('AMOUNT')),
              Expanded(flex: 4, child: _HeaderText('BALANCES')),
              Expanded(
                flex: 3,
                child: _HeaderText('DATE', align: TextAlign.right),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, thickness: 1, color: AppColors.border),
          ..._items.asMap().entries.map((e) {
            final isLast = e.key == _items.length - 1;
            return _ReportRow(item: e.value, showDivider: !isLast);
          }),
        ],
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Icon(icon, size: 20, color: AppColors.textDark),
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
  const _ReportRow({required this.item, required this.showDivider});
  final _ReportItem item;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 53,
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(bottom: BorderSide(color: AppColors.border))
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
                    color: item.expense ? AppColors.danger : AppColors.primary,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    item.amount,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: Text(
              item.wallet,
              style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              item.date,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey),
            ),
          ),
        ],
      ),
    );
  }
}
