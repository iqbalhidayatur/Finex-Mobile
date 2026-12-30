import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controllers/dashboard_controller.dart';
import '../core/app_colors.dart';
import '../core/currency_formatter.dart';
import '../data/analytics_chart_export.dart';
import '../models/models.dart';
import '../widgets/saving_goal_dialog.dart';

enum _BreakdownMode { category, wallet }
enum _ExportFormat { png, pdf }

const _chartPalette = <Color>[
  Color(0xFF3C7A4E), // AppColors.primary
  Color(0xFF2563EB), // Blue
  Color(0xFFF59E0B), // Amber
  Color(0xFFD13C3C), // Red
  Color(0xFF7C3AED), // Violet
];

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key, DashboardController? controller})
      : _controller = controller;

  final DashboardController? _controller;

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  late final DashboardController _controller;

  final _allChartsKey = GlobalKey();
  final _comparisonKey = GlobalKey();
  final _incomeKey = GlobalKey();
  final _outcomeKey = GlobalKey();
  final _breakdownKey = GlobalKey();

  int _months = 6;
  _BreakdownMode _breakdownMode = _BreakdownMode.category;
  int? _selectedIncomeIndex;
  int? _selectedOutcomeIndex;
  int? _selectedSliceIndex;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _controller = widget._controller ?? DashboardController.shared;
    _controller.ensureInitialized();
  }

  void _setMonths(int months) {
    if (_months == months) return;
    setState(() {
      _months = months;
      _selectedIncomeIndex = null;
      _selectedOutcomeIndex = null;
      _selectedSliceIndex = null;
    });
  }

  List<Transaction> _transactionsInPeriod() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month - (_months - 1), 1);
    return _controller.transactions
        .where((t) => !t.date.isBefore(start))
        .toList(growable: false);
  }

  List<_BreakdownSlice> _buildBreakdown(List<Transaction> periodTx) {
    final expenses = periodTx.where((t) => t.isExpense);
    final grouped = <String, int>{};

    for (final t in expenses) {
      final key = _breakdownMode == _BreakdownMode.category
          ? ((t.category?.trim().isNotEmpty ?? false)
              ? t.category!.trim()
              : 'Lainnya')
          : ((t.walletName?.trim().isNotEmpty ?? false)
              ? t.walletName!.trim()
              : t.walletId);
      grouped[key] = (grouped[key] ?? 0) + t.amount;
    }

    if (grouped.isEmpty) return const [];

    final total = grouped.values.fold<int>(0, (s, v) => s + v);
    if (total <= 0) return const [];

    final sorted = grouped.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final entries = <MapEntry<String, int>>[];
    if (sorted.length <= 5) {
      entries.addAll(sorted);
    } else {
      entries.addAll(sorted.take(4));
      final rest = sorted.skip(4).fold<int>(0, (s, e) => s + e.value);
      entries.add(MapEntry('Lainnya', rest));
    }

    return List.generate(entries.length, (i) {
      final e = entries[i];
      return _BreakdownSlice(
        label: e.key,
        amount: e.value,
        ratio: e.value / total,
        color: _chartPalette[i % _chartPalette.length],
      );
    });
  }

  Future<void> _exportBoundary({
    required _ExportFormat format,
    required GlobalKey boundaryKey,
    required String title,
    required String fileNamePrefix,
  }) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      // Pastikan frame selesai dirender sebelum capture RepaintBoundary.
      await WidgetsBinding.instance.endOfFrame;
      final savedPath = format == _ExportFormat.png
          ? await exportAnalyticsPng(
              boundaryKey: boundaryKey,
              fileNamePrefix: fileNamePrefix,
            )
          : await exportAnalyticsPdf(
              boundaryKey: boundaryKey,
              title: title,
              subtitle: 'Periode $_months bulan terakhir',
              fileNamePrefix: fileNamePrefix,
            );
      if (!mounted) return;
      final ext = format == _ExportFormat.png ? 'PNG' : 'PDF';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Berhasil export $title ($ext) ke: $savedPath')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal export: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Future<void> _openCreateGoal() async {
    final result = await showSavingGoalDialog(
      context: context,
      mode: SavingGoalDialogMode.createGoal,
    );
    if (result == null || !mounted) return;
    final amount = result['amount'] as int;
    final title = (result['title'] as String?) ?? 'Saving Goals';
    try {
      await _controller.createGoal(title: title, targetAmount: amount);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saving goal ditambahkan.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menyimpan saving goal.')),
      );
    }
  }

  Future<void> _openAddSaving(SavingGoal goal) async {
    final result = await showSavingGoalDialog(
      context: context,
      mode: SavingGoalDialogMode.addSaving,
      goal: goal,
    );
    if (result == null || !mounted) return;
    final amount = result['amount'] as int;
    try {
      await _controller.addSaving(goal.id, amount);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saving berhasil ditambahkan.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menambah saving.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final stats = _controller.monthlyStats(months: _months);
        final periodTx = _transactionsInPeriod();
        final totalIncome = stats.fold<int>(0, (s, m) => s + m.income);
        final totalOutcome = stats.fold<int>(0, (s, m) => s + m.expense);
        final slices = _buildBreakdown(periodTx);
        final activeSlice =
            (_selectedSliceIndex != null && _selectedSliceIndex! < slices.length)
                ? _selectedSliceIndex
                : null;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _HeaderRow(
                selectedMonths: _months,
                onSelectMonths: _setMonths,
                isExporting: _isExporting,
                onExportAll: (format) => _exportBoundary(
                  format: format,
                  boundaryKey: _allChartsKey,
                  title: 'Finex Analytics Report',
                  fileNamePrefix: 'finex_analytics_all',
                ),
              ),
              const SizedBox(height: 16),
              RepaintBoundary(
                key: _allChartsKey,
                child: Container(
                  color: AppColors.scaffoldBg(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _CashflowSummaryRow(
                        income: totalIncome,
                        outcome: totalOutcome,
                      ),
                      const SizedBox(height: 16),
                      RepaintBoundary(
                        key: _comparisonKey,
                        child: _ComparisonBarChartCard(
                          stats: stats,
                          months: _months,
                          onExport: (format) => _exportBoundary(
                            format: format,
                            boundaryKey: _comparisonKey,
                            title: 'Cashflow Comparison',
                            fileNamePrefix: 'finex_cashflow_comparison',
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      RepaintBoundary(
                        key: _incomeKey,
                        child: _TrendLineChartCard(
                          title: 'Total Income',
                          subtitle: '$_months bulan terakhir',
                          color: AppColors.primary,
                          labels:
                              stats.map((s) => s.label).toList(growable: false),
                          values: stats
                              .map((s) => s.income)
                              .toList(growable: false),
                          selectedIndex: _selectedIncomeIndex,
                          onSelectIndex: (i) =>
                              setState(() => _selectedIncomeIndex = i),
                          onExport: (format) => _exportBoundary(
                            format: format,
                            boundaryKey: _incomeKey,
                            title: 'Total Income Trend',
                            fileNamePrefix: 'finex_income_trend',
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      RepaintBoundary(
                        key: _outcomeKey,
                        child: _TrendLineChartCard(
                          title: 'Total Outcome',
                          subtitle: '$_months bulan terakhir',
                          color: AppColors.danger,
                          labels:
                              stats.map((s) => s.label).toList(growable: false),
                          values: stats
                              .map((s) => s.expense)
                              .toList(growable: false),
                          selectedIndex: _selectedOutcomeIndex,
                          onSelectIndex: (i) =>
                              setState(() => _selectedOutcomeIndex = i),
                          onExport: (format) => _exportBoundary(
                            format: format,
                            boundaryKey: _outcomeKey,
                            title: 'Total Outcome Trend',
                            fileNamePrefix: 'finex_outcome_trend',
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      RepaintBoundary(
                        key: _breakdownKey,
                        child: _ActivityChartCard(
                          slices: slices,
                          totalOutcome: totalOutcome,
                          mode: _breakdownMode,
                          selectedIndex: activeSlice,
                          onModeChanged: (mode) => setState(() {
                            _breakdownMode = mode;
                            _selectedSliceIndex = null;
                          }),
                          onSelectSlice: (i) => setState(() {
                            _selectedSliceIndex =
                                _selectedSliceIndex == i ? null : i;
                          }),
                          onExport: (format) => _exportBoundary(
                            format: format,
                            boundaryKey: _breakdownKey,
                            title: 'Spending Breakdown',
                            fileNamePrefix: 'finex_spending_breakdown',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _MyGoalsCard(
                goals: _controller.goals,
                onAddGoal: _openCreateGoal,
                onTapGoal: _openAddSaving,
              ),
            ],
          ),
        );
      },
    );
  }
}

// ───────────────────────── Header + period filter
class _HeaderRow extends StatelessWidget {
  const _HeaderRow({
    required this.selectedMonths,
    required this.onSelectMonths,
    required this.isExporting,
    required this.onExportAll,
  });

  final int selectedMonths;
  final ValueChanged<int> onSelectMonths;
  final bool isExporting;
  final ValueChanged<_ExportFormat> onExportAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Analytics',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.onSurface(context),
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'See where your money flow',
                  style: TextStyle(
                      fontSize: 12.5, color: AppColors.subtext(context)),
                ),
              ],
            ),
          ),
          _PeriodSelector(
            selectedMonths: selectedMonths,
            onSelect: onSelectMonths,
          ),
          const SizedBox(width: 8),
          _ExportAllButton(
            isExporting: isExporting,
            onSelected: onExportAll,
          ),
        ],
      ),
    );
  }
}

class _ExportAllButton extends StatelessWidget {
  const _ExportAllButton({
    required this.isExporting,
    required this.onSelected,
  });

  final bool isExporting;
  final ValueChanged<_ExportFormat> onSelected;

  @override
  Widget build(BuildContext context) {
    if (isExporting) {
      return Container(
        width: 34,
        height: 34,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: const CircularProgressIndicator(
          strokeWidth: 2,
          color: AppColors.primary,
        ),
      );
    }

    return PopupMenuButton<_ExportFormat>(
      tooltip: 'Export semua chart',
      onSelected: onSelected,
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: _ExportFormat.png,
          child: Row(
            children: [
              Icon(Icons.image_outlined, size: 17, color: AppColors.textDark),
              SizedBox(width: 8),
              Text('Export Semua (PNG)', style: TextStyle(fontSize: 12.5)),
            ],
          ),
        ),
        PopupMenuItem(
          value: _ExportFormat.pdf,
          child: Row(
            children: [
              Icon(Icons.picture_as_pdf_outlined,
                  size: 17, color: AppColors.danger),
              SizedBox(width: 8),
              Text('Export Semua (PDF)', style: TextStyle(fontSize: 12.5)),
            ],
          ),
        ),
      ],
      child: Container(
        height: 34,
        width: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.surface(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.cardBorder(context)),
        ),
        child: Icon(
          Icons.file_download_outlined,
          size: 18,
          color: AppColors.onSurface(context),
        ),
      ),
    );
  }
}

