import '../core/i18n/strings.dart';
import '../core/money.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'insights.dart';

/// Time period preset options for the Business Report Hub.
enum ReportPeriodKind { today, last7Days, thisMonth, custom }

/// Ranking order for the Top Products table inside a report.
enum ProductRankBy { sales, quantity, profit }

/// One product's aggregated sales, quantity, cost, and estimated profit.
class ProductReportRow {
  const ProductReportRow({
    required this.product,
    required this.quantity,
    required this.salesCents,
    required this.costCents,
  });

  final Product product;
  final int quantity;
  final int salesCents;
  final int costCents;

  int get profitCents => salesCents - costCents;
}

/// Complete financial & operational report calculated strictly from real shop
/// records in [BusinessStore].
class BusinessReport {
  const BusinessReport({
    required this.kind,
    required this.period,
    required this.previousPeriod,
    required this.summary,
    required this.previousSummary,
    required this.saleCount,
    required this.expenseCount,
    required this.avgSaleCents,
    required this.estimatedCogsCents,
    required this.hasTrackedCostData,
    required this.profitMarginPct,
    required this.expenseRatioPct,
    required this.salesDeltaPct,
    required this.profitDeltaPct,
    required this.usdTxnCount,
    required this.khrTxnCount,
    required this.usdTotalCents,
    required this.khrTotalCents,
    required this.series,
    required this.products,
    required this.salesByCategory,
    required this.expensesByCategory,
    required this.inventory,
    required this.lowStock,
    required this.debtors,
    required this.totalOwedCents,
    required this.periodTxns,
  });

  final ReportPeriodKind kind;
  final Period period;
  final Period previousPeriod;
  final Summary summary;
  final Summary previousSummary;
  final int saleCount;
  final int expenseCount;
  final int avgSaleCents;
  final int estimatedCogsCents;
  final bool hasTrackedCostData;
  final double profitMarginPct;
  final double expenseRatioPct;
  final double? salesDeltaPct;
  final double? profitDeltaPct;
  final int usdTxnCount;
  final int khrTxnCount;
  final int usdTotalCents;
  final int khrTotalCents;
  final List<ChartPoint> series;
  final List<ProductReportRow> products;
  final List<BreakdownSlice> salesByCategory;
  final List<BreakdownSlice> expensesByCategory;
  final InventoryValuation inventory;
  final List<Product> lowStock;
  final List<Customer> debtors;
  final int totalOwedCents;
  final List<Txn> periodTxns;

  int get grossProfitCents => summary.salesCents - estimatedCogsCents;
  int get netProfitCents => summary.profitCents;

  /// Inclusive end day for user-facing display (`period.end` is exclusive).
  DateTime get inclusiveEnd => DateTime(
        period.end.year,
        period.end.month,
        period.end.day - 1,
      );

  /// Products sorted by [rankBy].
  List<ProductReportRow> rankedProducts(ProductRankBy rankBy) {
    final copy = List<ProductReportRow>.of(products);
    copy.sort((a, b) {
      final primary = switch (rankBy) {
        ProductRankBy.sales => b.salesCents.compareTo(a.salesCents),
        ProductRankBy.quantity => b.quantity.compareTo(a.quantity),
        ProductRankBy.profit => b.profitCents.compareTo(a.profitCents),
      };
      if (primary != 0) return primary;
      return b.salesCents.compareTo(a.salesCents);
    });
    return copy;
  }
}

/// Pure business report computation and text / CSV export builder.
class ReportEngine {
  ReportEngine._();

