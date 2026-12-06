import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../domain/data/who_growth_standards.dart';
import '../../../../domain/models/baby_profile.dart';
import '../../../../domain/models/trends_models.dart';
import '../../../../domain/utils/trends_calculator.dart';
import '../../../core/theme/nurtur_colors.dart';

/// Stacked daily bar chart for Night (`lilac`) + Day (`sky`) sleep with dashed
/// average reference line.
class SleepStackedBarChart extends StatelessWidget {
  const SleepStackedBarChart({
    required this.buckets,
    required this.avgPerDay,
    super.key,
  });

  final List<DailySleepBucket> buckets;
  final Duration avgPerDay;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    return SizedBox(
      height: 150,
      width: double.infinity,
      child: CustomPaint(
        painter: _SleepBarPainter(
          buckets: buckets,
          avgHours: avgPerDay.inMinutes / 60.0,
          nightColor: colors.lilac,
          dayColor: colors.sky,
          lineColor: colors.line,
          avgLineColor: colors.coral,
          labelColor: colors.inkSoft,
        ),
      ),
    );
  }
}

class _SleepBarPainter extends CustomPainter {
  const _SleepBarPainter({
    required this.buckets,
    required this.avgHours,
    required this.nightColor,
    required this.dayColor,
    required this.lineColor,
    required this.avgLineColor,
    required this.labelColor,
  });

  final List<DailySleepBucket> buckets;
  final double avgHours;
  final Color nightColor;
  final Color dayColor;
  final Color lineColor;
  final Color avgLineColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;
    const bottomPad = 20.0;
    const topPad = 10.0;
    final chartH = size.height - bottomPad - topPad;

    var maxHours = 12.0;
    for (final b in buckets) {
      final h = b.total.inMinutes / 60.0;
      if (h > maxHours) maxHours = h;
    }
    maxHours = (maxHours / 2).ceil() * 2.0;

    final baselineY = topPad + chartH;
    final axisPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, baselineY), Offset(size.width, baselineY), axisPaint);

    final slotW = size.width / buckets.length;
    final barW = math.min(22.0, slotW * 0.62);
    final nightPaint = Paint()..color = nightColor;
    final dayPaint = Paint()..color = dayColor;

    for (var i = 0; i < buckets.length; i++) {
      final b = buckets[i];
      final cx = slotW * i + slotW / 2;
      final left = cx - barW / 2;

      final nightH = ((b.night.inMinutes / 60.0) / maxHours) * chartH;
      final dayH = ((b.day.inMinutes / 60.0) / maxHours) * chartH;

      if (nightH > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, baselineY - nightH, barW, nightH),
            const Radius.circular(4),
          ),
          nightPaint,
        );
      }
      if (dayH > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, baselineY - nightH - dayH, barW, dayH),
            const Radius.circular(4),
          ),
          dayPaint,
        );
      }

      if (buckets.length <= 14 || i % 5 == 0 || i == buckets.length - 1) {
        final tp = TextPainter(
          text: TextSpan(
            text: '${b.dayLocal.day}',
            style: TextStyle(fontSize: 10, color: labelColor),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(cx - tp.width / 2, baselineY + 4));
      }
    }

    if (avgHours > 0) {
      final avgY = baselineY - (avgHours / maxHours) * chartH;
      final dashPaint = Paint()
        ..color = avgLineColor
        ..strokeWidth = 1.5;
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(
          Offset(x, avgY),
          Offset(math.min(x + 4, size.width), avgY),
          dashPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SleepBarPainter oldDelegate) => true;
}

/// 24-Hour Pattern Strip plotting exact local sleep blocks and feed dots.
class Pattern24hStripChart extends StatelessWidget {
  const Pattern24hStripChart({required this.days, super.key});

  final List<Pattern24hDay> days;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    final visibleDays = days.length > 14 ? days.sublist(days.length - 14) : days;

