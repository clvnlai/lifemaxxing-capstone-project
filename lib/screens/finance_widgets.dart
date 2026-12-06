import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:lifemaxxing/screens/health_widgets.dart';

const finExpenseCats = [
  'Food',
  'Transport',
  'Study',
  'Bills',
  'Shopping',
  'Entertainment',
  'Health',
  'Other',
];
const finIncomeCats = ['Allowance', 'Salary', 'Other'];

const finCatIcons = <String, IconData>{
  'Food': Icons.restaurant_outlined,
  'Transport': Icons.directions_bus_outlined,
  'Study': Icons.menu_book_outlined,
  'Bills': Icons.receipt_long_outlined,
  'Shopping': Icons.shopping_bag_outlined,
  'Entertainment': Icons.movie_outlined,
  'Health': Icons.favorite_outline,
  'Allowance': Icons.savings_outlined,
  'Salary': Icons.work_outline,
  'Other': Icons.category_outlined,
};

const finQuick = <(String, double, String)>[
  ('Coffee', 8.0, 'Food'),
  ('Lunch', 12.0, 'Food'),
  ('Transport', 5.0, 'Transport'),
  ('Snacks', 6.0, 'Food'),
  ('Groceries', 30.0, 'Shopping'),
];

const finMonthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December'
];
const finMonthShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec'
];
const finWeekShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

const finCatColors = <Color>[
  Color(0xFF111418),
  Color(0xFF14213D),
  Color(0xFF3D4A66),
  Color(0xFF5B6B85),
  Color(0xFF7C8AA5),
  Color(0xFF9AA3B2),
  Color(0xFFB8BFCC),
  Color(0xFFD3D7E0),
];

const finTitle =
    TextStyle(color: hInk, fontSize: 16, fontWeight: FontWeight.w700);
const finSub = TextStyle(color: hMuted, fontSize: 12);

DateTime finDay(DateTime d) => DateTime(d.year, d.month, d.day);

double finNum(dynamic v) => v is num ? v.toDouble() : 0.0;

String finShort(num n) =>
    n % 1 == 0 ? n.toInt().toString() : n.toStringAsFixed(2);

String finMoney(num n) {
  final parts = n.abs().toStringAsFixed(2).split('.');
  final whole = parts[0];
  final b = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) b.write(',');
    b.write(whole[i]);
  }
  return '${n < 0 ? '-' : ''}RM $b.${parts[1]}';
}

class FinTx {
  final String id;
  final bool income;
  final double amount;
  final String category;
  final String note;
  final DateTime date;
  final DateTime created;
  final Map<String, dynamic> raw;

  FinTx({
    required this.id,
    required this.income,
    required this.amount,
    required this.category,
    required this.note,
    required this.date,
    required this.created,
    required this.raw,
  });

  factory FinTx.from(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    final ts = m['date'];
    final date = ts is Timestamp ? finDay(ts.toDate()) : DateTime(2000);
    final cs = m['createdAt'];
    return FinTx(
      id: d.id,
      income: m['type'] == 'income',
      amount: finNum(m['amount']),
      category: (m['category'] ?? 'Other') as String,
      note: (m['note'] ?? '') as String,
      date: date,
      created: cs is Timestamp ? cs.toDate() : date,
      raw: m,
    );
  }
}

class FinHeroCard extends StatelessWidget {
  final double balance;
  final double? changePct;
  final String period;

  const FinHeroCard({
    super.key,
    required this.balance,
    required this.changePct,
    required this.period,
  });

  @override
  Widget build(BuildContext context) {
    final pct = changePct;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: hInk,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24),
                ),
                child: const Icon(Icons.account_balance_wallet_outlined,
                    size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Balance',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600)),
                    Text(period,
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              finMoney(balance),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 12),
          if (pct != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(28),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(pct <= 0 ? Icons.arrow_downward : Icons.arrow_upward,
                      size: 14, color: Colors.white),
                  const SizedBox(width: 5),
                  Text(
                    'Spending ${pct <= 0 ? 'down' : 'up'} ${pct.abs().round()}% vs last month',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            )
          else
            const Text('Income minus spending',
                style: TextStyle(color: Colors.white54, fontSize: 12)),
        ],
      ),
    );
  }
}

class FinStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String sub;

  const FinStatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return HCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: hBorder),
                ),
                child: Icon(icon, size: 16, color: hInk),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: finSub)),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: const TextStyle(
                    color: hInk, fontSize: 20, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 2),
          Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: finSub),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Trend chart: this month vs last month (cumulative)
// ---------------------------------------------------------------------------

double _niceMax(double m) {
  if (m <= 0) return 100;
  final mag = pow(10, (log(m) / ln10).floor()).toDouble();
  final f = m / mag;
  final nf = f <= 1 ? 1 : f <= 2 ? 2 : f <= 5 ? 5 : 10;
  return nf * mag;
}

String _axis(double v) =>
    v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0);

void _text(Canvas c, String s, Offset o,
    {bool alignRight = false, bool center = false}) {
  final tp = TextPainter(
    text: TextSpan(
        text: s, style: const TextStyle(color: hMuted, fontSize: 10)),
    textDirection: TextDirection.ltr,
  )..layout();
  var dx = o.dx;
  if (alignRight) dx -= tp.width;
  if (center) dx -= tp.width / 2;
  tp.paint(c, Offset(dx, o.dy - tp.height / 2));
}