  /// Resolves the exact `[start, end)` [Period] for [kind].
  static Period periodFor(
    ReportPeriodKind kind,
    DateTime anchorDay, {
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final day = Period.dayStart(anchorDay);
    switch (kind) {
      case ReportPeriodKind.today:
        return Period.day(day);
      case ReportPeriodKind.last7Days:
        return Period(
          DateTime(day.year, day.month, day.day - 6),
          DateTime(day.year, day.month, day.day + 1),
        );
      case ReportPeriodKind.thisMonth:
        return Period.month(day);
      case ReportPeriodKind.custom:
        var s = Period.dayStart(customStart ?? DateTime(day.year, day.month, day.day - 6));
        var e = Period.dayStart(customEnd ?? day);
        if (e.isBefore(s)) {
          final tmp = s;
          s = e;
          e = tmp;
        }
        return Period(s, DateTime(e.year, e.month, e.day + 1));
    }
  }

  /// Equal-length comparison window immediately preceding [period].
  static Period previousPeriodFor(ReportPeriodKind kind, Period period) {
    if (kind == ReportPeriodKind.thisMonth) {
      return Period.previousMonth(period.start);
    }
    final days = period.end.difference(period.start).inDays.clamp(1, 3650);
    return Period(
      DateTime(period.start.year, period.start.month, period.start.day - days),
      period.start,
    );
  }

  static double? _deltaPct(int current, int previous) {
    if (previous <= 0) return null;
    return ((current - previous) * 100.0) / previous;
  }

  /// Generates a complete [BusinessReport] from [store].
  static BusinessReport generate({
    required BusinessStore store,
    required ReportPeriodKind kind,
    required DateTime anchorDay,
    DateTime? customStart,
    DateTime? customEnd,
    String directSalesLabel = 'Direct sales',
    required String otherLabel,
  }) {
    return generateFromData(
      txns: store.txns,
      products: store.products,
      customers: store.customers,
      kind: kind,
      anchorDay: anchorDay,
      customStart: customStart,
      customEnd: customEnd,
      directSalesLabel: directSalesLabel,
      otherLabel: otherLabel,
    );
  }

  /// Pure data-driven report generator (easy to unit test without storage).
  static BusinessReport generateFromData({
    required List<Txn> txns,
    required List<Product> products,
    required List<Customer> customers,
    required ReportPeriodKind kind,
    required DateTime anchorDay,
    DateTime? customStart,
    DateTime? customEnd,
    String directSalesLabel = 'Direct sales',
    required String otherLabel,
  }) {
    final period = periodFor(
      kind,
      anchorDay,
      customStart: customStart,
      customEnd: customEnd,
    );
    final prevPeriod = previousPeriodFor(kind, period);
    final summary = Insights.summarize(txns, period);
    final prevSummary = Insights.summarize(txns, prevPeriod);

    final byId = {for (final p in products) p.id: p};
    final qtyMap = <String, int>{};
    final revMap = <String, int>{};
    final costMap = <String, int>{};

    var saleCount = 0;
    var expenseCount = 0;
    var estimatedCogs = 0;
    var hasTrackedCost = false;
    var usdCount = 0;
    var khrCount = 0;
    var usdTotal = 0;
    var khrTotal = 0;
    final periodTxns = <Txn>[];

    for (final t in txns) {
      if (!period.contains(t.date)) continue;
      periodTxns.add(t);
      if (t.currency == Currency.usd) {
        usdCount++;
        usdTotal += t.amountCents;
      } else {
        khrCount++;
        khrTotal += t.amountCents;
      }

      if (t.isSale) {
        saleCount++;
        if (t.items.isNotEmpty) {
          for (final item in t.items) {
            qtyMap[item.productId] = (qtyMap[item.productId] ?? 0) + item.quantity;
            revMap[item.productId] = (revMap[item.productId] ?? 0) + item.totalCents;
            final prod = byId[item.productId];
            if (prod != null && prod.costCents > 0) {
              final c = prod.costCents * item.quantity;
              costMap[item.productId] = (costMap[item.productId] ?? 0) + c;
              estimatedCogs += c;
              hasTrackedCost = true;
            }
          }
        } else if (t.productId != null) {
          final q = t.quantity ?? 1;
          qtyMap[t.productId!] = (qtyMap[t.productId!] ?? 0) + q;
          revMap[t.productId!] = (revMap[t.productId!] ?? 0) + t.amountCents;
          final prod = byId[t.productId!];
          if (prod != null && prod.costCents > 0) {
            final c = prod.costCents * q;
            costMap[t.productId!] = (costMap[t.productId!] ?? 0) + c;
            estimatedCogs += c;
            hasTrackedCost = true;
          }
        }
      } else {
        expenseCount++;
      }
    }

    final productRows = <ProductReportRow>[
      for (final id in qtyMap.keys)
        if (byId[id] != null)
          ProductReportRow(
            product: byId[id]!,
            quantity: qtyMap[id]!,
            salesCents: revMap[id]!,
            costCents: costMap[id] ?? 0,
          ),
    ]..sort((a, b) => b.salesCents.compareTo(a.salesCents));

    final avgSale = saleCount == 0 ? 0 : summary.salesCents ~/ saleCount;
    final marginPct = summary.salesCents == 0
        ? 0.0
        : (summary.profitCents * 100.0) / summary.salesCents;
    final expenseRatio = summary.salesCents == 0
        ? (summary.expenseCents > 0 ? 100.0 : 0.0)
        : (summary.expenseCents * 100.0) / summary.salesCents;

    return BusinessReport(
      kind: kind,
      period: period,
      previousPeriod: prevPeriod,
      summary: summary,
      previousSummary: prevSummary,
      saleCount: saleCount,
      expenseCount: expenseCount,
      avgSaleCents: avgSale,
      estimatedCogsCents: estimatedCogs,
      hasTrackedCostData: hasTrackedCost,
      profitMarginPct: marginPct,
      expenseRatioPct: expenseRatio,
      salesDeltaPct: _deltaPct(summary.salesCents, prevSummary.salesCents),
      profitDeltaPct: _deltaPct(summary.profitCents, prevSummary.profitCents),
      usdTxnCount: usdCount,
      khrTxnCount: khrCount,
      usdTotalCents: usdTotal,
      khrTotalCents: khrTotal,
      series: _buildSeries(txns, kind, period),
      products: productRows,
      salesByCategory: Insights.salesBreakdown(
        txns,
        products,
        period,
        directSalesLabel: directSalesLabel,
        otherLabel: otherLabel,
        maxSlices: 5,
      ),
      expensesByCategory: Insights.expenseBreakdown(
        txns,
        period,
        otherLabel: otherLabel,
        maxSlices: 6,
      ),
      inventory: Insights.inventoryValue(products),
      lowStock: Insights.lowStock(products),
      debtors: Insights.debtors(customers),
      totalOwedCents: Insights.totalOwed(customers),
      periodTxns: periodTxns,
    );
  }

  /// Builds time-series buckets with at least 7 points so trend lines are
  /// always legible (per UI/UX Pro Max chart guidelines).
  static List<ChartPoint> _buildSeries(
    List<Txn> txns,
    ReportPeriodKind kind,
    Period period,
  ) {
    ChartPoint bucket(DateTime start, DateTime end) {
      final s = Insights.summarize(txns, Period(start, end));
      return ChartPoint(
        date: start,
        endDate: end,
        salesCents: s.salesCents,
        expenseCents: s.expenseCents,
        count: s.count,
      );
    }

    // For a single-day view, show the 7-day rolling window ending on that day.
    final spanDays = period.end.difference(period.start).inDays;
    if (kind == ReportPeriodKind.today || spanDays <= 3) {
      final lastDay = DateTime(
        period.end.year,
        period.end.month,
        period.end.day - 1,
      );
      return [
        for (var i = 6; i >= 0; i--)
          () {
            final d = DateTime(lastDay.year, lastDay.month, lastDay.day - i);
            return bucket(d, DateTime(d.year, d.month, d.day + 1));
          }(),
      ];
    }

    if (spanDays <= 14) {
      return [
        for (var i = 0; i < spanDays; i++)
          () {
            final d = DateTime(
              period.start.year,
              period.start.month,
              period.start.day + i,
            );
            return bucket(d, DateTime(d.year, d.month, d.day + 1));
          }(),
      ];
    }

    if (spanDays <= 62) {
      const targetBuckets = 15;
      final step = (spanDays / targetBuckets).ceil().clamp(1, 7);
      final pts = <ChartPoint>[];
      var cur = period.start;
      while (cur.isBefore(period.end)) {
        final next = DateTime(cur.year, cur.month, cur.day + step);
        final clamped = next.isAfter(period.end) ? period.end : next;
        pts.add(bucket(cur, clamped));
        cur = clamped;
      }
      return pts;
    }

    // Longer custom ranges (> 2 months): weekly or monthly buckets.
    const targetBuckets = 12;
    final step = (spanDays / targetBuckets).ceil().clamp(7, 31);
    final pts = <ChartPoint>[];
    var cur = period.start;
    while (cur.isBefore(period.end)) {
      final next = DateTime(cur.year, cur.month, cur.day + step);
      final clamped = next.isAfter(period.end) ? period.end : next;
      pts.add(bucket(cur, clamped));
      cur = clamped;
    }
    return pts;
  }

  /// Human-readable label for a report period.
  static String periodLabel(
    BusinessReport report,
    DateTime now,
    S s,
  ) {
    switch (report.kind) {
      case ReportPeriodKind.today:
        return s.dayLabel(report.period.start, now);
      case ReportPeriodKind.last7Days:
        return '${s.shortDate(report.period.start)} – ${s.shortDate(report.inclusiveEnd)}';
      case ReportPeriodKind.thisMonth:
        return s.monthYear(report.period.start);
      case ReportPeriodKind.custom:
        if (report.period.start == report.inclusiveEnd) {
          return s.fullDate(report.period.start);
        }
        return '${s.shortDate(report.period.start)} – ${s.shortDate(report.inclusiveEnd)}';
    }
  }

  /// Clean bilingual plain-text report for Telegram share or clipboard copy.
  static String buildSummaryText({
    required BusinessReport report,
    required BusinessSettings settings,
    required String periodLabel,
    required S s,
  }) {
    final shop = settings.businessName.trim().isEmpty
        ? S.appName
        : settings.businessName.trim();
    final sum = report.summary;
    final profitLabel = sum.profitCents >= 0 ? s.netProfit : s.netLoss;
    final b = StringBuffer()
      ..writeln('${s.reportTitle} — $shop')
      ..writeln(periodLabel)
      ..writeln()
      ..writeln('${s.sales}: ${Money.usd(sum.salesCents)}')
      ..writeln('${s.expenses}: ${Money.usd(sum.expenseCents)}')
      ..writeln(
        '$profitLabel: ${Money.usd(sum.profitCents.abs())} (${report.profitMarginPct.round()}%)',
      )
      ..writeln(
        '${s.transactions}: ${sum.count} (${report.saleCount} ${s.sales.toLowerCase()} / ${report.expenseCount} ${s.expenses.toLowerCase()})',
      );

    if (report.products.isNotEmpty) {
      b
        ..writeln()
        ..writeln('${s.topProducts}:');
      for (final row in report.products.take(5)) {
        b.writeln(
          '- ${row.product.name} × ${row.quantity} (${Money.usd(row.salesCents)})',
        );
      }
    }

    if (report.lowStock.isNotEmpty) {
      b
        ..writeln()
        ..writeln(
          '${s.lowStockTitle}: ${report.lowStock.map((p) => '${p.name} (${p.stock} ${p.unit})').join(', ')}',
        );
    }

    if (report.totalOwedCents > 0) {
      b
        ..writeln()
        ..writeln('${s.totalOwed}: ${Money.usd(report.totalOwedCents)}');
    }

    b
      ..writeln()
      ..write('— ${S.appName}');
    return b.toString();
  }

  static String _csvCell(String raw) {
    var v = raw;
    // Neutralize spreadsheet formula injection characters.
    if (v.isNotEmpty &&
        (v.startsWith('=') ||
            v.startsWith('+') ||
            v.startsWith('-') ||
            v.startsWith('@'))) {
      v = "'$v";
    }
    if (v.contains(',') ||
        v.contains('"') ||
        v.contains('\n') ||
        v.contains('\r')) {
      return '"${v.replaceAll('"', '""')}"';
    }
    return v;
  }

  /// Generates RFC-4180 CSV for the selected report period.
  static String buildCsv({
    required BusinessReport report,
    required BusinessSettings settings,
    required String periodLabel,
  }) {
    String fmtDate(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    String fmtTime(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    String fmtUsd(int cents) => (cents / 100.0).toStringAsFixed(2);

    final b = StringBuffer()
      ..writeln('Business,${_csvCell(settings.businessName)}')
      ..writeln('Period,${_csvCell(periodLabel)}')
      ..writeln('Sales (USD),${fmtUsd(report.summary.salesCents)}')
      ..writeln('Expenses (USD),${fmtUsd(report.summary.expenseCents)}')
      ..writeln('Net Profit (USD),${fmtUsd(report.netProfitCents)}')
      ..writeln('Records,${report.summary.count}')
      ..writeln()
      ..writeln('Date,Time,Type,Note,Currency,Original Amount,Amount (USD)');

    for (final t in report.periodTxns) {
      final orig = t.currency == Currency.usd
          ? fmtUsd(t.originalMinor)
          : '${t.originalMinor}';
      b.writeln([
        fmtDate(t.date),
        fmtTime(t.date),
        t.type.name,
        _csvCell(t.note),
        t.currency.name.toUpperCase(),
        orig,
        fmtUsd(t.amountCents),
      ].join(','));
    }
    return b.toString();
  }
}