class _ChartExportMenu extends StatelessWidget {
  const _ChartExportMenu({required this.onSelected});
  final ValueChanged<_ExportFormat> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_ExportFormat>(
      tooltip: 'Export chart',
      onSelected: onSelected,
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: _ExportFormat.png,
          child: Row(
            children: [
              Icon(Icons.image_outlined, size: 16, color: AppColors.textDark),
              SizedBox(width: 8),
              Text('Export PNG', style: TextStyle(fontSize: 12.5)),
            ],
          ),
        ),
        PopupMenuItem(
          value: _ExportFormat.pdf,
          child: Row(
            children: [
              Icon(Icons.picture_as_pdf_outlined,
                  size: 16, color: AppColors.danger),
              SizedBox(width: 8),
              Text('Export PDF', style: TextStyle(fontSize: 12.5)),
            ],
          ),
        ),
      ],
      child: Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.scaffoldBg(context),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: AppColors.cardBorder(context)),
        ),
        child: Icon(
          Icons.file_download_outlined,
          size: 15,
          color: AppColors.subtext(context),
        ),
      ),
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({
    required this.selectedMonths,
    required this.onSelect,
  });

  final int selectedMonths;
  final ValueChanged<int> onSelect;

  static const _options = [3, 6, 12];

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      onSelected: onSelect,
      itemBuilder: (context) => _options
          .map(
            (m) => PopupMenuItem<int>(
              value: m,
              child: Text(
                'Last $m months',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight:
                      m == selectedMonths ? FontWeight.w800 : FontWeight.w500,
                  color: m == selectedMonths
                      ? AppColors.primary
                      : AppColors.textDark,
                ),
              ),
            ),
          )
          .toList(growable: false),
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.surface(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.cardBorder(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Last $selectedMonths mo',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.onSurface(context),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: AppColors.subtext(context),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Shared card
class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder(context)),
        boxShadow: [
          BoxShadow(
            color: AppColors.textDark.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}

// ───────────────────────── Cashflow summary row
class _CashflowSummaryRow extends StatelessWidget {
  const _CashflowSummaryRow({
    required this.income,
    required this.outcome,
  });

  final int income;
  final int outcome;

  @override
  Widget build(BuildContext context) {
    final net = income - outcome;
    final savingsRate =
        income > 0 ? ((net / income) * 100).clamp(-999, 100) : 0.0;

    return Row(
      children: [
        Expanded(
          child: _SummaryMetricCard(
            label: 'Total Income',
            value: formatRupiah(income),
            accent: AppColors.primary,
            sublabel: 'Masuk periode ini',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SummaryMetricCard(
            label: 'Total Outcome',
            value: formatRupiah(outcome),
            accent: AppColors.danger,
            sublabel: income > 0
                ? 'Saving rate ${savingsRate.toStringAsFixed(0)}%'
                : 'Keluar periode ini',
          ),
        ),
      ],
    );
  }
}

class _SummaryMetricCard extends StatelessWidget {
  const _SummaryMetricCard({
    required this.label,
    required this.value,
    required this.accent,
    required this.sublabel,
  });

  final String label;
  final String value;
  final Color accent;
  final String sublabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textGrey,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            sublabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.textLight,
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Cashflow Comparison Bar Chart
class _ComparisonBarChartCard extends StatelessWidget {
  const _ComparisonBarChartCard({
    required this.stats,
    required this.months,
    required this.onExport,
  });

  final List<MonthlyStat> stats;
  final int months;
  final ValueChanged<_ExportFormat> onExport;

  @override
  Widget build(BuildContext context) {
    final hasActivity = stats.any((s) => s.hasActivity);
    final maxVal = stats.fold<int>(
      0,
      (m, s) => math.max(m, math.max(s.income, s.expense)),
    );
    final net = stats.fold<int>(0, (s, m) => s + m.net);

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Cashflow Comparison',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface(context),
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (net >= 0 ? AppColors.primary : AppColors.danger)
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Net ${formatRupiah(net)}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: net >= 0 ? AppColors.primaryDark : AppColors.danger,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _ChartExportMenu(onSelected: onExport),
            ],
          ),
          const SizedBox(height: 6),
          const Row(
            children: [
              _LegendDot(color: AppColors.primary, label: 'Income'),
              SizedBox(width: 14),
              _LegendDot(color: AppColors.danger, label: 'Outcome'),
            ],
          ),
          const SizedBox(height: 14),
          if (!hasActivity)
            const _EmptyChartState(
              message: 'Belum ada transaksi pada periode ini.',
            )
          else
            SizedBox(
              height: 160,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: stats.map((s) {
                  final incomeRatio = maxVal == 0 ? 0.0 : s.income / maxVal;
                  final expenseRatio = maxVal == 0 ? 0.0 : s.expense / maxVal;
                  final barWidth = months >= 12 ? 7.0 : (months >= 6 ? 11.0 : 16.0);
                  const maxBarHeight = 122.0;

                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _BarStick(
                              width: barWidth,
                              height: math.max(
                                s.income > 0 ? 4.0 : 0.0,
                                incomeRatio * maxBarHeight,
                              ),
                              color: AppColors.primary,
                            ),
                            SizedBox(width: months >= 12 ? 2 : 4),
                            _BarStick(
                              width: barWidth,
                              height: math.max(
                                s.expense > 0 ? 4.0 : 0.0,
                                expenseRatio * maxBarHeight,
                              ),
                              color: AppColors.danger,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          s.label,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: TextStyle(
                            fontSize: months >= 12 ? 9.5 : 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(growable: false),
              ),
            ),
        ],
      ),
    );
  }
}

class _BarStick extends StatelessWidget {
  const _BarStick({
    required this.width,
    required this.height,
    required this.color,
  });

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.textGrey,
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── Interactive Line Chart (Income / Outcome)
class _TrendLineChartCard extends StatelessWidget {
  const _TrendLineChartCard({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.labels,
    required this.values,
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.onExport,
  });

  final String title;
  final String subtitle;
  final Color color;
  final List<String> labels;
  final List<int> values;
  final int? selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final ValueChanged<_ExportFormat> onExport;

  int get _effectiveSelected {
    if (selectedIndex != null && selectedIndex! < values.length) {
      return selectedIndex!;
    }
    for (int i = values.length - 1; i >= 0; i--) {
      if (values[i] > 0) return i;
    }
    return values.isEmpty ? 0 : values.length - 1;
  }

  @override
  Widget build(BuildContext context) {
    final hasData = values.any((v) => v > 0);
    final sel = _effectiveSelected;
    final selLabel = labels.isEmpty ? '' : labels[sel];
    final selValue = values.isEmpty ? 0 : values[sel];

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.onSurface(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textLight,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasData)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$selLabel: ${formatRupiah(selValue)}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              _ChartExportMenu(onSelected: onExport),
            ],
          ),
          const SizedBox(height: 14),
          if (!hasData)
            const _EmptyChartState(
              message: 'Belum ada data transaksi pada periode ini.',
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) => _handleTouch(
                    details.localPosition.dx,
                    constraints.maxWidth,
                  ),
                  onHorizontalDragUpdate: (details) => _handleTouch(
                    details.localPosition.dx,
                    constraints.maxWidth,
                  ),
                  child: SizedBox(
                    height: 184,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _LineChartPainter(
                        color: color,
                        labels: labels,
                        values: values,
                        selectedIndex: sel,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  void _handleTouch(double dx, double totalWidth) {
    if (values.isEmpty) return;
    const plotLeft = 42.0;
    const plotRightPad = 14.0;
    final plotWidth = math.max(1.0, totalWidth - plotLeft - plotRightPad);
    final clamped = (dx - plotLeft).clamp(0.0, plotWidth);
    if (values.length == 1) {
      onSelectIndex(0);
      return;
    }
    final step = plotWidth / (values.length - 1);
    final index = (clamped / step).round().clamp(0, values.length - 1);
    onSelectIndex(index);
  }
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter({
    required this.color,
    required this.labels,
    required this.values,
    required this.selectedIndex,
  });

  final Color color;
  final List<String> labels;
  final List<int> values;
  final int selectedIndex;

  static const _top = 24.0;
  static const _bottomPad = 28.0;
  static const _plotLeft = 42.0;
  static const _plotRightPad = 14.0;

  double _niceMax(int rawMax) {
    if (rawMax <= 0) return 1000000;
    final exp = math.pow(10, (math.log(rawMax) / math.ln10).floor()).toDouble();
    final fraction = rawMax / exp;
    final niceFraction = fraction <= 1
        ? 1.0
        : (fraction <= 2
            ? 2.0
            : (fraction <= 5 ? 5.0 : 10.0));
    return niceFraction * exp;
  }

  String _formatAxis(double value) {
    if (value == 0) return '0';
    if (value >= 1000000) {
      final m = value / 1000000;
      return '${m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(0)}K';
    }
    return value.toStringAsFixed(0);
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset offset, {
    Color c = AppColors.textLight,
    double size = 10.5,
    FontWeight w = FontWeight.w500,
    bool center = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: size, color: c, fontWeight: w),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = center ? offset.dx - tp.width / 2 : offset.dx;
    tp.paint(canvas, Offset(dx, offset.dy));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final rawMax = values.reduce(math.max);
    final maxY = _niceMax(rawMax);
    final baseline = size.height - _bottomPad;
    final plotHeight = math.max(1.0, baseline - _top);
    final plotWidth = math.max(1.0, size.width - _plotLeft - _plotRightPad);

    final gridPaint = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;

    const ticks = 4;
    for (int i = 0; i <= ticks; i++) {
      final ratio = i / ticks;
      final y = baseline - ratio * plotHeight;
      canvas.drawLine(Offset(_plotLeft, y), Offset(size.width, y), gridPaint);
      _paintText(canvas, _formatAxis(maxY * ratio), Offset(0, y - 6));
    }

    final pts = List<Offset>.generate(values.length, (i) {
      final x = values.length == 1
          ? _plotLeft + plotWidth / 2
          : _plotLeft + (i / (values.length - 1)) * plotWidth;
      final y = baseline - (values[i] / maxY) * plotHeight;
      return Offset(x, y);
    });

    // Area fill
    if (pts.length > 1) {
      final area = Path()..moveTo(pts.first.dx, baseline);
      for (final p in pts) {
        area.lineTo(p.dx, p.dy);
      }
      area.lineTo(pts.last.dx, baseline);
      area.close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: 0.18),
              color.withValues(alpha: 0.01),
            ],
          ).createShader(Rect.fromLTWH(_plotLeft, _top, plotWidth, plotHeight)),
      );
    }

    // Line
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // Points & X-axis labels
    final showEvery = values.length > 8 ? 2 : 1;
    for (int i = 0; i < pts.length; i++) {
      canvas.drawCircle(pts[i], 3, Paint()..color = Colors.white);
      canvas.drawCircle(pts[i], 2.2, Paint()..color = color);
      if (i % showEvery == 0 || i == pts.length - 1) {
        _paintText(
          canvas,
          labels[i],
          Offset(pts[i].dx, baseline + 8),
          center: true,
          size: values.length >= 12 ? 9.5 : 11,
          c: i == selectedIndex ? AppColors.textDark : AppColors.textLight,
          w: i == selectedIndex ? FontWeight.w700 : FontWeight.w500,
        );
      }
    }

    // Selected indicator
    final sel = pts[selectedIndex.clamp(0, pts.length - 1)];
    final dotted = Paint()
      ..color = AppColors.textDark.withValues(alpha: 0.5)
      ..strokeWidth = 1.4;
    double y = sel.dy;
    while (y < baseline) {
      canvas.drawLine(
        Offset(sel.dx, y),
        Offset(sel.dx, math.min(y + 3, baseline)),
        dotted,
      );
      y += 6;
    }
    canvas.drawCircle(sel, 5.5, Paint()..color = Colors.white);
    canvas.drawCircle(sel, 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter old) =>
      old.color != color ||
      old.selectedIndex != selectedIndex ||
      old.values != values;
}

// ───────────────────────── Activity Donut Chart
class _BreakdownSlice {
  const _BreakdownSlice({
    required this.label,
    required this.amount,
    required this.ratio,
    required this.color,
  });

  final String label;
  final int amount;
  final double ratio;
  final Color color;
}

class _ActivityChartCard extends StatelessWidget {
  const _ActivityChartCard({
    required this.slices,
    required this.totalOutcome,
    required this.mode,
    required this.selectedIndex,
    required this.onModeChanged,
    required this.onSelectSlice,
    required this.onExport,
  });

  final List<_BreakdownSlice> slices;
  final int totalOutcome;
  final _BreakdownMode mode;
  final int? selectedIndex;
  final ValueChanged<_BreakdownMode> onModeChanged;
  final ValueChanged<int> onSelectSlice;
  final ValueChanged<_ExportFormat> onExport;

  @override
  Widget build(BuildContext context) {
    final selected = selectedIndex != null ? slices[selectedIndex!] : null;
    final centerTitle = selected != null
        ? '${(selected.ratio * 100).toStringAsFixed(0)}%'
        : 'Outcome';
    final centerValue = selected != null
        ? formatRupiah(selected.amount)
        : formatRupiah(totalOutcome);

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Spending Breakdown',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface(context),
                  ),
                ),
              ),
              _ModeToggle(mode: mode, onChanged: onModeChanged),
              const SizedBox(width: 8),
              _ChartExportMenu(onSelected: onExport),
            ],
          ),
          const SizedBox(height: 16),
          if (slices.isEmpty)
            const _EmptyChartState(
              message: 'Belum ada pengeluaran pada periode ini.',
            )
          else
            Row(
              children: [
                SizedBox(
                  width: 140,
                  height: 140,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(140, 140),
                        painter: _DonutPainter(
                          slices: slices,
                          selectedIndex: selectedIndex,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              centerTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textGrey,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              centerValue,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.onSurface(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: slices.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final s = entry.value;
                      final isSelected = selectedIndex == idx;
                      final pct = (s.ratio * 100).toStringAsFixed(0);
                      return InkWell(
                        onTap: () => onSelectSlice(idx),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 4,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: s.color,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '$pct% ${s.label}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: isSelected
                                        ? s.color
                                        : AppColors.onSurface(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(growable: false),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.mode, required this.onChanged});

  final _BreakdownMode mode;
  final ValueChanged<_BreakdownMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.scaffoldBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TogglePill(
            label: 'Kategori',
            selected: mode == _BreakdownMode.category,
            onTap: () => onChanged(_BreakdownMode.category),
          ),
          _TogglePill(
            label: 'Wallet',
            selected: mode == _BreakdownMode.wallet,
            onTap: () => onChanged(_BreakdownMode.wallet),
          ),
        ],
      ),
    );
  }
}

