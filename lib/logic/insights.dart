import '../data/models.dart';

/// Totals for a period. Profit = sales − expenses (simple cash basis).
class Summary {
  const Summary({
    required this.salesCents,
    required this.expenseCents,
    required this.count,
  });

  final int salesCents;
  final int expenseCents;
  final int count;

  int get profitCents => salesCents - expenseCents;
  bool get isEmpty => count == 0;

  static const zero = Summary(salesCents: 0, expenseCents: 0, count: 0);
}

class DayTotal {
  const DayTotal(this.day, this.summary);
  final DateTime day;
  final Summary summary;
}

class ProductRank {
  const ProductRank(this.product, this.quantity, this.salesCents);
  final Product product;
  final int quantity;
  final int salesCents;
}

/// Time window options for the interactive Data Analytics dashboard.
enum AnalyticsRange { week7d, month1m, quarter3m, year1y, all }

/// One bucket on the revenue / expense / profit analytics chart.
class ChartPoint {
  const ChartPoint({
    required this.date,
    required this.endDate,
    required this.salesCents,
    required this.expenseCents,
    required this.count,
  });

  final DateTime date;
  final DateTime endDate;
  final int salesCents;
  final int expenseCents;
  final int count;

  int get profitCents => salesCents - expenseCents;
}

/// One slice of a sales or expense breakdown donut chart.
class BreakdownSlice {
  const BreakdownSlice({
    required this.id,
    required this.label,
    required this.amountCents,
    required this.count,
    required this.share,
    this.isOther = false,
  });

  final String id;
  final String label;
  final int amountCents;
  final int count;
  final double share;
  final bool isOther;
}

/// Period-over-period financial metrics computed strictly from real records.
class RangeMetrics {
  const RangeMetrics({
    required this.current,
    required this.previous,
    required this.saleCount,
    required this.expenseCount,
    required this.avgSaleCents,
    required this.profitMarginPct,
    required this.expenseRatioPct,
    required this.salesDeltaPct,
    required this.profitDeltaPct,
  });

  final Summary current;
  final Summary previous;
  final int saleCount;
  final int expenseCount;
  final int avgSaleCents;
  final double profitMarginPct;
  final double expenseRatioPct;
  final double? salesDeltaPct;
  final double? profitDeltaPct;
}

/// Live valuation of all items currently in Stock.
class InventoryValuation {
  const InventoryValuation({
    required this.productCount,
    required this.totalUnits,
    required this.retailValueCents,
    required this.costValueCents,
    required this.lowStockCount,
    required this.outOfStockCount,
  });

  final int productCount;
  final int totalUnits;
  final int retailValueCents;
  final int costValueCents;
  final int lowStockCount;
  final int outOfStockCount;

  int get potentialProfitCents => retailValueCents - costValueCents;
}

/// A date range [start, end).
class Period {
  const Period(this.start, this.end);
  final DateTime start;
  final DateTime end;

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  static DateTime dayStart(DateTime d) => DateTime(d.year, d.month, d.day);

  static Period day(DateTime d) {
    final s = dayStart(d);
    return Period(s, DateTime(s.year, s.month, s.day + 1));
  }

  /// Monday-start week containing [d].
  static Period week(DateTime d) {
    final s = DateTime(d.year, d.month, d.day - (d.weekday - 1));
    return Period(s, DateTime(s.year, s.month, s.day + 7));
  }

  static Period month(DateTime d) =>
      Period(DateTime(d.year, d.month), DateTime(d.year, d.month + 1));

  static Period previousMonth(DateTime d) =>
      Period(DateTime(d.year, d.month - 1), DateTime(d.year, d.month));

  static Period year(DateTime d) =>
      Period(DateTime(d.year), DateTime(d.year + 1));
}

enum TipKind {
  noRecordToday,
  lowStock,
  debts,
  loss,
  highExpenses,
  profitUp,
  profitDown,
  bestSeller,
  goodStart,
}

/// A business recommendation. The text is produced by the UI in the
/// owner's language from these facts.
class Tip {
  const Tip(this.kind, {this.names = const [], this.cents = 0, this.percent = 0});
  final TipKind kind;
  final List<String> names;
  final int cents;
  final int percent;

