import 'package:angkor_business/app.dart';
import 'package:angkor_business/data/models.dart';
import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/features/analytics/analytics_charts.dart';
import 'package:angkor_business/features/analytics/analytics_screen.dart';
import 'package:angkor_business/logic/insights.dart';
import 'package:angkor_business/menu/menu_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 22, 15, 0);

  setUp(MenuStore.resetShared);

  group('Insights real-data analytics engine', () {
    test('metricsForRange computes exact sales, expenses, profit, margin & deltas',
        () {
      final txns = [
        // Current 7D window (Nov 16..Nov 22): sales $300, expense $90 -> profit $210 (70% margin)
        Txn(
          id: 't1',
          type: TxnType.sale,
          amountCents: 20000,
          currency: Currency.usd,
          originalMinor: 20000,
          date: DateTime(2026, 11, 22, 10),
        ),
        Txn(
          id: 't2',
          type: TxnType.sale,
          amountCents: 10000,
          currency: Currency.usd,
          originalMinor: 10000,
          date: DateTime(2026, 11, 18, 11),
        ),
        Txn(
          id: 't3',
          type: TxnType.expense,
          amountCents: 9000,
          currency: Currency.usd,
          originalMinor: 9000,
          date: DateTime(2026, 11, 19, 9),
          note: 'Restock',
        ),
        // Prior 7D window (Nov 9..Nov 15): sales $150, expense $50 -> profit $100
        Txn(
          id: 't4',
          type: TxnType.sale,
          amountCents: 15000,
          currency: Currency.usd,
          originalMinor: 15000,
          date: DateTime(2026, 11, 12, 10),
        ),
        Txn(
          id: 't5',
          type: TxnType.expense,
          amountCents: 5000,
          currency: Currency.usd,
          originalMinor: 5000,
          date: DateTime(2026, 11, 10, 9),
          note: 'Rent',
        ),
      ];

      final m = Insights.metricsForRange(txns, AnalyticsRange.week7d, now);
      expect(m.current.salesCents, 30000);
      expect(m.current.expenseCents, 9000);
      expect(m.current.profitCents, 21000);
      expect(m.saleCount, 2);
      expect(m.expenseCount, 1);
      expect(m.avgSaleCents, 15000);
      expect(m.profitMarginPct, closeTo(70.0, 0.01));
      expect(m.expenseRatioPct, closeTo(30.0, 0.01));
      expect(m.salesDeltaPct, closeTo(100.0, 0.01));
      expect(m.profitDeltaPct, closeTo(110.0, 0.01));
    });

    test('series generates expected buckets for every AnalyticsRange', () {
      final store = BusinessStore(MemoryStorage(), clock: () => now)
        ..loadSampleData();
      expect(Insights.series(store.txns, AnalyticsRange.week7d, now).length, 7);
      expect(
          Insights.series(store.txns, AnalyticsRange.month1m, now).length, 15);
      expect(
          Insights.series(store.txns, AnalyticsRange.quarter3m, now).length, 13);
      expect(
          Insights.series(store.txns, AnalyticsRange.year1y, now).length, 12);
      expect(Insights.series(store.txns, AnalyticsRange.all, now), isNotEmpty);
    });

    test('salesBreakdown, expenseBreakdown, and inventoryValue match real data',
        () {
      const p1 = Product(
        id: 'p1',
        name: 'Coffee',
        unit: 'cup',
        stock: 10,
        lowStockAt: 15,
        priceCents: 200,
        costCents: 80,
      );
      const p2 = Product(
        id: 'p2',
        name: 'Tea',
        unit: 'cup',
        stock: 20,
        lowStockAt: 5,
        priceCents: 150,
        costCents: 50,
      );
      final txns = [
        Txn(
          id: 't1',
          type: TxnType.sale,
          amountCents: 600,
          currency: Currency.usd,
          originalMinor: 600,
          date: now,
          productId: 'p1',
          quantity: 3,
        ),
        Txn(
          id: 't2',
          type: TxnType.sale,
          amountCents: 400,
          currency: Currency.usd,
          originalMinor: 400,
          date: now,
          note: 'Walk-in',
        ),
        Txn(
          id: 't3',
          type: TxnType.expense,
          amountCents: 300,
          currency: Currency.usd,
          originalMinor: 300,
          date: now,
          note: 'Electricity',
        ),
      ];
      final period = Period.month(now);
      final salesSlices = Insights.salesBreakdown(
        txns,
        const [p1, p2],
        period,
        directSalesLabel: 'Direct',
        otherLabel: 'Other',
      );
      expect(salesSlices.length, 2);
      expect(salesSlices.first.label, 'Coffee');
      expect(salesSlices.first.share, closeTo(0.6, 0.001));
      expect(salesSlices.last.label, 'Direct');

      final expSlices =
          Insights.expenseBreakdown(txns, period, otherLabel: 'Other');
      expect(expSlices.single.label, 'Electricity');
      expect(expSlices.single.amountCents, 300);

      final inv = Insights.inventoryValue(const [p1, p2]);
      expect(inv.totalUnits, 30);
      expect(inv.retailValueCents, 10 * 200 + 20 * 150);
      expect(inv.costValueCents, 10 * 80 + 20 * 50);
      expect(inv.potentialProfitCents, 3200);
      expect(inv.lowStockCount, 1);
    });
  });

  group('Redesigned Home & Analytics Dashboard widgets', () {
    Future<BusinessStore> pumpSample(WidgetTester tester,
        {String lang = 'en'}) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final store =
          await BusinessStore.load(MemoryStorage(), clock: () => now);
      store.updateSettings(languageCode: lang);
      store.loadSampleData();
      await tester
          .pumpWidget(AngkorBusinessApp(store: store, showSplash: false));
      await tester.pumpAndSettle();
      return store;
    }

    testWidgets(
        'Analytics tab renders interactive spline, donut, gauge, ranges & leaderboards',
        (tester) async {
      await pumpSample(tester);

      // Tap Analytics action on Home (or Options Launcher).
      await tester.tap(find.text('Analytics').first);
      await tester.pumpAndSettle();

      expect(find.byType(AnalyticsScreen), findsOneWidget);
      expect(find.text('Data Analytics'), findsOneWidget);
      expect(find.byType(InteractiveSplineChart), findsWidgets);

      // Switch timeframe pills cleanly.
      for (final label in ['7D', '3M', '1Y', 'ALL', '1M']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      // Scroll through Cashflow gauge, Donut chart, Top sellers, and Needs attention.
      final scroll = find.descendant(
        of: find.byType(AnalyticsScreen),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(find.byType(ProfitArcGauge), 300,
          scrollable: scroll);
      expect(find.byType(ProfitArcGauge), findsOneWidget);

      await tester.scrollUntilVisible(find.byType(BreakdownDonutChart), 300,
          scrollable: scroll);
      expect(find.byType(BreakdownDonutChart), findsOneWidget);

      // Switch Donut from Sales distribution to Expense distribution.
      await tester.tap(find.text('Expense distribution'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Top sellers'), 300,
          scrollable: scroll);
      expect(find.text('Top sellers'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Needs attention'), 300,
          scrollable: scroll);
      expect(find.text('Needs attention'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Home hero toggles Today/This month and Record sheet quick presets fill amount',
        (tester) async {
      await pumpSample(tester);

      expect(find.text('Kampuchea Business Intelligence'), findsOneWidget);
      expect(find.text("Today's profit"), findsOneWidget);

      // Toggle hero period pill to This month.
      await tester.tap(find.text('This month').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('This month · '), findsOneWidget);

      // Center "+" opens Record sheet; switch to Expense and tap $25 quick preset.
      await tester.tap(find.byKey(const Key('nav-record-btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Expense'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('\$25'));
      await tester.pumpAndSettle();
      expect(find.text('25'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Khmer Home & Analytics render cleanly without overflow',
        (tester) async {
      await pumpSample(tester, lang: 'km');
      expect(find.text('ចំណេញថ្ងៃនេះ'), findsOneWidget);

      await tester.ensureVisible(find.text('វិភាគ').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('វិភាគ').first);
      await tester.pumpAndSettle();
      expect(find.text('ការវិភាគទិន្នន័យ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