    return Column(
      children: [
        for (final day in visibleDays.reversed) ...[
          Row(
            children: [
              SizedBox(
                width: 38,
                child: Text(
                  '${day.dayLocal.month}/${day.dayLocal.day}',
                  style: textTheme.bodySmall?.copyWith(fontSize: 11),
                ),
              ),
              Expanded(
                child: SizedBox(
                  height: 16,
                  child: CustomPaint(
                    painter: _PatternRowPainter(
                      day: day,
                      trackColor: colors.surfaceSoft,
                      nightColor: colors.lilac,
                      napColor: colors.sky,
                      feedDotColor: colors.coral,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        Padding(
          padding: const EdgeInsets.only(left: 38, top: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final h in const ['00:00', '06:00', '12:00', '18:00', '24:00'])
                Text(h, style: textTheme.bodySmall?.copyWith(fontSize: 10)),
            ],
          ),
        ),
      ],
    );
  }
}

class _PatternRowPainter extends CustomPainter {
  const _PatternRowPainter({
    required this.day,
    required this.trackColor,
    required this.nightColor,
    required this.napColor,
    required this.feedDotColor,
  });

  final Pattern24hDay day;
  final Color trackColor;
  final Color nightColor;
  final Color napColor;
  final Color feedDotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final trackPaint = Paint()..color = trackColor;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(6),
      ),
      trackPaint,
    );

    for (final block in day.sleepBlocks) {
      final left = (block.startMinute / 1440.0) * size.width;
      final right = (block.endMinute / 1440.0) * size.width;
      final paint = Paint()..color = block.isNight ? nightColor : napColor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(left, 2, math.max(right, left + 2), size.height - 2),
          const Radius.circular(4),
        ),
        paint,
      );
    }

    final dotPaint = Paint()..color = feedDotColor;
    for (final minute in day.feedMinutes) {
      final cx = (minute / 1440.0) * size.width;
      canvas.drawCircle(Offset(cx, size.height / 2), 3, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_PatternRowPainter oldDelegate) => true;
}

/// Offline WHO Growth Curve chart (`P3`–`P97` bands + baby's plotted points).
class WhoGrowthChart extends StatelessWidget {
  const WhoGrowthChart({
    required this.gender,
    required this.metric,
    required this.points,
    super.key,
  });

  final BabyGender gender;
  final GrowthMetric metric;
  final List<GrowthPlotPoint> points;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final curve = WhoGrowthStandards.curveFor(gender, metric);
    final maxAge = points.isEmpty
        ? 24.0
        : math.max(12.0, math.min(60.0, points.last.ageMonths + 6.0));
    final visibleCurve = curve.where((r) => r.month <= maxAge + 6).toList();

    return SizedBox(
      height: 170,
      width: double.infinity,
      child: CustomPaint(
        painter: _WhoChartPainter(
          curve: visibleCurve,
          points: points,
          maxMonth: maxAge,
          bandOuter: colors.sage.withValues(alpha: 0.35),
          bandInner: colors.sage.withValues(alpha: 0.65),
          p50Color: colors.inkSoft,
          pointColor: colors.coral,
          lineColor: colors.line,
        ),
      ),
    );
  }
}

class _WhoChartPainter extends CustomPainter {
  const _WhoChartPainter({
    required this.curve,
    required this.points,
    required this.maxMonth,
    required this.bandOuter,
    required this.bandInner,
    required this.p50Color,
    required this.pointColor,
    required this.lineColor,
  });

  final List<WhoCurveRow> curve;
  final List<GrowthPlotPoint> points;
  final double maxMonth;
  final Color bandOuter;
  final Color bandInner;
  final Color p50Color;
  final Color pointColor;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (curve.length < 2) return;
    final minVal = curve.first.p3 * 0.9;
    final maxVal = curve.last.p97 * 1.05;

    Offset project(double month, double val) {
      final x = (month.clamp(0, maxMonth) / maxMonth) * size.width;
      final t = ((val - minVal) / (maxVal - minVal)).clamp(0.0, 1.0);
      final y = size.height - t * size.height;
      return Offset(x, y);
    }

