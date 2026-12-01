import 'package:angkor_business/app.dart';
import 'package:angkor_business/core/i18n/strings.dart';
import 'package:angkor_business/data/models.dart';
import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/features/analytics/analytics_charts.dart';
import 'package:angkor_business/features/more/report_screen.dart';
import 'package:angkor_business/logic/report_engine.dart';
import 'package:angkor_business/menu/menu_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 22, 15, 0);

  setUp(MenuStore.resetShared);

  group('ReportEngine calculations & exports', () {
    test('computes P&L, COGS, product rankings, currency mix, and CSV safely', () {
      const coffee = Product(
        id: 'p1',
        name: 'Iced Coffee',
        unit: 'cup',
        stock: 3,
        lowStockAt: 5,
        priceCents: 250,
        costCents: 100,
      );
      const tea = Product(
        id: 'p2',
        name: 'Green Tea',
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
          amountCents: 500,
          currency: Currency.usd,
          originalMinor: 500,
          date: DateTime(2026, 11, 22, 9, 30),
          productId: 'p1',
          quantity: 2,
          note: 'Iced Coffee × 2',
        ),
        Txn(
          id: 't2',
          type: TxnType.sale,
          amountCents: 450,
          currency: Currency.khr,
          originalMinor: 18000,
          date: DateTime(2026, 11, 22, 11, 0),
          productId: 'p2',
          quantity: 3,
          note: 'Green Tea × 3',
        ),
        Txn(
          id: 't3',
          type: TxnType.expense,
          amountCents: 200,
          currency: Currency.usd,
          originalMinor: 200,
          date: DateTime(2026, 11, 22, 12, 15),
          note: '=SUM(A1:A2), ice',
        ),
      ];
      final customers = [
        Customer(
          id: 'c1',
          name: 'Dara',
          entries: [
            DebtEntry(
              id: 'd1',
              amountCents: 1200,
              isPayment: false,
              date: DateTime(2026, 11, 21),
            ),
          ],
        ),
      ];

      final report = ReportEngine.generateFromData(
        txns: txns,
        products: const [coffee, tea],
        customers: customers,
        kind: ReportPeriodKind.today,
        anchorDay: now,
        otherLabel: 'Other',
      );

      expect(report.summary.salesCents, 950);
      expect(report.summary.expenseCents, 200);
      expect(report.netProfitCents, 750);
      expect(report.saleCount, 2);
      expect(report.expenseCount, 1);
      expect(report.avgSaleCents, 475);
      // COGS = 2 * 100 + 3 * 50 = 350 -> gross profit = 950 - 350 = 600
      expect(report.hasTrackedCostData, isTrue);
      expect(report.estimatedCogsCents, 350);
      expect(report.grossProfitCents, 600);
      expect(report.usdTxnCount, 2);
      expect(report.khrTxnCount, 1);
      expect(report.lowStock.single.id, 'p1');
      expect(report.totalOwedCents, 1200);
      // Series has 7 buckets for single-day context & salesByCategory populated.
      expect(report.series.length, 7);
      expect(report.salesByCategory.length, 2);
      expect(report.salesByCategory.first.label, 'Iced Coffee');

      // Rank by sales -> Coffee ($5.00) first; rank by qty -> Tea (3) first.
      expect(report.rankedProducts(ProductRankBy.sales).first.product.id, 'p1');
      expect(report.rankedProducts(ProductRankBy.quantity).first.product.id, 'p2');
      // Profit: Coffee = 500 - 200 = 300, Tea = 450 - 150 = 300.
      expect(report.rankedProducts(ProductRankBy.profit).first.profitCents, 300);

      // CSV sanitizes formula prefix and quotes comma safely.
      final csv = ReportEngine.buildCsv(
        report: report,
        settings: const BusinessSettings(businessName: 'Sokha Shop'),
        periodLabel: 'Today',
      );
      expect(csv, contains('Business,Sokha Shop'));
      expect(csv, contains('Sales (USD),9.50'));
      expect(csv, contains('"\'=SUM(A1:A2), ice"'));

      final text = ReportEngine.buildSummaryText(
        report: report,
        settings: const BusinessSettings(businessName: 'Sokha Shop'),
        periodLabel: 'Today',
        s: const S(false),
      );
      expect(text, contains('Report — Sokha Shop'));
      expect(text, contains('\$9.50'));
      expect(text, contains('Iced Coffee × 2'));
    });

    test('periodFor normalizes inverted custom range and generates series', () {
      final p = ReportEngine.periodFor(
        ReportPeriodKind.custom,
        now,
        customStart: DateTime(2026, 11, 20),
        customEnd: DateTime(2026, 11, 10),
      );
      expect(p.start, DateTime(2026, 11, 10));
      expect(p.end, DateTime(2026, 11, 21));
    });
  });

  group('ReportScreen UI interactions', () {
    Future<BusinessStore> pumpSample(WidgetTester tester,
        {String lang = 'en', Size size = const Size(390, 844)}) async {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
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

    testWidgets('opens Report from Home box, switches periods, ranks products, and opens CSV export',
        (tester) async {
      await pumpSample(tester);

      await tester.tap(find.byKey(const Key('feature-box-report')));
      await tester.pumpAndSettle();

      expect(find.byType(ReportScreen), findsOneWidget);
      expect(find.text('Report'), findsWidgets);
      expect(find.text('Trend analysis'), findsOneWidget);
      expect(find.byType(InteractiveSplineChart), findsOneWidget);

      // Switch across Today -> 7D -> Month.
      await tester.tap(find.byKey(const Key('report-period-last7Days')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-period-thisMonth')));
      await tester.pumpAndSettle();

      final scroll = find.descendant(
        of: find.byType(ReportScreen),
        matching: find.byType(Scrollable),
      ).first;

      // Verify Rounded Donut Breakdown chart & switch Sales mix -> Expense mix.
      await tester.scrollUntilVisible(
        find.byType(BreakdownDonutChart),
        250,
        scrollable: scroll,
      );
      expect(find.byType(BreakdownDonutChart), findsOneWidget);
      await tester.ensureVisible(find.text('Expense mix'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Expense mix'));
      await tester.pumpAndSettle();

      // Verify clean-text Profit & loss ledger.
      await tester.scrollUntilVisible(
        find.text('Profit & loss'),
        250,
        scrollable: scroll,
      );
      expect(find.text('Profit & loss'), findsOneWidget);

      // Switch Top products ranking tab.
      await tester.scrollUntilVisible(find.text('Qty'), 250, scrollable: scroll);
      await tester.ensureVisible(find.text('Qty'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Qty'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profit').last);
      await tester.pumpAndSettle();

      // Scroll to Export & Share and open Export CSV sheet.
      final csvBtn = find.byKey(const Key('report-export-csv-btn'));
      await tester.scrollUntilVisible(csvBtn, 250, scrollable: scroll);
      await tester.ensureVisible(csvBtn);
      await tester.pumpAndSettle();
      await tester.tap(csvBtn);
      await tester.pumpAndSettle();
      expect(find.text('Report CSV export'), findsOneWidget);
      expect(find.text('Copy CSV'), findsOneWidget);

      await tester.tap(find.text('Copy CSV'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Khmer Home & Report render cleanly on small phone (375x667)',
        (tester) async {
      await pumpSample(tester, lang: 'km', size: const Size(375, 667));
      expect(find.text('របាយការណ៍'), findsOneWidget);

      await tester.tap(find.byKey(const Key('feature-box-report')));
      await tester.pumpAndSettle();
      expect(find.byType(ReportScreen), findsOneWidget);

      final scroll = find.descendant(
        of: find.byType(ReportScreen),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(
        find.byKey(const Key('report-share-telegram-btn')),
        250,
        scrollable: scroll,
      );
      expect(find.text('ចែករំលែកទៅ Telegram'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
