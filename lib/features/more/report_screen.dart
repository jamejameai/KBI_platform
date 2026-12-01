import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_scope.dart';
import '../../core/i18n/strings.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/motion.dart';
import '../../data/store.dart';
import '../../logic/insights.dart';
import '../../logic/report_engine.dart';
import '../analytics/analytics_charts.dart';
import '../shell/options_launcher.dart';

/// Executive Editorial Business Report — clean period control, unified KPI
/// summary, interactive Line Analysis chart, Rounded Donut Breakdown chart,
/// clean-text P&L & operational details, and Telegram / Copy / CSV export.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  /// Plain-text daily report helper preserved for direct calls & tests.
  static String buildText(BusinessStore store, DateTime day, S s) {
    final report = ReportEngine.generate(
      store: store,
      kind: ReportPeriodKind.today,
      anchorDay: day,
      directSalesLabel: s.directSales,
      otherLabel: s.otherCategory,
    );
    return ReportEngine.buildSummaryText(
      report: report,
      settings: store.settings,
      periodLabel: s.fullDate(day),
      s: s,
    );
  }

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  ReportPeriodKind _kind = ReportPeriodKind.today;
  DateTime? _selectedDay;
  DateTime? _customStart;
  DateTime? _customEnd;
  ChartMetric _chartMetric = ChartMetric.sales;
  bool _showSalesDonut = true;
  ProductRankBy _rankBy = ProductRankBy.sales;

  Future<void> _pickCustomRange(DateTime now) async {
    final today = Period.dayStart(now);
    final initialStart =
        _customStart ?? DateTime(today.year, today.month, today.day - 6);
    final initialEnd = _customEnd ?? today;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(today.year + 1, 12, 31),
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _kind = ReportPeriodKind.custom;
      _customStart = Period.dayStart(picked.start);
      _customEnd = Period.dayStart(picked.end);
    });
  }

  Future<void> _shareTelegram(String text) async {
    final s = context.sRead;
    final messenger = ScaffoldMessenger.of(context);
    final encoded = Uri.encodeComponent(text);
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse('tg://msg?text=$encoded'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!opened) {
      try {
        opened = await launchUrl(
          Uri.parse('https://t.me/share/url?url=%20&text=$encoded'),
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {}
    }
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: text));
      messenger
          .showSnackBar(SnackBar(content: KbiSnackContent(s.telegramFailed)));
    }
  }

  Future<void> _copyText(String text) async {
    final s = context.sRead;
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(SnackBar(content: KbiSnackContent(s.copied)));
  }

  Future<void> _exportCsv(
    BusinessReport report,
    String periodLabel,
  ) async {
    final s = context.sRead;
    final settings = context.storeRead.settings;
    final csv = ReportEngine.buildCsv(
      report: report,
      settings: settings,
      periodLabel: periodLabel,
    );

    final savedName = ValueNotifier<String?>(null);
    Clipboard.setData(ClipboardData(text: csv)).catchError((_) {});

    final inTest = Platform.environment.containsKey('FLUTTER_TEST');
    if (!inTest) {
      () async {
        try {
          final dir = await getApplicationDocumentsDirectory();
          final d = report.period.start;
          final stamp =
              '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
          final name = 'kbi_report_${report.kind.name}_$stamp.csv';
          final file = File('${dir.path}/$name');
          await file.writeAsString(csv, flush: true);
          savedName.value = name;
        } catch (_) {
          // Sandboxed environments still support copy & preview.
        }
      }();
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final tt = Theme.of(ctx).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      LucideIcons.fileSpreadsheet,
                      size: 20,
                      color: AngkorTheme.dark,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(s.csvPreviewTitle, style: tt.titleLarge),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ValueListenableBuilder<String?>(
                  valueListenable: savedName,
                  builder: (_, fileName, _) => Text(
                    fileName != null
                        ? '${s.csvSaved(fileName)} · ${s.csvCopied}'
                        : s.csvCopied,
                    style: tt.bodySmall?.copyWith(color: AngkorTheme.success),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  constraints: const BoxConstraints(maxHeight: 220),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AngkorTheme.surfaceSubtle,
                    borderRadius:
                        BorderRadius.circular(AngkorTheme.radiusSmall),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      csv,
                      style: tt.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: AngkorTheme.dark,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: csv))
                        .catchError((_) {});
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) showSnack(context, s.csvCopied);
                  },
                  icon: const Icon(LucideIcons.copy, size: 18),
                  label: Text(s.copyCsv),
                ),
              ],
            ),
          ),
        );
      },
    );
    savedName.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final now = store.now();
    final day = _selectedDay ?? Period.dayStart(now);
    final isToday = Period.dayStart(now) == day;
    final rate = store.settings.khrPerUsd;

    final report = ReportEngine.generate(
      store: store,
      kind: _kind,
      anchorDay: _kind == ReportPeriodKind.today ? day : now,
      customStart: _customStart,
      customEnd: _customEnd,
      directSalesLabel: s.directSales,
      otherLabel: s.otherCategory,
    );
    final periodLabel = ReportEngine.periodLabel(report, now, s);
    final headerSubtitle =
        _kind == ReportPeriodKind.today ? s.fullDate(day) : periodLabel;
    final summaryText = ReportEngine.buildSummaryText(
      report: report,
      settings: store.settings,
      periodLabel: periodLabel,
      s: s,
    );
    final rankedProducts = report.rankedProducts(_rankBy);
    final sum = report.summary;

    final donutSlices = _showSalesDonut
        ? report.salesByCategory
        : report.expensesByCategory;
    final donutTotalCents =
        _showSalesDonut ? sum.salesCents : sum.expenseCents;
    final donutSubtitle = _showSalesDonut
        ? '${report.saleCount} ${s.sales.toLowerCase()}'
        : '${report.expenseCount} ${s.expenses.toLowerCase()}';

    return LargeTitleScaffold(
      title: s.reportTitle,
      subtitle: headerSubtitle,
      bottomPadding: 48,
      actions: [
        IconButton(
          key: const Key('report-header-csv-btn'),
          tooltip: s.exportCsv,
          icon: const Icon(LucideIcons.download, size: 20),
          onPressed: () => _exportCsv(report, periodLabel),
        ),
        IconButton(
          key: const Key('report-header-share-btn'),
          tooltip: s.shareTelegram,
          icon: const Icon(LucideIcons.send, size: 20),
          onPressed: () => _shareTelegram(summaryText),
        ),
      ],
      children: [
        // 1. Borderless tonal period selector + slim inline date navigator
        _PeriodControl(
          selected: _kind,
          onSelected: (k) {
            HapticFeedback.selectionClick();
            if (k == ReportPeriodKind.custom) {
              _pickCustomRange(now);
            } else {
              setState(() => _kind = k);
            }
          },
        ),
        if (_kind == ReportPeriodKind.today) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              IconButton(
                tooltip: s.previousDay,
                icon: const Icon(LucideIcons.chevronLeft, size: 20),
                onPressed: () => setState(
                  () => _selectedDay = DateTime(day.year, day.month, day.day - 1),
                ),
              ),
              Expanded(
                child: Text(
                  s.dayLabel(day, now),
                  textAlign: TextAlign.center,
                  style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: s.nextDay,
                icon: const Icon(LucideIcons.chevronRight, size: 20),
                onPressed: isToday
                    ? null
                    : () => setState(
                          () => _selectedDay =
                              DateTime(day.year, day.month, day.day + 1),
                        ),
              ),
            ],
          ),
        ] else if (_kind == ReportPeriodKind.custom) ...[
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _pickCustomRange(now),
            borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.calendarRange,
                    size: 18,
                    color: AngkorTheme.dark,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(periodLabel, style: tt.titleSmall),
                  ),
                  Text(
                    s.selectDateRange,
                    style: tt.bodySmall?.copyWith(
                      color: AngkorTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ] else
          const SizedBox(height: 12),

        // 2. Executive KPI Header Card (unified Net Profit + 3-stat strip)
        EntranceFadeSlide(
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      sum.profitCents >= 0 ? s.netProfit : s.netLoss,
                      style: tt.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AngkorTheme.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    if (report.profitDeltaPct != null)
                      TrendPill(percent: report.profitDeltaPct!),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AnimatedAmount(
                    cents: sum.profitCents,
                    style: tt.displayMedium?.copyWith(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: sum.profitCents > 0
                          ? AngkorTheme.success
                          : (sum.profitCents < 0
                              ? AngkorTheme.error
                              : AngkorTheme.dark),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '≈ ${Money.khr(Money.centsToKhr(sum.profitCents.abs(), rate))} · ${s.profitMargin} ${report.profitMarginPct.round()}%',
                  style: tt.bodySmall,
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 14),
                IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: _ExecutiveMiniMetric(
                          label: s.sales,
                          value: sum.salesCents == 0
                              ? Money.usdShort(0)
                              : '+${Money.usdShort(sum.salesCents)}',
                          valueColor: sum.salesCents > 0
                              ? AngkorTheme.success
                              : AngkorTheme.dark,
                          sub: '${report.saleCount} ${s.sales.toLowerCase()}',
                        ),
                      ),
                      const VerticalDivider(
                        width: 16,
                        thickness: 0.6,
                        color: AngkorTheme.border,
                      ),
                      Expanded(
                        child: _ExecutiveMiniMetric(
                          label: s.expenses,
                          value: Money.usdShort(sum.expenseCents),
                          valueColor: AngkorTheme.dark,
                          sub: '${report.expenseRatioPct.round()}%',
                        ),
                      ),
                      const VerticalDivider(
                        width: 16,
                        thickness: 0.6,
                        color: AngkorTheme.border,
                      ),
                      Expanded(
                        child: _ExecutiveMiniMetric(
                          label: s.avgSale,
                          value: Money.usd(report.avgSaleCents),
                          valueColor: AngkorTheme.dark,
                          sub: s.recordsCount(sum.count),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // 3. Interactive Line Analysis Chart
        SectionTitle(s.lineAnalysisTitle),
        EntranceFadeSlide(
          delay: const Duration(milliseconds: 30),
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSegmented<ChartMetric>(
                  segments: {
                    ChartMetric.sales: s.sales,
                    ChartMetric.profit: s.profit,
                    ChartMetric.expenses: s.expenses,
                  },
                  selected: _chartMetric,
                  onChanged: (m) {
                    HapticFeedback.selectionClick();
                    setState(() => _chartMetric = m);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _LegendItem(
                      color: _chartMetric == ChartMetric.sales
                          ? AngkorTheme.success
                          : AngkorTheme.dark,
                      label: switch (_chartMetric) {
                        ChartMetric.sales => s.sales,
                        ChartMetric.profit => s.profit,
                        ChartMetric.expenses => s.expenses,
                      },
                      dashed: false,
                    ),
                    if (_chartMetric == ChartMetric.sales) ...[
                      const SizedBox(width: 14),
                      _LegendItem(
                        color: AngkorTheme.dark,
                        label: s.expenses,
                        dashed: true,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                InteractiveSplineChart(
                  points: report.series,
                  metric: _chartMetric,
                  height: 162,
                  showSecondaryExpense: _chartMetric == ChartMetric.sales,
                  emptyHint: s.tapChartHint,
                  labelBuilder: (pt) => _kind == ReportPeriodKind.today ||
                          _kind == ReportPeriodKind.last7Days
                      ? s.weekdayShort(pt.date)
                      : s.shortDate(pt.date),
                ),
              ],
            ),
          ),
        ),

        // 4. Rounded Donut Breakdown Chart
        SectionTitle(s.roundedChartTitle),
        EntranceFadeSlide(
          delay: const Duration(milliseconds: 50),
          child: AppCard(
            key: const Key('report-donut-card'),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            child: Column(
              children: [
                AppSegmented<bool>(
                  segments: {
                    true: s.salesMix,
                    false: s.expenseMix,
                  },
                  selected: _showSalesDonut,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _showSalesDonut = v);
                  },
                ),
                const SizedBox(height: 18),
                BreakdownDonutChart(
                  slices: donutSlices,
                  totalCents: donutTotalCents,
                  subtitle: donutSubtitle,
                  emptyLabel: _showSalesDonut
                      ? s.noProductSalesInPeriod
                      : s.noExpensesInPeriod,
                ),
              ],
            ),
          ),
        ),

        // 5. Clean-Text Financial Statement (P&L + Currency mix)
        SectionTitle(s.profitAndLoss),
        EntranceFadeSlide(
          delay: const Duration(milliseconds: 70),
          child: AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Column(
              children: [
                _CleanTextLine(
                  label: s.grossSales,
                  value: Money.usd(sum.salesCents),
                  valueColor: sum.salesCents > 0
                      ? AngkorTheme.success
                      : AngkorTheme.dark,
                ),
                if (report.hasTrackedCostData) ...[
                  const Divider(),
                  _CleanTextLine(
                    label: s.estCostOfGoods,
                    value: '−${Money.usd(report.estimatedCogsCents)}',
                    valueColor: AngkorTheme.textSecondary,
                  ),
                  const Divider(),
                  _CleanTextLine(
                    label: s.grossProfitEst,
                    value: report.grossProfitCents >= 0
                        ? Money.usd(report.grossProfitCents)
                        : '−${Money.usd(-report.grossProfitCents)}',
                    bold: true,
                  ),
                ],
                const Divider(),
                _CleanTextLine(
                  label: s.expenses,
                  value: sum.expenseCents == 0
                      ? Money.usd(0)
                      : '−${Money.usd(sum.expenseCents)}',
                  valueColor: AngkorTheme.textSecondary,
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sum.profitCents >= 0 ? s.netProfit : s.netLoss,
                              style: tt.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '≈ ${Money.khr(Money.centsToKhr(sum.profitCents.abs(), rate))}',
                              style: tt.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        sum.profitCents >= 0
                            ? Money.usd(sum.profitCents)
                            : '−${Money.usd(-sum.profitCents)}',
                        style: tt.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: sum.profitCents > 0
                              ? AngkorTheme.success
                              : (sum.profitCents < 0
                                  ? AngkorTheme.error
                                  : AngkorTheme.dark),
                        ),
                      ),
                    ],
                  ),
                ),
                if (report.usdTxnCount > 0 || report.khrTxnCount > 0) ...[
                  const Divider(),
                  _CleanTextLine(
                    label: '${s.usdRecords} (${report.usdTxnCount})',
                    value: Money.usd(report.usdTotalCents),
                    valueColor: AngkorTheme.textSecondary,
                    subtle: true,
                  ),
                  const Divider(),
                  _CleanTextLine(
                    label: '${s.khrRecords} (${report.khrTxnCount})',
                    value: Money.usd(report.khrTotalCents),
                    valueColor: AngkorTheme.textSecondary,
                    subtle: true,
                  ),
                ],
                if (report.hasTrackedCostData) ...[
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        s.cogsEstimateNote,
                        style: tt.labelSmall?.copyWith(fontSize: 11.5),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),

        // 6. Clean-Text Top Products
        SectionTitle(
          s.topProducts,
          action: s.navStock,
          onAction: () => openFeature(context, Feature.stock),
        ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSegmented<ProductRankBy>(
                segments: {
                  ProductRankBy.sales: s.rankBySales,
                  ProductRankBy.quantity: s.rankByQty,
                  ProductRankBy.profit: s.rankByProfit,
                },
                selected: _rankBy,
                onChanged: (v) {
                  HapticFeedback.selectionClick();
                  setState(() => _rankBy = v);
                },
              ),
              const SizedBox(height: 12),
              if (rankedProducts.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(s.noProductSalesInPeriod, style: tt.bodyMedium),
                )
              else
                for (var i = 0; i < rankedProducts.take(5).length; i++) ...[
                  if (i > 0) const Divider(height: 20),
                  _CleanProductRow(
                    rank: i + 1,
                    row: rankedProducts[i],
                    rankBy: _rankBy,
                    maxMetric: _metricValue(rankedProducts.first, _rankBy),
                  ),
                ],
            ],
          ),
        ),

        // 7. Clean-Text Expenses by Category
        SectionTitle(s.expensesByCategory),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: report.expensesByCategory.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(s.noExpensesInPeriod, style: tt.bodyMedium),
                )
              : Column(
                  children: [
                    for (var i = 0; i < report.expensesByCategory.length; i++) ...[
                      if (i > 0) const Divider(height: 20),
                      _CleanExpenseRow(slice: report.expensesByCategory[i]),
                    ],
                  ],
                ),
        ),

        // 8. Clean-Text Inventory & Receivables Summary
        SectionTitle(s.inventoryAndDebts),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CleanTextLine(
                label: s.stockValue,
                value: Money.usd(report.inventory.retailValueCents),
                valueColor: AngkorTheme.success,
                bold: true,
              ),
              const Divider(),
              _CleanTextLine(
                label: s.receivables,
                value: Money.usd(report.totalOwedCents),
                bold: true,
              ),
              if (report.lowStock.isNotEmpty) ...[
                const Divider(),
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 4),
                  child: Text(
                    s.lowStockTitle,
                    style: tt.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AngkorTheme.textSecondary,
                    ),
                  ),
                ),
                for (final p in report.lowStock.take(4))
                  InkWell(
                    onTap: () => openFeature(context, Feature.stock),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AngkorTheme.warning,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.bodyLarge?.copyWith(fontSize: 15),
                            ),
                          ),
                          Text(
                            s.stockLeft(p.stock, p.unit),
                            style: tt.bodySmall?.copyWith(
                              color: AngkorTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              if (report.debtors.isNotEmpty) ...[
                const Divider(),
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 4),
                  child: Text(
                    s.whoOwes,
                    style: tt.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AngkorTheme.textSecondary,
                    ),
                  ),
                ),
                for (final c in report.debtors.take(4))
                  InkWell(
                    onTap: () => openFeature(context, Feature.debts),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              c.name.trim().isEmpty ? '?' : c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.bodyLarge?.copyWith(fontSize: 15),
                            ),
                          ),
                          Text(
                            Money.usd(c.balanceCents),
                            style: tt.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),

        // 9. Export & Share
        SectionTitle(s.exportAndShare),
        ElevatedButton.icon(
          key: const Key('report-share-telegram-btn'),
          onPressed: () => _shareTelegram(summaryText),
          icon: const Icon(LucideIcons.send, size: 18),
          label: Text(s.shareTelegram),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('report-copy-text-btn'),
                onPressed: () => _copyText(summaryText),
                icon: const Icon(LucideIcons.copy, size: 18),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(s.copyText),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('report-export-csv-btn'),
                onPressed: () => _exportCsv(report, periodLabel),
                icon: const Icon(LucideIcons.fileSpreadsheet, size: 18),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(s.exportCsv),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  int _metricValue(ProductReportRow r, ProductRankBy by) => switch (by) {
        ProductRankBy.sales => r.salesCents,
        ProductRankBy.quantity => r.quantity,
        ProductRankBy.profit => r.profitCents,
      };
}