  /// Higher = more urgent.
  bool get isWarning => const {
        TipKind.lowStock,
        TipKind.debts,
        TipKind.loss,
        TipKind.highExpenses,
        TipKind.profitDown,
      }.contains(kind);
}

class Insights {
  Insights._();

  static Summary summarize(Iterable<Txn> txns, Period p) {
    var sales = 0, expenses = 0, count = 0;
    for (final t in txns) {
      if (!p.contains(t.date)) continue;
      count++;
      if (t.isSale) {
        sales += t.amountCents;
      } else {
        expenses += t.amountCents;
      }
    }
    return Summary(salesCents: sales, expenseCents: expenses, count: count);
  }

  /// The last [days] days, oldest first, ending today.
  static List<DayTotal> lastDays(Iterable<Txn> txns, DateTime now,
      {int days = 7}) {
    final today = Period.dayStart(now);
    return [
      for (var i = days - 1; i >= 0; i--)
        () {
          final d = DateTime(today.year, today.month, today.day - i);
          return DayTotal(d, summarize(txns, Period.day(d)));
        }(),
    ];
  }

  /// Products ranked by quantity sold in [p] (only sales made from Stock).
  static List<ProductRank> topProducts(
      Iterable<Txn> txns, Iterable<Product> products, Period p) {
    final qty = <String, int>{};
    final cents = <String, int>{};
    for (final t in txns) {
      if (!t.isSale || !p.contains(t.date)) continue;
      if (t.items.isNotEmpty) {
        for (final item in t.items) {
          qty[item.productId] = (qty[item.productId] ?? 0) + item.quantity;
          cents[item.productId] =
              (cents[item.productId] ?? 0) + item.totalCents;
        }
      } else if (t.productId != null) {
        qty[t.productId!] = (qty[t.productId!] ?? 0) + (t.quantity ?? 0);
        cents[t.productId!] = (cents[t.productId!] ?? 0) + t.amountCents;
      }
    }
    final byId = {for (final p in products) p.id: p};
    final list = [
      for (final id in qty.keys)
        if (byId[id] != null) ProductRank(byId[id]!, qty[id]!, cents[id]!),
    ]..sort((a, b) {
        final c = b.quantity.compareTo(a.quantity);
        return c != 0 ? c : b.salesCents.compareTo(a.salesCents);
      });
    return list;
  }

  static List<Product> lowStock(Iterable<Product> products) =>
      products.where((p) => p.isLow).toList()
        ..sort((a, b) => a.stock.compareTo(b.stock));

  /// Customers who still owe money, biggest debt first.
  static List<Customer> debtors(Iterable<Customer> customers) =>
      customers.where((c) => c.balanceCents > 0).toList()
        ..sort((a, b) => b.balanceCents.compareTo(a.balanceCents));

  static int totalOwed(Iterable<Customer> customers) => customers.fold(
      0, (sum, c) => sum + (c.balanceCents > 0 ? c.balanceCents : 0));

  /// Date range covering [range], ending at end-of-day [now].
  static Period rangePeriod(
      AnalyticsRange range, DateTime now, Iterable<Txn> txns) {
    final today = Period.dayStart(now);
    final end = DateTime(today.year, today.month, today.day + 1);
    switch (range) {
      case AnalyticsRange.week7d:
        return Period(DateTime(today.year, today.month, today.day - 6), end);
      case AnalyticsRange.month1m:
        return Period(DateTime(today.year, today.month, today.day - 29), end);
      case AnalyticsRange.quarter3m:
        return Period(DateTime(today.year, today.month, today.day - 89), end);
      case AnalyticsRange.year1y:
        return Period(DateTime(today.year, today.month - 11, 1), end);
      case AnalyticsRange.all:
        DateTime? earliest;
        for (final t in txns) {
          final d = Period.dayStart(t.date);
          if (earliest == null || d.isBefore(earliest)) earliest = d;
        }
        return Period(
          earliest ?? DateTime(today.year, today.month, today.day - 6),
          end,
        );
    }
  }

