import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../logic/insights.dart';

/// Which metric curve to emphasize on [InteractiveSplineChart].
enum ChartMetric { profit, sales, expenses }

/// Smooth interactive spline/area chart supporting both dark hero surfaces
/// (white curve) and light cards (ink or semantic curve + optional dashed
/// secondary expense line).
class InteractiveSplineChart extends StatefulWidget {
  const InteractiveSplineChart({
    super.key,
    required this.points,
    required this.labelBuilder,
    this.metric = ChartMetric.sales,
    this.onDark = false,
    this.height = 148,
    this.showAxisLabels = true,
    this.showSecondaryExpense = false,
    this.emptyHint,
  });

  final List<ChartPoint> points;
  final String Function(ChartPoint point) labelBuilder;
  final ChartMetric metric;
  final bool onDark;
  final double height;
  final bool showAxisLabels;
  final bool showSecondaryExpense;
  final String? emptyHint;

  @override
  State<InteractiveSplineChart> createState() => _InteractiveSplineChartState();
}

class _InteractiveSplineChartState extends State<InteractiveSplineChart> {
  int? _activeIndex;

  int _valueOf(ChartPoint p) => switch (widget.metric) {
        ChartMetric.profit => p.profitCents,
        ChartMetric.sales => p.salesCents,
        ChartMetric.expenses => p.expenseCents,
      };

  Color get _lineColor {
    if (widget.onDark) return AngkorTheme.white;
    return switch (widget.metric) {
      ChartMetric.profit => AngkorTheme.dark,
      ChartMetric.sales => AngkorTheme.success,
      ChartMetric.expenses => AngkorTheme.dark,
    };
  }

  void _updateIndex(double localX, double width) {
    final n = widget.points.length;
    if (n == 0 || width <= 0) return;
    final clamped = localX.clamp(0.0, width);
    final idx =
        n == 1 ? 0 : ((clamped / width) * (n - 1)).round().clamp(0, n - 1);
    if (idx != _activeIndex) {
      HapticFeedback.selectionClick();
      setState(() => _activeIndex = idx);
    }
  }