/// Borderless tonal segmented bar with floating white active pill.
class _PeriodControl extends StatelessWidget {
  const _PeriodControl({
    required this.selected,
    required this.onSelected,
  });

  final ReportPeriodKind selected;
  final ValueChanged<ReportPeriodKind> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final options = [
      (ReportPeriodKind.today, s.reportPeriodToday),
      (ReportPeriodKind.last7Days, s.reportPeriod7d),
      (ReportPeriodKind.thisMonth, s.reportPeriodMonth),
      (ReportPeriodKind.custom, s.reportPeriodCustom),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AngkorTheme.border,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final (kind, label) in options)
            Expanded(
              child: GestureDetector(
                key: Key('report-period-${kind.name}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelected(kind),
                child: AnimatedContainer(
                  duration: MediaQuery.of(context).disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  height: 38,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: kind == selected
                        ? AngkorTheme.white
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                          kind == selected ? FontWeight.w700 : FontWeight.w500,
                      color: kind == selected
                          ? AngkorTheme.dark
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

class _ExecutiveMiniMetric extends StatelessWidget {
  const _ExecutiveMiniMetric({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.sub,
  });

  final String label;
  final String value;
  final Color valueColor;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tt.labelSmall?.copyWith(fontSize: 11.5),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: tt.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          sub,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tt.labelSmall?.copyWith(fontSize: 10.5),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    required this.dashed,
  });

  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dashed)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 5, height: 2, color: color),
              const SizedBox(width: 2),
              Container(width: 5, height: 2, color: color),
            ],
          )
        else
          Container(
            width: 12,
            height: 2.5,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        const SizedBox(width: 6),
        Text(label, style: tt.labelSmall?.copyWith(fontSize: 11.5)),
      ],
    );
  }
}