  /// Equal-length period immediately preceding [rangePeriod] for delta badges.
  static Period? previousRangePeriod(AnalyticsRange range, DateTime now) {
    final today = Period.dayStart(now);
    switch (range) {
      case AnalyticsRange.week7d:
        final end = DateTime(today.year, today.month, today.day - 6);
        return Period(DateTime(end.year, end.month, end.day - 7), end);
      case AnalyticsRange.month1m:
        final end = DateTime(today.year, today.month, today.day - 29);
        return Period(DateTime(end.year, end.month, end.day - 30), end);
      case AnalyticsRange.quarter3m:
        final end = DateTime(today.year, today.month, today.day - 89);
        return Period(DateTime(end.year, end.month, end.day - 90), end);
      case AnalyticsRange.year1y:
        final end = DateTime(today.year, today.month - 11, 1);
        return Period(DateTime(end.year - 1, end.month, 1), end);
      case AnalyticsRange.all:
        return null;
    }
  }

  static double? _deltaPct(int current, int previous) {
    if (previous <= 0) return null;
    return ((current - previous) * 100.0) / previous;
  }

  /// Computes KPI totals, ratios, and period-over-period comparisons.
  static RangeMetrics metricsForRange(
      Iterable<Txn> txns, AnalyticsRange range, DateTime now) {
    final p = rangePeriod(range, now, txns);
    final prevP = previousRangePeriod(range, now);
    final cur = summarize(txns, p);
    final prev = prevP == null ? Summary.zero : summarize(txns, prevP);

    var saleCount = 0;
    var expenseCount = 0;
    for (final t in txns) {
      if (!p.contains(t.date)) continue;
      if (t.isSale) {
        saleCount++;
      } else {
        expenseCount++;
      }
    }
    final avgSale = saleCount == 0 ? 0 : cur.salesCents ~/ saleCount;
    final marginPct = cur.salesCents == 0
        ? 0.0
        : (cur.profitCents * 100.0) / cur.salesCents;
    final expenseRatio = cur.salesCents == 0
        ? (cur.expenseCents > 0 ? 100.0 : 0.0)
        : (cur.expenseCents * 100.0) / cur.salesCents;

    return RangeMetrics(
      current: cur,
      previous: prev,
      saleCount: saleCount,
      expenseCount: expenseCount,
      avgSaleCents: avgSale,
      profitMarginPct: marginPct,
      expenseRatioPct: expenseRatio,
      salesDeltaPct: _deltaPct(cur.salesCents, prev.salesCents),
      profitDeltaPct: _deltaPct(cur.profitCents, prev.profitCents),
    );
  }

  /// Time-series buckets for smooth spline & area charts.
  static List<ChartPoint> series(
      Iterable<Txn> txns, AnalyticsRange range, DateTime now) {
    final today = Period.dayStart(now);
    final points = <ChartPoint>[];

    ChartPoint bucket(DateTime start, DateTime end) {
      final s = summarize(txns, Period(start, end));
      return ChartPoint(
        date: start,
        endDate: end,
        salesCents: s.salesCents,
        expenseCents: s.expenseCents,
        count: s.count,
      );
    }

    switch (range) {
      case AnalyticsRange.week7d:
        for (var i = 6; i >= 0; i--) {
          final d = DateTime(today.year, today.month, today.day - i);
          points.add(bucket(d, DateTime(d.year, d.month, d.day + 1)));
        }
      case AnalyticsRange.month1m:
        // 15 two-day buckets across 30 days: smooth curve with legible points.
        for (var i = 14; i >= 0; i--) {
          final start = DateTime(today.year, today.month, today.day - i * 2 - 1);
          final end = DateTime(start.year, start.month, start.day + 2);
          points.add(bucket(start, end));
        }
      case AnalyticsRange.quarter3m:
        // 13 weekly buckets across ~90 days.
        for (var i = 12; i >= 0; i--) {
          final end = DateTime(today.year, today.month, today.day + 1 - i * 7);
          final start = DateTime(end.year, end.month, end.day - 7);
          points.add(bucket(start, end));
        }
      case AnalyticsRange.year1y:
        // 12 monthly buckets ending in current month.
        for (var i = 11; i >= 0; i--) {
          final start = DateTime(today.year, today.month - i, 1);
          final end = DateTime(start.year, start.month + 1, 1);
          points.add(bucket(start, end));
        }
      case AnalyticsRange.all:
        final p = rangePeriod(AnalyticsRange.all, now, txns);
        final spanDays = p.end.difference(p.start).inDays;
        if (spanDays <= 14) {
          final count = spanDays < 7 ? 7 : spanDays;
          for (var i = count - 1; i >= 0; i--) {
            final d = DateTime(today.year, today.month, today.day - i);
            points.add(bucket(d, DateTime(d.year, d.month, d.day + 1)));
          }
        } else if (spanDays <= 95) {
          const buckets = 10;
          final step = (spanDays / buckets).ceil();
          var cur = p.start;
          while (cur.isBefore(p.end)) {
            final next = DateTime(cur.year, cur.month, cur.day + step);
            final clamped = next.isAfter(p.end) ? p.end : next;
            points.add(bucket(cur, clamped));
            cur = clamped;
          }
        } else {
          var cur = DateTime(p.start.year, p.start.month, 1);
          final limit = DateTime(today.year, today.month + 1, 1);
          while (cur.isBefore(limit)) {
            final next = DateTime(cur.year, cur.month + 1, 1);
            points.add(bucket(cur, next));
            cur = next;
          }
        }
    }
    return points;
  }

