import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_colors.dart';

const _blue = Color(0xFF0066FF);
const _yellow = Color(0xFFFFCC00);
const _red = Color(0xFFE61E1E);

class AnalyticsPage extends StatelessWidget {
  const AnalyticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Analytics',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: Colors.black,
                    height: 1.1,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'See where your money flow',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textGrey),
                ),
              ],
            ),
          ),
          SizedBox(height: 14),
          _ImportButton(),
          SizedBox(height: 16),
          _LineChartCard(
            title: 'Total Income',
            color: Color(0xFF4A8A5C),
          ),
          SizedBox(height: 16),
          _LineChartCard(
            title: 'Total Outcome',
            color: Color(0xFFD13C3C),
          ),
          SizedBox(height: 16),
          _ActivityChartCard(),
          SizedBox(height: 16),
          _MyGoalsCard(),
        ],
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}

// ───────────────────────── Import button
class _ImportButton extends StatelessWidget {
  const _ImportButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD5DAE1)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.file_upload_outlined, size: 18, color: AppColors.textDark),
          SizedBox(width: 8),
          Text(
            'Import Data',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Line chart card (Income / Outcome)
class _LineChartCard extends StatelessWidget {
  const _LineChartCard({required this.title, required this.color});
  final String title;
  final Color color;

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
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              const _RangeDropdown(),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 178,
            width: double.infinity,
            child: CustomPaint(painter: _LineChartPainter(color)),
          ),
        ],
      ),
    );
  }
}

class _RangeDropdown extends StatelessWidget {
  const _RangeDropdown();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Last 6 month',
            style: TextStyle(fontSize: 11, color: AppColors.textGrey),
          ),
          SizedBox(width: 4),
          Icon(Icons.keyboard_arrow_down_rounded,
              size: 16, color: AppColors.textGrey),
        ],
      ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter(this.color);
  final Color color;

  // Nilai dalam jutaan (1M - 5M)
  static const _values = [1.4, 2.75, 2.0, 3.4, 1.4, 5.0, 5.0];
  // Posisi x pada lebar referensi 324
  static const _xs = [36.0, 81.0, 132.0, 182.0, 233.0, 283.0, 324.0];
  static const _labels = ['Jan', 'Feb', 'Mar', 'May', 'Jun', 'Jul'];
  static const _selected = 3;

  static const _top = 8.0;
  static const _step = 35.0;
  static const _plotLeft = 24.0;

  void _text(Canvas canvas, String text, Offset offset,
      {Color c = AppColors.textLight,
      double size = 11,
      FontWeight w = FontWeight.w500,
      bool center = false}) {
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
    final grid = Paint()
      ..color = const Color(0xFFE5E9EE)
      ..strokeWidth = 1;

    // Grid + label sumbu Y
    for (int i = 0; i < 5; i++) {
      final y = _top + i * _step;
      canvas.drawLine(Offset(_plotLeft, y), Offset(size.width, y), grid);
      _text(canvas, '${5 - i}M', Offset(0, y - 7));
    }
    final baseline = _top + 4 * _step;

    final sx = size.width / 324.0;
    final pts = List.generate(_values.length, (i) {
      final y = _top + (5 - _values[i]) / 4 * (4 * _step);
      return Offset(_xs[i] * sx, y);
    });

    // Garis data
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // Label sumbu X
    for (int i = 0; i < _labels.length; i++) {
      _text(canvas, _labels[i], Offset(pts[i].dx, baseline + 8),
          center: true, size: 11.5);
    }

    // Titik terpilih + garis putus-putus
    final sel = pts[_selected];
    final dotted = Paint()
      ..color = Colors.black
      ..strokeWidth = 2;
    double y = sel.dy;
    while (y < baseline) {
      canvas.drawLine(Offset(sel.dx, y),
          Offset(sel.dx, math.min(y + 2.5, baseline)), dotted);
      y += 5;
    }
    canvas.drawCircle(sel, 5, Paint()..color = Colors.black);
    _text(canvas, 'Rp 3.292.234', Offset(sel.dx, sel.dy - 22),
        c: color, size: 11, w: FontWeight.w700);
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter old) => old.color != color;
}

// ───────────────────────── Activity pie chart
class _ActivityChartCard extends StatelessWidget {
  const _ActivityChartCard();

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Activity Chart',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              SizedBox(
                width: 144,
                height: 144,
                child: CustomPaint(painter: _PiePainter()),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _LegendItem(color: _blue, text: 'XX% Monthly Expanses'),
                    SizedBox(height: 10),
                    _LegendItem(color: AppColors.primary, text: 'XX% Wallet 1'),
                    SizedBox(height: 10),
                    _LegendItem(color: _yellow, text: 'XX% Daily Expanses'),
                    SizedBox(height: 10),
                    _LegendItem(color: _red, text: 'XX% Etc'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.text});
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 10, height: 10, color: color),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _PiePainter extends CustomPainter {
  // (sudut sapuan dalam derajat, warna) — searah jarum jam dari jam 12
  static const _slices = <(double, Color)>[
    (20, _blue),
    (56, _red),
    (51, _blue),
    (113, AppColors.primary),
    (60, _yellow),
    (60, _red),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    double start = -math.pi / 2;
    for (final s in _slices) {
      final sweep = s.$1 * math.pi / 180;
      canvas.drawArc(rect, start, sweep, true, Paint()..color = s.$2);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ───────────────────────── My Goals
class _MyGoalsCard extends StatelessWidget {
  const _MyGoalsCard();

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'My Goals',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F5F8),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.add_rounded,
                    size: 16, color: AppColors.textDark),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _GoalItem(color: _blue),
          const SizedBox(height: 18),
          const _GoalItem(color: AppColors.primary),
          const SizedBox(height: 18),
          const _GoalItem(color: _yellow),
          const SizedBox(height: 18),
          const _GoalItem(color: _red),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _GoalItem extends StatelessWidget {
  const _GoalItem({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Goals 1',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: 0.667,
            minHeight: 10,
            backgroundColor: const Color(0xFFE9ECEF),
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
        const SizedBox(height: 8),
        const Align(
          alignment: Alignment.centerRight,
          child: Text(
            'Rp 2.000.000 / 3.000.000',
            style: TextStyle(fontSize: 11, color: AppColors.textGrey),
          ),
        ),
      ],
    );
  }
}
