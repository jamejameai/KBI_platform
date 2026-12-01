import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/motion.dart';
import '../../logic/insights.dart';
import '../../menu/menu_store.dart';
import '../record/record_sheet.dart';
import '../shell/options_launcher.dart';
import 'analytics_charts.dart';

/// Full interactive Data Analytics dashboard backed 100% by real shop data
/// from [BusinessStore] and live menu orders from [MenuStore].
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key, this.menu});
  final MenuStore? menu;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  AnalyticsRange _range = AnalyticsRange.month1m;
  ChartMetric _metric = ChartMetric.sales;
  bool _showSalesDonut = true;

  String _rangeLabel(dynamic s, AnalyticsRange r) => switch (r) {
        AnalyticsRange.week7d => s.range7d as String,
        AnalyticsRange.month1m => s.range1m as String,
        AnalyticsRange.quarter3m => s.range3m as String,
        AnalyticsRange.year1y => s.range1y as String,
        AnalyticsRange.all => s.rangeAll as String,
      };

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final now = store.now();
    final txns = store.txns;
    final products = store.products;
    final customers = store.customers;
    final rate = store.settings.khrPerUsd;

    final period = Insights.rangePeriod(_range, now, txns);
    final metrics = Insights.metricsForRange(txns, _range, now);
    final series = Insights.series(txns, _range, now);
    final inv = Insights.inventoryValue(products);
    final owed = Insights.totalOwed(customers);
    final debtors = Insights.debtors(customers);
    final lowStock = Insights.lowStock(products);
    final topSellers = Insights.topProducts(txns, products, period);

    final salesSlices = Insights.salesBreakdown(
      txns,
      products,
      period,
      directSalesLabel: s.directSales,
      otherLabel: s.otherCategory,
    );
    final expenseSlices = Insights.expenseBreakdown(
      txns,
      period,
      otherLabel: s.otherCategory,
    );

    final activeCents = switch (_metric) {
      ChartMetric.profit => metrics.current.profitCents,
      ChartMetric.sales => metrics.current.salesCents,
      ChartMetric.expenses => metrics.current.expenseCents,
    };
    final activeDelta = switch (_metric) {
      ChartMetric.profit => metrics.profitDeltaPct,
      ChartMetric.sales => metrics.salesDeltaPct,
      ChartMetric.expenses => null,
    };

    final openMenuOrders = widget.menu?.openOrders.length ?? 0;

    return LargeTitleScaffold(
      title: s.analyticsTitle,
      bottomPadding: 64,
      actions: [
        IconButton(
          tooltip: s.reportTitle,
          icon: const Icon(LucideIcons.fileChartColumn, size: 20),
          onPressed: () => openFeature(context, Feature.report),
        ),
      ],
      children: [
        if (txns.isEmpty) ...[
          EntranceFadeSlide(
            child: AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.emptyHomeTitle, style: tt.titleLarge),
                  const SizedBox(height: 4),
                  Text(s.emptyHomeBody, style: tt.bodySmall),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                        ),
                        onPressed: () => showRecordSheet(context),
                        child: Text(s.record),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => context.storeRead.loadSampleData(),
                        child: Text(s.trySample),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 1. Primary Interactive Spline & Timeframe Card
        EntranceFadeSlide(
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSegmented<ChartMetric>(
                  segments: {
                    ChartMetric.sales: s.sales,
                    ChartMetric.profit: s.profit,
                    ChartMetric.expenses: s.expenses,
                  },
                  selected: _metric,
                  onChanged: (m) {
                    HapticFeedback.selectionClick();
                    setState(() => _metric = m);
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: AnimatedAmount(
                              cents: activeCents,
                              style: tt.displayMedium?.copyWith(
                                color: activeCents < 0
                                    ? AngkorTheme.error
                                    : (activeCents > 0 &&
                                            (_metric == ChartMetric.sales ||
                                                _metric == ChartMetric.profit)
                                        ? AngkorTheme.success
                                        : AngkorTheme.dark),
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '≈ ${Money.khr(Money.centsToKhr(activeCents.abs(), rate))} · ${s.recordsCount(metrics.current.count)}',
                            style: tt.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (activeDelta != null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          TrendPill(percent: activeDelta),
                          const SizedBox(height: 3),
                          Text(s.vsLastPeriod, style: tt.labelSmall),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                InteractiveSplineChart(
                  points: series,
                  metric: _metric,
                  height: 164,
                  showSecondaryExpense: _metric == ChartMetric.sales,
                  emptyHint: s.tapChartHint,
                  labelBuilder: (p) => _range == AnalyticsRange.week7d
                      ? s.weekdayShort(p.date)
                      : s.shortDate(p.date),
                ),
                const SizedBox(height: 14),
                _RangeBar(
                  selected: _range,
                  labelOf: (r) => _rangeLabel(s, r),
                  onSelected: (r) {
                    HapticFeedback.selectionClick();
                    setState(() => _range = r);
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 2. 2x2 Bento KPI Grid (neutral typography, no coloured icon bubbles)
        EntranceFadeSlide(
          delay: const Duration(milliseconds: 40),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _BentoKpiCard(
                      icon: LucideIcons.banknote,
                      title: s.avgSale,
                      value: Money.usd(metrics.avgSaleCents),
                      valueColor: AngkorTheme.success,
                      subtitle: '${metrics.saleCount} ${s.sales.toLowerCase()}',
                      onTap: () => openFeature(context, Feature.records),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _BentoKpiCard(
                      icon: LucideIcons.package,
                      title: s.stockValue,
                      value: Money.usdShort(inv.retailValueCents),
                      valueColor: AngkorTheme.success,
                      subtitle:
                          '${s.potentialProfit}: ${Money.usdShort(inv.potentialProfitCents)}',
                      showLowDot: inv.lowStockCount > 0,
                      onTap: () => openFeature(context, Feature.stock),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _BentoKpiCard(
                      icon: LucideIcons.wallet,
                      title: s.receivables,
                      value: Money.usdShort(owed),
                      subtitle: s.debtorsCount(debtors.length),
                      onTap: () => openFeature(context, Feature.debts),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _BentoKpiCard(
                      icon: openMenuOrders > 0
                          ? LucideIcons.utensils
                          : LucideIcons.receiptText,
                      title: openMenuOrders > 0
                          ? s.activeOrders
                          : s.totalRecords,
                      value: openMenuOrders > 0
                          ? '$openMenuOrders'
                          : '${metrics.current.count}',
                      subtitle: _rangeLabel(s, _range),
                      onTap: () => openFeature(
                        context,
                        openMenuOrders > 0 ? Feature.menu : Feature.records,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // 3. Cashflow & Margin Semi-Circle Arc Gauge Card
        SectionTitle(s.cashflowHealth),
        EntranceFadeSlide(
          delay: const Duration(milliseconds: 70),
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(
              children: [
                ProfitArcGauge(
                  ratio: metrics.current.salesCents == 0
                      ? 0
                      : (metrics.profitMarginPct.abs() / 100).clamp(0.0, 1.0),
                  centerValue:
                      '${metrics.profitMarginPct.toStringAsFixed(metrics.profitMarginPct.abs() >= 10 ? 0 : 1)}%',
                  centerLabel: s.profitMargin,
                  positive: metrics.current.profitCents >= 0,
                ),
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 14),
                _ProgressMetricRow(
                  title: s.sales,
                  amount: Money.usd(metrics.current.salesCents),
                  amountColor: AngkorTheme.success,
                  barRatio: metrics.current.salesCents == 0 ? 0 : 1.0,
                  barColor: AngkorTheme.success,
                ),
                const SizedBox(height: 14),
                _ProgressMetricRow(
                  title: s.expenses,
                  amount: Money.usd(metrics.current.expenseCents),
                  barRatio: (metrics.expenseRatioPct / 100).clamp(0.0, 1.0),
                  barColor: AngkorTheme.gray,
                ),
                const SizedBox(height: 14),
                _ProgressMetricRow(
                  title: metrics.current.profitCents >= 0 ? s.profit : s.loss,
                  amount: metrics.current.profitCents >= 0
                      ? Money.usd(metrics.current.profitCents)
                      : '−${Money.usd(-metrics.current.profitCents)}',
                  amountColor: metrics.current.profitCents > 0
                      ? AngkorTheme.success
                      : (metrics.current.profitCents < 0
                          ? AngkorTheme.error
                          : AngkorTheme.dark),
                  barRatio: metrics.current.salesCents == 0
                      ? 0
                      : (metrics.profitMarginPct.abs() / 100).clamp(0.0, 1.0),
                  barColor: metrics.current.profitCents >= 0
                      ? AngkorTheme.success
                      : AngkorTheme.error,
                ),
              ],
            ),
          ),
        ),

        // 4. Interactive Distribution Donut Card (Sales vs Expenses)
        SectionTitle(s.breakdown),
        EntranceFadeSlide(
          delay: const Duration(milliseconds: 90),
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
            child: Column(
              children: [
                AppSegmented<bool>(
                  segments: {
                    true: s.salesDistribution,
                    false: s.expenseDistribution,
                  },
                  selected: _showSalesDonut,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _showSalesDonut = v);
                  },
                ),
                const SizedBox(height: 20),
                BreakdownDonutChart(
                  slices: _showSalesDonut ? salesSlices : expenseSlices,
                  totalCents: _showSalesDonut
                      ? metrics.current.salesCents
                      : metrics.current.expenseCents,
                  subtitle: _showSalesDonut
                      ? s.recordsCount(metrics.saleCount)
                      : s.recordsCount(metrics.expenseCount),
                  emptyLabel: s.noRecords,
                ),
              ],
            ),
          ),
        ),

        // 5. Top Sellers Leaderboard (Real Product Rankings)
        SectionTitle(
          s.topSellers,
          action: s.navStock,
          onAction: () => openFeature(context, Feature.stock),
        ),
        if (topSellers.isEmpty)
          AppCard(
            child: Text(s.noRecords, style: tt.bodyMedium),
          )
        else
          GroupSection(
            dividerIndent: 58,
            children: [
              for (var i = 0; i < topSellers.take(5).length; i++)
                _TopSellerRow(
                  rank: i + 1,
                  item: topSellers[i],
                  maxCents: topSellers.first.salesCents,
                  onTap: () => openFeature(context, Feature.stock),
                ),
            ],
          ),

        // 6. Needs Attention Leaderboard (Low Stock & Unpaid Debts)
        SectionTitle(s.needsAttention),
        if (lowStock.isEmpty && debtors.isEmpty)
          AppCard(
            child: Row(
              children: [
                const Icon(
                  LucideIcons.circleCheck,
                  size: 20,
                  color: AngkorTheme.dark,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.allClear, style: tt.titleMedium),
                      Text(s.allClearBody, style: tt.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          GroupSection(
            dividerIndent: 50,
            children: [
              for (final p in lowStock.take(4))
                RowTile(
                  icon: LucideIcons.package,
                  title: p.name,
                  subtitle: s.lowStockTitle,
                  value: s.stockLeft(p.stock, p.unit),
                  trailing: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AngkorTheme.warning,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  onTap: () => openFeature(context, Feature.stock),
                ),
              for (final c in debtors.take(3))
                RowTile(
                  icon: LucideIcons.user,
                  title: c.name.trim().isEmpty ? '?' : c.name,
                  subtitle: s.owes,
                  value: Money.usd(c.balanceCents),
                  onTap: () => openFeature(context, Feature.debts),
                ),
            ],
          ),
      ],
    );
  }
}

class _RangeBar extends StatelessWidget {
  const _RangeBar({
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final AnalyticsRange selected;
  final String Function(AnalyticsRange) labelOf;
  final ValueChanged<AnalyticsRange> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AngkorTheme.lightGray,
        borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
      ),
      child: Row(
        children: [
          for (final r in AnalyticsRange.values)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelected(r),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color:
                        r == selected ? AngkorTheme.dark : Colors.transparent,
                    borderRadius:
                        BorderRadius.circular(AngkorTheme.radiusSmall),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    labelOf(r),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          r == selected ? FontWeight.w700 : FontWeight.w400,
                      color: r == selected
                          ? AngkorTheme.white
                          : AngkorTheme.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BentoKpiCard extends StatelessWidget {
  const _BentoKpiCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.subtitle,
    this.valueColor = AngkorTheme.dark,
    this.showLowDot = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final String subtitle;
  final Color valueColor;
  final bool showLowDot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return PressableScale(
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: AngkorTheme.textSecondary),
                const Spacer(),
                if (showLowDot)
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AngkorTheme.warning,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: tt.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: tt.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: tt.labelSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressMetricRow extends StatelessWidget {
  const _ProgressMetricRow({
    required this.title,
    required this.amount,
    required this.barRatio,
    required this.barColor,
    this.amountColor = AngkorTheme.dark,
  });

  final String title;
  final String amount;
  final double barRatio;
  final Color barColor;
  final Color amountColor;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: tt.titleSmall,
              ),
            ),
            Text(
              amount,
              style: tt.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: amountColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
          child: LinearProgressIndicator(
            value: barRatio.clamp(0.0, 1.0),
            minHeight: 5,
            backgroundColor: AngkorTheme.lightGray,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}

class _TopSellerRow extends StatelessWidget {
  const _TopSellerRow({
    required this.rank,
    required this.item,
    required this.maxCents,
    required this.onTap,
  });

  final int rank;
  final ProductRank item;
  final int maxCents;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final ratio =
        maxCents <= 0 ? 0.0 : (item.salesCents / maxCents).clamp(0.0, 1.0);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Text(
                '$rank',
                style: tt.titleSmall?.copyWith(
                  color: AngkorTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.product.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.titleMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        Money.usd(item.salesCents),
                        style: tt.titleSmall?.copyWith(
                          color: AngkorTheme.success,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius:
                              BorderRadius.circular(AngkorTheme.radiusSmall),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 4,
                            backgroundColor: AngkorTheme.lightGray,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AngkorTheme.dark,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        s.unitsSold(item.quantity, item.product.unit),
                        style: tt.labelSmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