  /// Breakdown of sales by top products + direct/other cash sales.
  static List<BreakdownSlice> salesBreakdown(
    Iterable<Txn> txns,
    Iterable<Product> products,
    Period p, {
    required String directSalesLabel,
    required String otherLabel,
    int maxSlices = 5,
  }) {
    final byId = {for (final prod in products) prod.id: prod};
    final totals = <String, int>{};
    final counts = <String, int>{};
    final labels = <String, String>{};
    var directCents = 0;
    var directCount = 0;
    var grandTotal = 0;

    for (final t in txns) {
      if (!t.isSale || !p.contains(t.date)) continue;
      grandTotal += t.amountCents;
      if (t.items.isNotEmpty) {
        for (final item in t.items) {
          final key = 'p:${item.productId}';
          totals[key] = (totals[key] ?? 0) + item.totalCents;
          counts[key] = (counts[key] ?? 0) + item.quantity;
          labels[key] = byId[item.productId]?.name ??
              (item.name.isNotEmpty ? item.name : otherLabel);
        }
      } else if (t.productId != null) {
        final key = 'p:${t.productId}';
        totals[key] = (totals[key] ?? 0) + t.amountCents;
        counts[key] = (counts[key] ?? 0) + (t.quantity ?? 1);
        labels[key] = byId[t.productId!]?.name ??
            (t.note.isNotEmpty ? t.note : otherLabel);
      } else {
        directCents += t.amountCents;
        directCount++;
      }
    }
    if (directCents > 0) {
      totals['direct'] = directCents;
      counts['direct'] = directCount;
      labels['direct'] = directSalesLabel;
    }
    return _buildSlices(totals, counts, labels, grandTotal,
        otherLabel: otherLabel, maxSlices: maxSlices);
  }

  /// Breakdown of expenses grouped by note / expense category.
  static List<BreakdownSlice> expenseBreakdown(
    Iterable<Txn> txns,
    Period p, {
    required String otherLabel,
    int maxSlices = 5,
  }) {
    final totals = <String, int>{};
    final counts = <String, int>{};
    final labels = <String, String>{};
    var grandTotal = 0;

    for (final t in txns) {
      if (t.isSale || !p.contains(t.date)) continue;
      grandTotal += t.amountCents;
      final raw = t.note.trim();
      final label = raw.isEmpty ? otherLabel : raw;
      final key = label.toLowerCase();
      totals[key] = (totals[key] ?? 0) + t.amountCents;
      counts[key] = (counts[key] ?? 0) + 1;
      labels.putIfAbsent(key, () => label);
    }
    return _buildSlices(totals, counts, labels, grandTotal,
        otherLabel: otherLabel, maxSlices: maxSlices);
  }