class _TogglePill extends StatelessWidget {
  const _TogglePill({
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppColors.surface(context) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? AppColors.onSurface(context)
                : AppColors.subtext(context),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.slices,
    required this.selectedIndex,
  });

  final List<_BreakdownSlice> slices;
  final int? selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = math.min(size.width, size.height) / 2 - 14;
    double start = -math.pi / 2;

    for (int i = 0; i < slices.length; i++) {
      final slice = slices[i];
      final sweep = slice.ratio * 2 * math.pi;
      final isSelected = selectedIndex == i;
      final paint = Paint()
        ..color = selectedIndex == null || isSelected
            ? slice.color
            : slice.color.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 26 : 22
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: baseRadius),
        start,
        sweep,
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.slices != slices || old.selectedIndex != selectedIndex;
}

// ───────────────────────── My Goals
class _MyGoalsCard extends StatelessWidget {
  const _MyGoalsCard({
    required this.goals,
    required this.onAddGoal,
    required this.onTapGoal,
  });

  final List<SavingGoal> goals;
  final VoidCallback onAddGoal;
  final ValueChanged<SavingGoal> onTapGoal;

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'My Goals',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onSurface(context),
                ),
              ),
              InkWell(
                onTap: onAddGoal,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: AppColors.scaffoldBg(context),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.cardBorder(context)),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: AppColors.onSurface(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (goals.isEmpty)
            const _EmptyChartState(
              message: 'Belum ada saving goal. Tekan + untuk membuat goal baru.',
            )
          else
            ...goals.asMap().entries.map((entry) {
              final idx = entry.key;
              final goal = entry.value;
              final color = _chartPalette[idx % _chartPalette.length];
              return Padding(
                padding: EdgeInsets.only(
                  bottom: idx == goals.length - 1 ? 0 : 16,
                ),
                child: _GoalItem(
                  goal: goal,
                  color: color,
                  onTap: () => onTapGoal(goal),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _GoalItem extends StatelessWidget {
  const _GoalItem({
    required this.goal,
    required this.color,
    required this.onTap,
  });

  final SavingGoal goal;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pct = goal.progressLabel;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    goal.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onSurface(context),
                    ),
                  ),
                ),
                Text(
                  pct,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: goal.progress,
                minHeight: 10,
                backgroundColor: AppColors.trackColor(context),
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                '${formatRupiah(goal.savedAmount)} / ${formatRupiah(goal.targetAmount)}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textGrey,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyChartState extends StatelessWidget {
  const _EmptyChartState({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
      decoration: BoxDecoration(
        color: AppColors.mutedSurface(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: AppColors.subtext(context)),
      ),
    );
  }
}
