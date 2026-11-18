import 'dart:math';

import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../logic/insights.dart';

/// Monochrome paired bars: sales (black) vs expenses (grey), last 7 days.
/// Screen readers get the same numbers as a text summary.
class WeekChart extends StatelessWidget {
  const WeekChart({super.key, required this.days});
  final List<DayTotal> days;

  static const salesColor = AngkorTheme.dark;
  static const expenseColor = AngkorTheme.gray;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final maxCents = days.fold<int>(
        0,
        (m, d) =>
            max(m, max(d.summary.salesCents, d.summary.expenseCents)));
    final summary = days
        .map((d) =>
            '${s.weekdayShort(d.day)}: ${s.sales} ${Money.usd(d.summary.salesCents)}, ${s.expenses} ${Money.usd(d.summary.expenseCents)}')
        .join('. ');

    return Semantics(
      label: summary,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            _Legend(color: salesColor, label: s.sales),
            const SizedBox(width: 16),
            _Legend(color: expenseColor, label: s.expenses),
            const Spacer(),
            if (maxCents > 0)
              Text(Money.usdShort(maxCents), style: tt.bodySmall),
          ]),
          const SizedBox(height: 16),
          SizedBox(
            height: 112,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final d in days)
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _Bar(
                            value: d.summary.salesCents,
                            max: maxCents,
                            color: salesColor),
                        const SizedBox(width: 3),
                        _Bar(
                            value: d.summary.expenseCents,
                            max: maxCents,
                            color: expenseColor),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const Divider(),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (i, d) in days.indexed)
                Expanded(
                  child: Text(
                    s.weekdayShort(d.day),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: tt.labelSmall?.copyWith(
                      color: i == days.length - 1
                          ? AngkorTheme.dark
                          : AngkorTheme.textSecondary,
                      fontWeight: i == days.length - 1
                          ? FontWeight.w700
                          : FontWeight.w500,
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

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.max, required this.color});
  final int value;
  final int max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fraction = max == 0 ? 0.0 : value / max;
    final double h = value == 0 ? 0 : (fraction * 112).clamp(3.0, 112.0);
    return Container(
      width: 8,
      height: h,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ]);
  }
}