  static List<BreakdownSlice> _buildSlices(
    Map<String, int> totals,
    Map<String, int> counts,
    Map<String, String> labels,
    int grandTotal, {
    required String otherLabel,
    required int maxSlices,
  }) {
    if (grandTotal <= 0 || totals.isEmpty) return const [];
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final result = <BreakdownSlice>[];
    final keep = entries.length > maxSlices ? maxSlices - 1 : entries.length;
    for (var i = 0; i < keep; i++) {
      final e = entries[i];
      result.add(BreakdownSlice(
        id: e.key,
        label: labels[e.key] ?? otherLabel,
        amountCents: e.value,
        count: counts[e.key] ?? 0,
        share: e.value / grandTotal,
      ));
    }
    if (entries.length > maxSlices) {
      var restCents = 0;
      var restCount = 0;
      for (var i = keep; i < entries.length; i++) {
        restCents += entries[i].value;
        restCount += counts[entries[i].key] ?? 0;
      }
      if (restCents > 0) {
        result.add(BreakdownSlice(
          id: '__other__',
          label: otherLabel,
          amountCents: restCents,
          count: restCount,
          share: restCents / grandTotal,
          isOther: true,
        ));
      }
    }
    return result;
  }

  /// Total inventory value at retail price vs buying cost.
  static InventoryValuation inventoryValue(Iterable<Product> products) {
    var count = 0;
    var units = 0;
    var retail = 0;
    var cost = 0;
    var low = 0;
    var out = 0;
    for (final p in products) {
      count++;
      units += p.stock;
      retail += p.stock * p.priceCents;
      cost += p.stock * p.costCents;
      if (p.isLow) low++;
      if (p.stock == 0) out++;
    }
    return InventoryValuation(
      productCount: count,
      totalUnits: units,
      retailValueCents: retail,
      costValueCents: cost,
      lowStockCount: low,
      outOfStockCount: out,
    );
  }

  /// Business recommendations based only on the owner's real records,
  /// most urgent first.
  static List<Tip> tips({
    required List<Txn> txns,
    required List<Product> products,
    required List<Customer> customers,
    required DateTime now,
  }) {
    final tips = <Tip>[];
    final today = summarize(txns, Period.day(now));
    final month = summarize(txns, Period.month(now));

    // Same number of days of last month, for a fair comparison.
    final prevStart = DateTime(now.year, now.month - 1);
    final prevEndDay = DateTime(now.year, now.month - 1, now.day + 1);
    final prevMonthEnd = DateTime(now.year, now.month);
    final prev = summarize(
      txns,
      Period(prevStart,
          prevEndDay.isBefore(prevMonthEnd) ? prevEndDay : prevMonthEnd),
    );

    final low = lowStock(products);
    if (low.isNotEmpty) {
      tips.add(Tip(TipKind.lowStock, names: low.map((p) => p.name).toList()));
    }

    if (month.count > 0 && month.profitCents < 0) {
      tips.add(Tip(TipKind.loss, cents: -month.profitCents));
    } else if (month.salesCents > 0 &&
        month.expenseCents * 100 >= month.salesCents * 70) {
      tips.add(Tip(TipKind.highExpenses,
          percent: month.expenseCents * 100 ~/ month.salesCents));
    }

    final owed = debtors(customers);
    if (owed.isNotEmpty) {
      tips.add(Tip(TipKind.debts,
          names: [owed.first.name], cents: totalOwed(customers)));
    }

    if (today.count == 0 && txns.isNotEmpty) {
      tips.add(const Tip(TipKind.noRecordToday));
    }

    if (prev.count > 0 && prev.profitCents > 0 && month.count > 0) {
      final change =
          ((month.profitCents - prev.profitCents) * 100) ~/ prev.profitCents;
      if (change >= 10) {
        tips.add(Tip(TipKind.profitUp, percent: change));
      } else if (change <= -10) {
        tips.add(Tip(TipKind.profitDown, percent: -change));
      }
    }

    final top = topProducts(txns, products, Period.month(now));
    if (top.isNotEmpty) {
      tips.add(Tip(TipKind.bestSeller,
          names: [top.first.product.name], cents: top.first.salesCents));
    }

    if (tips.isEmpty) tips.add(const Tip(TipKind.goodStart));
    return tips;
  }
}
