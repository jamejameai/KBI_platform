import 'dart:math' as math;

import '../core/business_types.dart';
import '../core/constants/developer_profile.dart';
import '../core/money.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../menu/menu_models.dart';
import '../menu/menu_store.dart';
import '../menu/menu_sync.dart';
import 'insights.dart';

/// Builds a compact, pre-analyzed business intelligence snapshot of everything
/// in the owner's account and shop data so Angkor Intelligence solves real
/// problems with exact arithmetic and zero invented numbers.
class ShopContextBuilder {
  ShopContextBuilder._();

  static String build({
    required BusinessStore store,
    MenuStore? menuStore,
    MenuSync? menuSync,
    DateTime? now,
  }) {
    final current = now ?? store.now();
    final settings = store.settings;
    final rate = settings.khrPerUsd;
    final km = settings.isKhmer;
    final b = StringBuffer();

    String fmtDay(DateTime d) {
      String p2(int v) => v.toString().padLeft(2, '0');
      return '${d.year}-${p2(d.month)}-${p2(d.day)}';
    }

    String fmtTime(DateTime d) {
      String p2(int v) => v.toString().padLeft(2, '0');
      return '${p2(d.month)}-${p2(d.day)} ${p2(d.hour)}:${p2(d.minute)}';
    }

    b.writeln(
      'NOW: ${fmtTime(current)} (${current.year}) | RATE: \$1=${Money.khr(rate)}',
    );

    // 1. Account & Shop Info
    b.writeln('SHOP:');
    b.writeln(
      'name=${_orNone(settings.businessName)} | owner=${_orNone(settings.ownerName)} | type=${_orNone(BusinessType.display(settings.businessType, isKm: km))} | lang=${km ? 'km' : 'en'} | plan=${settings.plan.name}',
    );
    if (settings.shopPhone.isNotEmpty ||
        settings.shopAddress.isNotEmpty ||
        settings.shopHours.isNotEmpty) {
      b.writeln(
        'phone=${_orNone(settings.shopPhone)} | addr=${_orNone(settings.shopAddress)} | hours=${_orNone(settings.shopHours)}',
      );
    }
    if (menuSync != null && (menuSync.email != null || menuSync.shop != null)) {
      b.writeln(
        'cloudEmail=${_orNone(menuSync.email ?? '')} | onlineShop=${menuSync.shop?.publicId ?? '-'} | onlineOpen=${menuSync.shop?.orderingOpen ?? false}',
      );
    }
    if (settings.ownerNotes.trim().isNotEmpty) {
      b.writeln('OWNER_NOTES: ${settings.ownerNotes.trim()}');
    }
    b.writeln(
      'DEVELOPER_PROFILE: ${DeveloperProfile.displayName} | ${DeveloperProfile.role} | Creator & Lead Engineer',
    );

    // 2. Financial Performance + Deterministic Analytics
    final txns = store.txns;
    final yesterday = DateTime(current.year, current.month, current.day - 1);
    final todaySum = Insights.summarize(txns, Period.day(current));
    final yestSum = Insights.summarize(txns, Period.day(yesterday));
    final weekSum = Insights.summarize(txns, Period.week(current));
    final monthPeriod = Period.month(current);
    final monthSum = Insights.summarize(txns, monthPeriod);
    final prevMonthSum = Insights.summarize(txns, Period.previousMonth(current));

    final last7 = Insights.lastDays(txns, current);
    final active7Days = last7.where((d) => !d.summary.isEmpty).length;
    final div7 = math.max(1, active7Days);
    final sum7Sales = last7.fold(0, (a, d) => a + d.summary.salesCents);
    final sum7Exp = last7.fold(0, (a, d) => a + d.summary.expenseCents);
    final avg7Sales = sum7Sales ~/ div7;
    final avg7Profit = (sum7Sales - sum7Exp) ~/ div7;

    // Same-day-of-month comparison vs previous month.
    final prevStart = DateTime(current.year, current.month - 1);
    final prevEndDay = DateTime(current.year, current.month - 1, current.day + 1);
    final prevMonthEnd = DateTime(current.year, current.month);
    final prevPace = Insights.summarize(
      txns,
      Period(
        prevStart,
        prevEndDay.isBefore(prevMonthEnd) ? prevEndDay : prevMonthEnd,
      ),
    );
    final paceText = prevPace.profitCents > 0 && monthSum.count > 0
        ? ' | MoPaceVsPrev=${((monthSum.profitCents - prevPace.profitCents) * 100) ~/ prevPace.profitCents}%'
        : '';
    final expRatioText = monthSum.salesCents > 0
        ? ' | ExpRatio=${(monthSum.expenseCents * 100) ~/ monthSum.salesCents}%'
        : '';

    String sumLine(String label, Summary s) =>
        '$label: S=${Money.usd(s.salesCents)} E=${Money.usd(s.expenseCents)} P=${Money.usd(s.profitCents)} (${s.count})';

    b.writeln('FINANCE (records=${txns.length}$expRatioText$paceText):');
    b.writeln(sumLine('Today', todaySum));
    b.writeln(sumLine('Yesterday', yestSum));
    b.writeln(sumLine('Week', weekSum));
    b.writeln(sumLine('Month', monthSum));
    b.writeln(sumLine('PrevMonth', prevMonthSum));
    b.writeln(
      '7dAvg($active7Days d): S=${Money.usd(avg7Sales)}/d P=${Money.usd(avg7Profit)}/d',
    );

    // Top expense drivers this month.
    final expenseByNote = <String, int>{};
    for (final t in txns) {
      if (t.isSale || !monthPeriod.contains(t.date)) continue;
      final label = t.note.trim().isEmpty ? '(unlabeled)' : t.note.trim();
      expenseByNote[label] = (expenseByNote[label] ?? 0) + t.amountCents;
    }
    if (expenseByNote.isNotEmpty) {
      final topExp = expenseByNote.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      b.writeln(
        'TOP_EXP_MO: ${topExp.take(4).map((e) => '${e.key}=${Money.usd(e.value)}').join(' | ')}',
      );
    }

    // 3. Stock, Margins, Velocity & Reorder Calculations
    final products = store.products;
    final lowProducts = Insights.lowStock(products);
    final monthRanks = {
      for (final r in Insights.topProducts(txns, products, monthPeriod))
        r.product.id: r,
    };
    var stockCostTotal = 0;
    var stockRetailTotal = 0;
    Product? bestMarginProd;
    var bestMarginPct = -1;
    Product? thinMarginProd;
    var thinMarginPct = 999;

    for (final p in products) {
      stockCostTotal += p.stock * p.costCents;
      stockRetailTotal += p.stock * p.priceCents;
      if (p.priceCents > 0) {
        final pct = ((p.priceCents - p.costCents) * 100) ~/ p.priceCents;
        if (pct > bestMarginPct) {
          bestMarginPct = pct;
          bestMarginProd = p;
        }
        if (pct < thinMarginPct) {
          thinMarginPct = pct;
          thinMarginProd = p;
        }
      }
    }
    final marginSummary = bestMarginProd == null
        ? ''
        : ' | bestMargin=${bestMarginProd.name}($bestMarginPct%) lowMargin=${thinMarginProd!.name}($thinMarginPct%)';
    b.writeln(
      'STOCK (${products.length} items, low=${lowProducts.length}, costVal=${Money.usd(stockCostTotal)}, retailVal=${Money.usd(stockRetailTotal)}, potProfit=${Money.usd(stockRetailTotal - stockCostTotal)}$marginSummary):',
    );

    if (products.isEmpty) {
      b.writeln('(none)');
    } else {
      final elapsedMonthDays = math.max(1, current.day);
      for (final p in products.take(100)) {
        final sup = store.supplierById(p.supplierId);
        final margin = p.priceCents - p.costCents;
        final pct = p.priceCents > 0 ? ((margin * 100) ~/ p.priceCents) : 0;
        final sold = monthRanks[p.id];
        final lowTag = p.isLow ? ' LOW(<=${p.lowStockAt})' : '';
        final daysLeftTag = sold != null && sold.quantity > 0
            ? ' ~${((p.stock * elapsedMonthDays) / sold.quantity).round()}dLeft'
            : '';
        final soldTag =
            sold == null ? '' : ' soldMo=${sold.quantity}$daysLeftTag';

        var reorderTag = '';
        if (p.isLow) {
          final targetQty = math.max(p.lowStockAt * 2 - p.stock, 5);
          final estCost = targetQty * p.costCents;
          final supContact = sup == null
              ? ''
              : ' call ${sup.name}${sup.phone.isEmpty ? '' : ' ${sup.phone}'}';
          reorderTag =
              ' | REORDER+$targetQty(est ${Money.usd(estCost)}$supContact)';
        }
        final supTag = sup == null || p.isLow ? '' : ' sup=${sup.name}';
        b.writeln(
          '- ${p.name}: ${p.stock} ${p.unit}$lowTag | sell=${Money.usd(p.priceCents)} cost=${Money.usd(p.costCents)} margin=${Money.usd(margin)}($pct%)$soldTag$supTag$reorderTag',
        );
      }
    }

    // 4. Suppliers
    if (store.suppliers.isNotEmpty) {
      b.writeln(
        'SUPPLIERS: ${store.suppliers.map((s) => '${s.name}(${_orNone(s.phone)}; ${_orNone(s.supplies)})').join(' | ')}',
      );
    }

    // 5. Customer Debts, Aging & Notes
    final customers = List<Customer>.of(store.customers)
      ..sort((a, b) => b.balanceCents.compareTo(a.balanceCents));
    final totalOwed = Insights.totalOwed(customers);
    b.writeln(
      'DEBTS (${customers.length} customers, totalOwed=${Money.usd(totalOwed)}):',
    );
    for (final c in customers.take(40)) {
      final last = c.lastActivity;
      final ageTag = last == null
          ? ''
          : ' last=${math.max(0, current.difference(last).inDays)}dAgo';
      final recentEntries = c.entries.length > 4
          ? c.entries.sublist(c.entries.length - 4)
          : c.entries;
      final hist = recentEntries
          .map((e) =>
              '${fmtDay(e.date)} ${e.isPayment ? 'PAID' : 'CREDIT'} ${Money.usd(e.amountCents)}${e.note.trim().isEmpty ? '' : ' "${e.note.trim()}"'}')
          .join('; ');
      b.writeln(
        '- ${c.name} (${_orNone(c.phone)}): bal=${Money.usd(c.balanceCents)}$ageTag${hist.isEmpty ? '' : ' [$hist]'}',
      );
    }

    // 6. High-Signal Transactions & Notes
    if (txns.isNotEmpty) {
      final selected = <Txn>[];
      final seenIds = <String>{};
      final seenNotes = <String>{};

      void addTxn(Txn t) {
        if (seenIds.add(t.id)) selected.add(t);
      }

      for (final t in txns.take(6)) {
        addTxn(t);
        if (t.note.trim().isNotEmpty) seenNotes.add(t.note.trim());
      }
      for (final t in txns.skip(6)) {
        final n = t.note.trim();
        if (n.isEmpty || seenNotes.contains(n)) continue;
        seenNotes.add(n);
        addTxn(t);
        if (selected.length >= 14) break;
      }

      b.writeln('TXNS (latest + unique notes):');
      for (final t in selected) {
        final orig = t.currency == Currency.khr
            ? '(${Money.khr(t.originalMinor)})'
            : '';
        final note = t.note.trim().isEmpty ? '' : ' "${t.note.trim()}"';
        final receipt = t.receiptFile != null ? ' [receipt]' : '';
        b.writeln(
          '- ${fmtTime(t.date)} ${t.isSale ? '+' : '-'}${Money.usd(t.amountCents)}$orig$note$receipt',
        );
      }
    }

    // 7. Digital Menu, Tables & Orders
    if (menuStore != null &&
        (menuStore.categories.isNotEmpty ||
            menuStore.items.isNotEmpty ||
            menuStore.tables.isNotEmpty ||
            menuStore.orders.isNotEmpty)) {
      b.writeln(
        'MENU (open=${menuStore.settings.orderingOpen}, cats=${menuStore.categories.length}, items=${menuStore.items.length}, tables=${menuStore.tables.length}, openOrders=${menuStore.openOrders.length}):',
      );
      for (final cat in menuStore.categories) {
        for (final item in menuStore.itemsIn(cat.id).take(60)) {
          final desc = _localPair(item.description);
          final flags = [
            if (!item.available) 'SOLD_OUT',
            if (!item.published) 'HIDDEN',
          ].join(',');
          b.writeln(
            '- [${_localPair(cat.name)}] ${_localPair(item.name)}: ${Money.usd(item.priceCents)}${flags.isEmpty ? '' : ' [$flags]'}${desc.isEmpty ? '' : ' "$desc"'}',
          );
        }
      }
      if (menuStore.tables.isNotEmpty) {
        b.writeln(
          'TABLES: ${menuStore.tables.map((t) => '${t.name}${t.active ? '' : '(off)'}').join(', ')}',
        );
      }
      if (menuStore.orders.isNotEmpty) {
        b.writeln('RECENT_ORDERS:');
        for (final o in menuStore.orders.take(10)) {
          final lines = o.lines
              .map((l) =>
                  '${_localPair(l.name)}x${l.quantity}${l.note.trim().isEmpty ? '' : '(${l.note.trim()})'}')
              .join(', ');
          final oNote = o.note.trim().isEmpty ? '' : ' note="${o.note.trim()}"';
          b.writeln(
            '- ${o.ticket} ${o.status.name} ${Money.usd(o.totalCents)} ${o.paymentStatus.name}$oNote [$lines]',
          );
        }
      }
    }

    return b.toString().trimRight();
  }

  static String _orNone(String v) => v.trim().isEmpty ? '-' : v.trim();

  static String _localPair(LocalText t) {
    final km = t.km.trim();
    final en = t.en.trim();
    if (km.isNotEmpty && en.isNotEmpty && km != en) return '$km/$en';
    return km.isNotEmpty ? km : en;
  }
}