  @override
  void didUpdateWidget(covariant InteractiveSplineChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.points.length != widget.points.length ||
        oldWidget.metric != widget.metric) {
      _activeIndex = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pts = widget.points;
    final values = [for (final p in pts) _valueOf(p)];
    final secondary =
        widget.showSecondaryExpense && widget.metric == ChartMetric.sales
            ? [for (final p in pts) p.expenseCents]
            : const <int>[];
    final hasAnyData =
        values.any((v) => v != 0) || secondary.any((v) => v != 0);
    final reduce = MediaQuery.of(context).disableAnimations;

    final selected = _activeIndex != null && _activeIndex! < pts.length
        ? pts[_activeIndex!]
        : null;

    final labelIndices = _pickAxisIndices(pts.length);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _updateIndex(d.localPosition.dx, w),
                onHorizontalDragStart: (d) =>
                    _updateIndex(d.localPosition.dx, w),
                onHorizontalDragUpdate: (d) =>
                    _updateIndex(d.localPosition.dx, w),
                onTapUp: (_) {},
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    TweenAnimationBuilder<double>(
                      key: ValueKey(
                          '${widget.metric}_${pts.length}_${values.hashCode}'),
                      tween:
                          Tween<double>(begin: reduce ? 1.0 : 0.0, end: 1.0),
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      builder: (_, progress, _) => CustomPaint(
                        size: Size(w, h),
                        painter: _SplinePainter(
                          values: values,
                          secondaryValues: secondary,
                          lineColor: _lineColor,
                          onDark: widget.onDark,
                          activeIndex: _activeIndex,
                          progress: progress,
                          hasData: hasAnyData,
                        ),
                      ),
                    ),
                    if (selected != null && _activeIndex != null)
                      _TooltipPill(
                        point: selected,
                        valueCents: _valueOf(selected),
                        dateLabel: widget.labelBuilder(selected),
                        index: _activeIndex!,
                        total: pts.length,
                        maxWidth: w,
                        onDark: widget.onDark,
                      ),
                    if (!hasAnyData && widget.emptyHint != null)
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: widget.onDark
                                ? AngkorTheme.white.withValues(alpha: 0.12)
                                : AngkorTheme.lightGray,
                            borderRadius:
                                BorderRadius.circular(AngkorTheme.radiusSmall),
                          ),
                          child: Text(
                            widget.emptyHint!,
                            style: TextStyle(
                              fontSize: 12,
                              color: widget.onDark
                                  ? AngkorTheme.white.withValues(alpha: 0.85)
                                  : AngkorTheme.textSecondary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        if (widget.showAxisLabels && pts.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              for (var k = 0; k < labelIndices.length; k++) ...[
                if (k > 0) const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    widget.labelBuilder(pts[labelIndices[k]]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                    textAlign: k == 0
                        ? TextAlign.start
                        : (k == labelIndices.length - 1
                            ? TextAlign.end
                            : TextAlign.center),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: labelIndices[k] == _activeIndex ||
                              labelIndices[k] == pts.length - 1
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: widget.onDark
                          ? AngkorTheme.white.withValues(
                              alpha:
                                  labelIndices[k] == _activeIndex ? 1.0 : 0.68,
                            )
                          : (labelIndices[k] == _activeIndex
                              ? AngkorTheme.dark
                              : AngkorTheme.textSecondary),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  List<int> _pickAxisIndices(int length) {
    if (length <= 0) return const [];
    if (length <= 4) return [for (var i = 0; i < length; i++) i];
    const target = 4;
    final step = (length - 1) / (target - 1);
    return [for (var i = 0; i < target; i++) (i * step).round()];
  }
}

class _TooltipPill extends StatelessWidget {
  const _TooltipPill({
    required this.point,
    required this.valueCents,
    required this.dateLabel,
    required this.index,
    required this.total,
    required this.maxWidth,
    required this.onDark,
  });

  final ChartPoint point;
  final int valueCents;
  final String dateLabel;
  final int index;
  final int total;
  final double maxWidth;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final frac = total <= 1 ? 0.5 : index / (total - 1);
    const pillWidth = 116.0;
    final left = (frac * maxWidth - pillWidth / 2)
        .clamp(0.0, math.max(0.0, maxWidth - pillWidth))
        .toDouble();
    final formatted = valueCents < 0
        ? '−${Money.usd(-valueCents)}'
        : Money.usd(valueCents);
    return Positioned(
      left: left,
      top: 2,
      child: IgnorePointer(
        child: Container(
          width: pillWidth,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: onDark ? AngkorTheme.white : AngkorTheme.dark,
            borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                dateLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w400,
                  color: onDark
                      ? AngkorTheme.textSecondary
                      : AngkorTheme.white.withValues(alpha: 0.72),
                ),
              ),
              Text(
                formatted,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: onDark ? AngkorTheme.dark : AngkorTheme.white,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SplinePainter extends CustomPainter {
  _SplinePainter({
    required this.values,
    required this.secondaryValues,
    required this.lineColor,
    required this.onDark,
    required this.activeIndex,
    required this.progress,
    required this.hasData,
  });

  final List<int> values;
  final List<int> secondaryValues;
  final Color lineColor;
  final bool onDark;
  final int? activeIndex;
  final double progress;
  final bool hasData;

  @override
  void paint(Canvas canvas, Size size) {
    const topPad = 24.0;
    const bottomPad = 10.0;
    final chartH = math.max(12.0, size.height - topPad - bottomPad);

    final gridPaint = Paint()
      ..color = onDark
          ? AngkorTheme.white.withValues(alpha: 0.14)
          : AngkorTheme.border
      ..strokeWidth = 0.8;
    for (var i = 0; i < 3; i++) {
      final y = topPad + (chartH / 2) * i;
      _drawDashedLine(canvas, Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (values.isEmpty) return;

    final allVals = [...values, ...secondaryValues];
    var minV = allVals.reduce(math.min).toDouble();
    var maxV = allVals.reduce(math.max).toDouble();
    if (!hasData) {
      minV = 0;
      maxV = 100;
    } else if (minV == maxV) {
      minV = math.min(0, minV - 10);
      maxV = maxV + 10;
    } else {
      minV = math.min(0, minV);
      final pad = (maxV - minV) * 0.12;
      maxV += pad;
    }
    final span = math.max(1.0, maxV - minV);

    List<Offset> toOffsets(List<int> list) {
      final n = list.length;
      return [
        for (var i = 0; i < n; i++)
          Offset(
            n == 1 ? size.width / 2 : (i / (n - 1)) * size.width,
            topPad +
                chartH -
                ((list[i] - minV) / span).clamp(0.0, 1.0) * chartH * progress,
          ),
      ];
    }

    if (secondaryValues.length == values.length &&
        secondaryValues.any((v) => v > 0)) {
      final secPts = toOffsets(secondaryValues);
      final secPath = _smoothPath(secPts);
      final secPaint = Paint()
        ..color = AngkorTheme.gray.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      _drawDashedPath(canvas, secPath, secPaint);
    }

    final pts = toOffsets(values);
    final path = _smoothPath(pts);

    final fillPath = Path.from(path)
      ..lineTo(pts.last.dx, topPad + chartH)
      ..lineTo(pts.first.dx, topPad + chartH)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: onDark ? 0.24 : 0.14),
          lineColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, topPad, size.width, chartH));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);

    final focusIdx = activeIndex ?? (hasData ? pts.length - 1 : null);
    if (focusIdx != null && focusIdx < pts.length) {
      final pt = pts[focusIdx];
      if (activeIndex != null) {
        final vGuide = Paint()
          ..color =
              (onDark ? AngkorTheme.white : lineColor).withValues(alpha: 0.35)
          ..strokeWidth = 1.0;
        _drawDashedLine(
          canvas,
          Offset(pt.dx, topPad),
          Offset(pt.dx, topPad + chartH),
          vGuide,
        );
      }
      canvas.drawCircle(
        pt,
        7,
        Paint()..color = lineColor.withValues(alpha: 0.20),
      );
      canvas.drawCircle(
        pt,
        4.5,
        Paint()..color = onDark ? AngkorTheme.dark : AngkorTheme.white,
      );
      canvas.drawCircle(pt, 3.0, Paint()..color = lineColor);
    }
  }

  Path _smoothPath(List<Offset> pts) {
    final path = Path();
    if (pts.isEmpty) return path;
    path.moveTo(pts.first.dx, pts.first.dy);
    if (pts.length == 1) return path;
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = i > 0 ? pts[i - 1] : pts[i];
      final p1 = pts[i];
      final p2 = pts[i + 1];
      final p3 = i + 2 < pts.length ? pts[i + 2] : p2;
      final cp1 = Offset(
        p1.dx + (p2.dx - p0.dx) / 6,
        p1.dy + (p2.dy - p0.dy) / 6,
      );
      final cp2 = Offset(
        p2.dx - (p3.dx - p1.dx) / 6,
        p2.dy - (p3.dy - p1.dy) / 6,
      );
      path.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p2.dx, p2.dy);
    }
    return path;
  }

  void _drawDashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist <= 0) return;
    const dash = 4.0;
    const gap = 4.0;
    var cur = 0.0;
    while (cur < dist) {
      final next = math.min(cur + dash, dist);
      canvas.drawLine(
        Offset(a.dx + dx * (cur / dist), a.dy + dy * (cur / dist)),
        Offset(a.dx + dx * (next / dist), a.dy + dy * (next / dist)),
        paint,
      );
      cur += dash + gap;
    }
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    for (final metric in path.computeMetrics()) {
      var dist = 0.0;
      while (dist < metric.length) {
        final next = math.min(dist + 4.0, metric.length);
        canvas.drawPath(metric.extractPath(dist, next), paint);
        dist += 8.0;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SplinePainter old) =>
      old.values != values ||
      old.secondaryValues != secondaryValues ||
      old.activeIndex != activeIndex ||
      old.progress != progress ||
      old.lineColor != lineColor ||
      old.onDark != onDark;
}

/// Interactive multi-slice Donut breakdown chart with center KPI readout
/// and borderless legend pills.
class BreakdownDonutChart extends StatefulWidget {
  const BreakdownDonutChart({
    super.key,
    required this.slices,
    required this.totalCents,
    required this.subtitle,
    this.emptyLabel = '',
  });

  final List<BreakdownSlice> slices;
  final int totalCents;
  final String subtitle;
  final String emptyLabel;

  @override
  State<BreakdownDonutChart> createState() => _BreakdownDonutChartState();
}

class _BreakdownDonutChartState extends State<BreakdownDonutChart> {
  int? _selected;

  @override
  void didUpdateWidget(covariant BreakdownDonutChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.slices.length != widget.slices.length ||
        oldWidget.totalCents != widget.totalCents) {
      _selected = null;
    }
  }

  Color _colorFor(int i) =>
      AngkorTheme.chartPalette[i % AngkorTheme.chartPalette.length];

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final reduce = MediaQuery.of(context).disableAnimations;
    final active = _selected != null && _selected! < widget.slices.length
        ? widget.slices[_selected!]
        : null;

    return Column(
      children: [
        SizedBox(
          width: 176,
          height: 176,
          child: Stack(
            alignment: Alignment.center,
            children: [
              TweenAnimationBuilder<double>(
                key: ValueKey('${widget.totalCents}_${widget.slices.length}'),
                tween: Tween<double>(begin: reduce ? 1.0 : 0.0, end: 1.0),
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                builder: (_, progress, _) => CustomPaint(
                  size: const Size(176, 176),
                  painter: _DonutPainter(
                    slices: widget.slices,
                    selected: _selected,
                    progress: progress,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        Money.usdShort(
                            active?.amountCents ?? widget.totalCents),
                        style: tt.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AngkorTheme.dark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      active != null
                          ? '${active.label} · ${(active.share * 100).round()}%'
                          : (widget.slices.isEmpty
                              ? widget.emptyLabel
                              : widget.subtitle),
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: tt.labelSmall?.copyWith(
                        fontSize: 11,
                        color: AngkorTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (widget.slices.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < widget.slices.length; i++)
                _SliceChip(
                  label: widget.slices[i].label,
                  percent: (widget.slices[i].share * 100).round(),
                  color: _colorFor(i),
                  selected: _selected == i,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _selected = _selected == i ? null : i);
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _SliceChip extends StatelessWidget {
  const _SliceChip({
    required this.label,
    required this.percent,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int percent;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AngkorTheme.dark : AngkorTheme.lightGray,
          borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: selected ? AngkorTheme.white : color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 112),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? AngkorTheme.white : AngkorTheme.dark,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '$percent%',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                color: selected
                    ? AngkorTheme.white.withValues(alpha: 0.88)
                    : AngkorTheme.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.slices,
    required this.selected,
    required this.progress,
  });

  final List<BreakdownSlice> slices;
  final int? selected;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 20.0;
    final radius = (math.min(size.width, size.height) - stroke - 8) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AngkorTheme.lightGray
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    if (slices.isEmpty) return;

    final gap = slices.length == 1 ? 0.0 : 0.045;
    var startAngle = -math.pi / 2;
    for (var i = 0; i < slices.length; i++) {
      final rawSweep = slices[i].share * 2 * math.pi * progress;
      final sweep = math.max(0.02, rawSweep - gap);
      final isSel = selected == i;
      final paint = Paint()
        ..color = AngkorTheme.chartPalette[i % AngkorTheme.chartPalette.length]
            .withValues(alpha: selected == null || isSel ? 1.0 : 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSel ? stroke + 4 : stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle + gap / 2, sweep, false, paint);
      startAngle += rawSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.slices != slices ||
      old.selected != selected ||
      old.progress != progress;
}

/// 180-degree semi-circle Cashflow & Profit Margin arc gauge.
class ProfitArcGauge extends StatelessWidget {
  const ProfitArcGauge({
    super.key,
    required this.ratio,
    required this.centerValue,
    required this.centerLabel,
    required this.positive,
  });

  final double ratio;
  final String centerValue;
  final String centerLabel;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final clamped = ratio.clamp(0.0, 1.0);
    final reduce = MediaQuery.of(context).disableAnimations;
    final arcColor = positive ? AngkorTheme.dark : AngkorTheme.error;

    return SizedBox(
      height: 132,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: reduce ? clamped : 0.0, end: clamped),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            builder: (_, val, _) => CustomPaint(
              size: const Size(220, 126),
              painter: _ArcGaugePainter(value: val, color: arcColor),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  centerValue,
                  style: tt.displaySmall?.copyWith(
                    color: positive ? AngkorTheme.dark : AngkorTheme.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(centerLabel, style: tt.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ArcGaugePainter extends CustomPainter {
  _ArcGaugePainter({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final radius = math.min(size.width / 2 - stroke, size.height - stroke);
    final center = Offset(size.width / 2, size.height - 6);
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = AngkorTheme.lightGray
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, math.pi, math.pi, false, trackPaint);

    if (value <= 0) return;

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      math.pi,
      math.pi * value.clamp(0.0, 1.0),
      false,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ArcGaugePainter old) =>
      old.value != value || old.color != color;
}