    Path buildBand(
      double Function(WhoCurveRow) lower,
      double Function(WhoCurveRow) upper,
    ) {
      final path = Path();
      for (var i = 0; i < curve.length; i++) {
        final pt = project(curve[i].month, upper(curve[i]));
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      for (var i = curve.length - 1; i >= 0; i--) {
        final pt = project(curve[i].month, lower(curve[i]));
        path.lineTo(pt.dx, pt.dy);
      }
      path.close();
      return path;
    }

    canvas.drawPath(
      buildBand((r) => r.p3, (r) => r.p97),
      Paint()..color = bandOuter,
    );
    canvas.drawPath(
      buildBand((r) => r.p15, (r) => r.p85),
      Paint()..color = bandInner,
    );

    final p50Path = Path();
    for (var i = 0; i < curve.length; i++) {
      final pt = project(curve[i].month, curve[i].p50);
      if (i == 0) {
        p50Path.moveTo(pt.dx, pt.dy);
      } else {
        p50Path.lineTo(pt.dx, pt.dy);
      }
    }
    canvas.drawPath(
      p50Path,
      Paint()
        ..color = p50Color
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
    );

    if (points.isNotEmpty) {
      final linePaint = Paint()
        ..color = pointColor
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke;
      final dotPaint = Paint()..color = pointColor;
      final userPath = Path();
      for (var i = 0; i < points.length; i++) {
        final pt = project(points[i].ageMonths, points[i].valueMetric);
        if (i == 0) {
          userPath.moveTo(pt.dx, pt.dy);
        } else {
          userPath.lineTo(pt.dx, pt.dy);
        }
        canvas.drawCircle(pt, 4.5, dotPaint);
      }
      if (points.length > 1) {
        canvas.drawPath(userPath, linePaint);
      }
    }
  }

  @override
  bool shouldRepaint(_WhoChartPainter oldDelegate) => true;
}

/// Mon–Sun Monthly Cycle Calendar for Mother's View.
class CycleCalendarCard extends StatelessWidget {
  const CycleCalendarCard({
    required this.month,
    required this.summary,
    required this.onPrevMonth,
    required this.onNextMonth,
    super.key,
  });

  final DateTime month;
  final CycleSummary summary;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;

  static const _monthNames = [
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
    'December',
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();

    final firstOfMonth = DateTime(month.year, month.month, 1);
    final leadingBlanks = firstOfMonth.weekday - 1; // Mon=1 -> 0 blanks
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: onPrevMonth,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    '${_monthNames[month.month - 1]} ${month.year}',
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: onNextMonth,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final wd in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                  Expanded(
                    child: Text(
                      wd,
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
              ),
              itemCount: totalCells,
              itemBuilder: (context, index) {
                final dayNum = index - leadingBlanks + 1;
                if (dayNum < 1 || dayNum > daysInMonth) {
                  return const SizedBox.shrink();
                }
                final date = DateTime(month.year, month.month, dayNum);
                final kind = TrendsCalculator.classifyCalendarDay(
                  date,
                  summary,
                  now,
                );

                Color? bg;
                Border? border;
                Color fg = colors.ink;

                switch (kind) {
                  case CycleDayKind.loggedPeriod:
                    bg = colors.coral;
                    fg = colors.onCoral;
                  case CycleDayKind.predictedPeriod:
                    bg = colors.peach;
                    border = Border.all(color: colors.coral);
                  case CycleDayKind.fertileWindow:
                    bg = colors.sage;
                  case CycleDayKind.ovulation:
                    bg = colors.sage;
                    border = Border.all(color: colors.ink, width: 1.8);
                  case CycleDayKind.none:
                    bg = null;
                }

                return Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: bg,
                    border: border,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$dayNum',
                    style: textTheme.bodySmall?.copyWith(color: fg),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _LegendDot(color: colors.coral, label: 'Period'),
                _LegendDot(
                  color: colors.peach,
                  borderColor: colors.coral,
                  label: 'Predicted',
                ),
                _LegendDot(color: colors.sage, label: 'Fertile'),
                _LegendDot(
                  color: colors.sage,
                  borderColor: colors.ink,
                  label: 'Ovulation',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    this.borderColor,
  });

  final Color color;
  final Color? borderColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: borderColor != null ? Border.all(color: borderColor!) : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