class _CleanTextLine extends StatelessWidget {
  const _CleanTextLine({
    required this.label,
    required this.value,
    this.valueColor = AngkorTheme.dark,
    this.bold = false,
    this.subtle = false,
  });

  final String label;
  final String value;
  final Color valueColor;
  final bool bold;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: subtle ? 10 : 13),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: subtle
                  ? tt.bodySmall?.copyWith(color: AngkorTheme.textSecondary)
                  : (bold
                      ? tt.titleSmall?.copyWith(fontWeight: FontWeight.w600)
                      : tt.bodyLarge?.copyWith(fontSize: 15)),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: (subtle ? tt.bodySmall : tt.titleSmall)?.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _CleanProductRow extends StatelessWidget {
  const _CleanProductRow({
    required this.rank,
    required this.row,
    required this.rankBy,
    required this.maxMetric,
  });

  final int rank;
  final ProductReportRow row;
  final ProductRankBy rankBy;
  final int maxMetric;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final currentMetric = switch (rankBy) {
      ProductRankBy.sales => row.salesCents,
      ProductRankBy.quantity => row.quantity,
      ProductRankBy.profit => row.profitCents,
    };
    final ratio = maxMetric <= 0
        ? 0.0
        : (currentMetric.abs() / maxMetric.abs()).clamp(0.0, 1.0);
    final trailingText = switch (rankBy) {
      ProductRankBy.sales => Money.usd(row.salesCents),
      ProductRankBy.quantity => '${row.quantity} ${row.product.unit}',
      ProductRankBy.profit => row.profitCents >= 0
          ? '+${Money.usd(row.profitCents)}'
          : '−${Money.usd(-row.profitCents)}',
    };
    final trailingColor = switch (rankBy) {
      ProductRankBy.sales => AngkorTheme.success,
      ProductRankBy.quantity => AngkorTheme.dark,
      ProductRankBy.profit =>
        row.profitCents >= 0 ? AngkorTheme.success : AngkorTheme.error,
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 24,
          child: Text(
            rank.toString().padLeft(2, '0'),
            style: tt.labelMedium?.copyWith(
              fontSize: 12,
              color: AngkorTheme.gray,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      row.product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.titleSmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    trailingText,
                    style: tt.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: trailingColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 3,
                        backgroundColor: AngkorTheme.lightGray,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AngkorTheme.dark,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    s.unitsSold(row.quantity, row.product.unit),
                    style: tt.labelSmall,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CleanExpenseRow extends StatelessWidget {
  const _CleanExpenseRow({required this.slice});
  final BreakdownSlice slice;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  slice.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.bodyLarge?.copyWith(fontSize: 15),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(slice.share * 100).round()}%',
                style: tt.bodySmall,
              ),
              const SizedBox(width: 10),
              Text(
                Money.usd(slice.amountCents),
                style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: slice.share.clamp(0.0, 1.0),
              minHeight: 3,
              backgroundColor: AngkorTheme.lightGray,
              valueColor: const AlwaysStoppedAnimation<Color>(AngkorTheme.dark),
            ),
          ),
        ],
      ),
    );
  }
}
