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