class FinTrendCard extends StatelessWidget {
  final List<double> current;
  final List<double> previous;
  final int days;

  const FinTrendCard({
    super.key,
    required this.current,
    required this.previous,
    required this.days,
  });

  Widget _legend(Color c, String t) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c),
          ),
          const SizedBox(width: 5),
          Text(t, style: finSub),
        ],
      );

  @override
  Widget build(BuildContext context) {
    var m = 0.0;
    if (current.isNotEmpty) m = max(m, current.last);
    if (previous.isNotEmpty) m = max(m, previous.last);
    return HCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Spending trend', style: finTitle)),
              _legend(hInk, 'This month'),
              const SizedBox(width: 12),
              _legend(const Color(0xFF9AA3B2), 'Last month'),
            ],
          ),
          const SizedBox(height: 2),
          const Text('Cumulative spending by day', style: finSub),
          const SizedBox(height: 12),
          SizedBox(
            height: 190,
            width: double.infinity,
            child: CustomPaint(
              painter: _TrendPainter(current, previous, days, _niceMax(m)),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<double> current;
  final List<double> previous;
  final int days;
  final double maxY;

  _TrendPainter(this.current, this.previous, this.days, this.maxY);

  Offset _pt(int i, double v, Rect r) {
    final x = days <= 1 ? r.left : r.left + r.width * i / (days - 1);
    final y = r.bottom - r.height * (v / maxY).clamp(0.0, 1.0).toDouble();
    return Offset(x, y);
  }

  Path _path(List<double> v, Rect r) {
    final p = Path();
    for (var i = 0; i < v.length; i++) {
      final o = _pt(i, v[i], r);
      if (i == 0) {
        p.moveTo(o.dx, o.dy);
      } else {
        p.lineTo(o.dx, o.dy);
      }
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    const left = 46.0;
    const rightPad = 8.0;
    const topPad = 8.0;
    const bottomPad = 22.0;
    final r = Rect.fromLTRB(
        left, topPad, size.width - rightPad, size.height - bottomPad);

    final grid = Paint()
      ..color = hBorder
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = r.bottom - r.height * i / 3;
      canvas.drawLine(Offset(r.left, y), Offset(r.right, y), grid);
      _text(canvas, 'RM ${_axis(maxY * i / 3)}', Offset(left - 6, y),
          alignRight: true);
    }

    for (final d in const [1, 8, 15, 22, 29]) {
      if (d > days) continue;
      final x = r.left + r.width * (d - 1) / (days - 1);
      _text(canvas, '$d', Offset(x, r.bottom + 12), center: true);
    }

    if (previous.length > 1) {
      canvas.drawPath(
        _path(previous, r),
        Paint()
          ..color = const Color(0xFF9AA3B2)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }

    if (current.isNotEmpty) {
      if (current.length > 1) {
        canvas.drawPath(
          _path(current, r),
          Paint()
            ..color = hInk
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round,
        );
      }
      final p = _pt(current.length - 1, current.last, r);
      canvas.drawCircle(p, 5, Paint()..color = Colors.white);
      canvas.drawCircle(
        p,
        5,
        Paint()
          ..color = hInk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class FinCategoryCard extends StatelessWidget {
  final List<MapEntry<String, double>> entries; // sorted, biggest first

  const FinCategoryCard({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    final total = entries.fold<double>(0, (s, e) => s + e.value);
    final values = [for (final e in entries) e.value];
    final colors = [
      for (var i = 0; i < entries.length; i++)
        finCatColors[i % finCatColors.length]
    ];

    return HCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Spending by category', style: finTitle),
          const SizedBox(height: 2),
          Text('Total ${finMoney(total)}', style: finSub),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 132,
                height: 132,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(132, 132),
                      painter: _DonutPainter(values, colors),
                    ),
                    SizedBox(
                      width: 84,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(finMoney(total),
                                style: const TextStyle(
                                    color: hInk,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700)),
                            const Text('spent', style: finSub),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    for (var i = 0; i < entries.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: colors[i],
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(entries[i].key,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          color: hInk,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600)),
                                  Text(finMoney(entries[i].value),
                                      style: const TextStyle(
                                          color: hMuted, fontSize: 11)),
                                ],
                              ),
                            ),
                            Text(
                              '${(entries[i].value / total * 100).round()}%',
                              style: const TextStyle(
                                  color: hInk,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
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

class _DonutPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;

  _DonutPainter(this.values, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 22.0;
    final total = values.fold<double>(0, (a, b) => a + b);
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: min(size.width, size.height) / 2 - stroke / 2,
    );

    canvas.drawArc(
      rect,
      0,
      2 * pi,
      false,
      Paint()
        ..color = hBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (total <= 0) return;

    final gap = values.length > 1 ? 0.05 : 0.0;
    var start = -pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / total * 2 * pi;
      canvas.drawArc(
        rect,
        start + gap / 2,
        max(sweep - gap, 0.02),
        false,
        Paint()
          ..color = colors[i]
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}