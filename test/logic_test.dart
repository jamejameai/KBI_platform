import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:angkor_business/core/services/ai_image_service.dart';
import 'package:angkor_business/data/models.dart';
import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/logic/assistant.dart';
import 'package:angkor_business/logic/insights.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 11, 17, 15, 0);

Future<BusinessStore> newStore([MemoryStorage? storage]) =>
    BusinessStore.load(storage ?? MemoryStorage(), clock: () => now);

AssistantReply ask(BusinessStore s, String q) => Assistant.answer(
      q,
      txns: s.txns,
      products: s.products,
      customers: s.customers,
      suppliers: s.suppliers,
      now: now,
    );

void main() {
  group('BusinessStore', () {
    test('records, converts riel, and saves to storage', () async {
      final storage = MemoryStorage();
      final s = await newStore(storage);
      s.addTxn(type: TxnType.sale, originalMinor: 25000, currency: Currency.usd);
      s.addTxn(type: TxnType.sale, originalMinor: 40000, currency: Currency.khr);
      expect(s.txns.length, 2);
      expect(s.txns.where((t) => t.currency == Currency.khr).single.amountCents,
          1000); // 40,000៛ at 4,000 = $10
      await s.flush();
      final reloaded = await newStore(storage);
      expect(reloaded.txns.length, 2);
      expect(Insights.summarize(reloaded.txns, Period.day(now)).salesCents,
          26000);
    });

    test('rejects zero / negative amounts', () async {
      final s = await newStore();
      expect(
          () => s.addTxn(
              type: TxnType.sale, originalMinor: 0, currency: Currency.usd),
          throwsArgumentError);

      final p = s.saveProduct(
          name: 'Water',
          unit: 'bottle',
          stock: 5,
          lowStockAt: 1,
          priceCents: 50,
          costCents: 30);
      expect(() => s.sellProduct(p.id, 1, totalCents: 0), throwsArgumentError);
      expect(() => s.sellProduct(p.id, 1, totalCents: -10), throwsArgumentError);
      expect(s.productById(p.id)!.stock, 5);

      final freeProduct = s.saveProduct(
          name: 'Free Sample',
          unit: 'item',
          stock: 5,
          lowStockAt: 1,
          priceCents: 0,
          costCents: 0);
      expect(
          () => s.sellCart([SaleCartLine(productId: freeProduct.id, quantity: 1)]),
          throwsArgumentError);
      expect(s.productById(freeProduct.id)!.stock, 5);
    });

    test('selling lowers stock; deleting the sale restores it', () async {
      final s = await newStore();
      final p = s.saveProduct(
          name: 'Water',
          unit: 'bottle',
          stock: 10,
          lowStockAt: 3,
          priceCents: 50,
          costCents: 30);
      final sale = s.sellProduct(p.id, 4);
      expect(s.productById(p.id)!.stock, 6);
      expect(sale.amountCents, 200);
      expect(() => s.sellProduct(p.id, 7), throwsStateError);
      s.deleteTxn(sale.id);
      expect(s.productById(p.id)!.stock, 10);
      expect(s.txns, isEmpty);
    });

    test('restock with cost records an expense', () async {
      final s = await newStore();
      final p = s.saveProduct(
          name: 'Rice',
          unit: 'kg',
          stock: 2,
          lowStockAt: 5,
          priceCents: 120,
          costCents: 95);
      s.restockProduct(p.id, 20, totalCostCents: 1900);
      expect(s.productById(p.id)!.stock, 22);
      expect(s.txns.single.type, TxnType.expense);
      expect(s.txns.single.amountCents, 1900);
    });

    test('debts: payment cannot exceed balance; payment can be a sale',
        () async {
      final s = await newStore();
      final c = s.addCustomer(name: 'Sophea', initialDebtCents: 1250);
      expect(s.customerById(c.id)!.balanceCents, 1250);
      expect(
          () => s.addDebtEntry(c.id, amountCents: 2000, isPayment: true),
          throwsStateError);
      s.addDebtEntry(c.id,
          amountCents: 1000, isPayment: true, recordAsSale: true);
      expect(s.customerById(c.id)!.balanceCents, 250);
      expect(s.txns.single.amountCents, 1000);
      expect(s.txns.single.isSale, isTrue);
    });

    test('corrupt saved data is backed up, not crashed on', () async {
      final storage = MemoryStorage('{not json');
      final s = await newStore(storage);
      expect(s.isEmpty, isTrue);
      expect(storage.corrupt, '{not json');
    });

    test('sample data loads and is self-consistent', () async {
      final s = await newStore();
      s.loadSampleData();
      expect(s.settings.onboarded, isTrue);
      expect(s.products, isNotEmpty);
      expect(s.txns.every((t) => t.amountCents > 0), isTrue);
      expect(s.txns.every((t) => !t.date.isAfter(now)), isTrue);
      final month = Insights.summarize(s.txns, Period.month(now));
      expect(month.salesCents, greaterThan(month.expenseCents));
      // The demo opens on a profitable day, not a loss.
      expect(Insights.summarize(s.txns, Period.day(now)).profitCents,
          greaterThan(0));
      // Round-trips through JSON.
      await s.flush();
    });

    test('reset clears everything but keeps language', () async {
      final s = await newStore();
      s.completeOnboarding(businessName: 'Shop', languageCode: 'en');
      s.loadSampleData();
      s.resetAll();
      expect(s.isEmpty, isTrue);
      expect(s.settings.onboarded, isFalse);
      expect(s.settings.languageCode, 'en');
    });
  });

  group('Insights', () {
    test('periods and profit', () async {
      final s = await newStore();
      s.addTxn(
          type: TxnType.sale,
          originalMinor: 25000,
          currency: Currency.usd,
          date: now);
      s.addTxn(
          type: TxnType.expense,
          originalMinor: 8000,
          currency: Currency.usd,
          date: now);
      s.addTxn(
          type: TxnType.sale,
          originalMinor: 10000,
          currency: Currency.usd,
          date: DateTime(2026, 10, 31, 23, 59)); // last month
      final today = Insights.summarize(s.txns, Period.day(now));
      expect(today.profitCents, 17000);
      final month = Insights.summarize(s.txns, Period.month(now));
      expect(month.salesCents, 25000);
      expect(Insights.summarize(s.txns, Period.previousMonth(now)).salesCents,
          10000);
      final days = Insights.lastDays(s.txns, now);
      expect(days.length, 7);
      expect(days.last.summary.salesCents, 25000);
    });

    test('week starts on Monday', () {
      final w = Period.week(now); // Tue 17 Nov 2026
      expect(w.start, DateTime(2026, 11, 16));
      expect(w.end, DateTime(2026, 11, 23));
    });

    test('tips flag low stock, debts and missing records', () async {
      final s = await newStore();
      s.saveProduct(
          name: 'Oil',
          unit: 'bottle',
          stock: 2,
          lowStockAt: 5,
          priceCents: 250,
          costCents: 200);
      s.addCustomer(name: 'Vanna', initialDebtCents: 500);
      s.addTxn(
          type: TxnType.sale,
          originalMinor: 1000,
          currency: Currency.usd,
          date: DateTime(2026, 11, 10));
      final kinds = Insights.tips(
              txns: s.txns,
              products: s.products,
              customers: s.customers,
              now: now)
          .map((t) => t.kind)
          .toList();
      expect(kinds, containsAll([
        TipKind.lowStock,
        TipKind.debts,
        TipKind.noRecordToday,
      ]));
    });
  });

  group('Assistant', () {
    late BusinessStore s;
    setUp(() async {
      s = await newStore();
      s.addTxn(
          type: TxnType.sale,
          originalMinor: 25000,
          currency: Currency.usd,
          date: now);
      s.addTxn(
          type: TxnType.expense,
          originalMinor: 8000,
          currency: Currency.usd,
          date: now);
    });

    test('Khmer profit question answers from real records, in Khmer', () {
      final r = ask(s, 'ខែនេះខ្ញុំចំណេញប៉ុន្មាន?');
      expect(r.text, contains('\$170.00'));
      expect(r.text, contains('ចំណេញ'));
      expect(r.entries, isEmpty);
    });

    test('English sales today', () {
      final r = ask(s, 'How much did I sell today?');
      expect(r.text, contains('\$250.00'));
    });

    test('loss is reported as a loss', () async {
      s.addTxn(
          type: TxnType.expense,
          originalMinor: 30000,
          currency: Currency.usd,
          date: now);
      expect(ask(s, 'profit today?').text, contains('loss of \$130.00'));
    });

    test('a statement becomes a record suggestion', () {
      final r = ask(s, 'ថ្ងៃនេះលក់បាន 250 ដុល្លារ ចំណាយ 80 ដុល្លារ');
      expect(r.entries.length, 2);
    });

    test('"ណាស់" (very) does not turn a statement into a question', () {
      final r = ask(s, 'លក់បានច្រើនណាស់ 300 ដុល្លារ');
      expect(r.entries.length, 1);
    });

    test('debts and empty answers', () {
      expect(ask(s, 'Who owes me money?').text, contains('Nobody'));
      s.addCustomer(name: 'Sophea', initialDebtCents: 1250);
      expect(ask(s, 'អ្នកណាជំពាក់ខ្ញុំ?').text, contains('Sophea'));
      expect(ask(s, 'profit last month?').text, contains('No records'));
    });

    test('unknown question gets help, never a made-up number', () {
      final r = ask(s, 'What is the weather?');
      expect(r.text, contains('I can answer'));
    });
  });

  test('saved JSON has the documented shape', () async {
    final storage = MemoryStorage();
    final s = await newStore(storage);
    s.addTxn(type: TxnType.sale, originalMinor: 100, currency: Currency.usd);
    await s.flush();
    final j = jsonDecode(storage.data!) as Map<String, dynamic>;
    expect(j.keys,
        containsAll(['version', 'settings', 'txns', 'products', 'customers', 'suppliers']));
  });

  group('Stock-connected cart & Plan gating', () {
    test('sellCart deducts multiple products, auto-calculates total, and delete restores all',
        () async {
      final storage = MemoryStorage();
      final s = await newStore(storage);
      final water = s.saveProduct(
        name: 'Water',
        unit: 'bottle',
        stock: 10,
        lowStockAt: 2,
        priceCents: 50,
        costCents: 30,
        photoFile: 'water.png',
      );
      final rice = s.saveProduct(
        name: 'Rice',
        unit: 'kg',
        stock: 5,
        lowStockAt: 2,
        priceCents: 120,
        costCents: 90,
      );

      final txn = s.sellCart([
        SaleCartLine(productId: water.id, quantity: 3),
        SaleCartLine(productId: rice.id, quantity: 2),
      ], note: 'Table 1');

      expect(txn.amountCents, 3 * 50 + 2 * 120);
      expect(txn.items.length, 2);
      expect(txn.note, 'Water × 3, Rice × 2 · Table 1');
      expect(s.productById(water.id)!.stock, 7);
      expect(s.productById(water.id)!.photoFile, 'water.png');
      expect(s.productById(rice.id)!.stock, 3);

      // Insights.topProducts aggregates multi-item TxnItem lines accurately.
      final top = Insights.topProducts(s.txns, s.products, Period.day(now));
      expect(top.length, 2);
      expect(top.first.product.id, water.id);
      expect(top.first.quantity, 3);
      expect(top.last.product.id, rice.id);
      expect(top.last.quantity, 2);

      // Persists and reloads cleanly.
      await s.flush();
      final reloaded = await newStore(storage);
      expect(reloaded.txns.single.items.length, 2);
      expect(reloaded.productById(water.id)!.photoFile, 'water.png');

      // Deleting the sale reverses stock for every item in the cart.
      reloaded.deleteTxn(txn.id);
      expect(reloaded.productById(water.id)!.stock, 10);
      expect(reloaded.productById(rice.id)!.stock, 5);
    });

    test('sellCart validates stock atomically before deducting', () async {
      final s = await newStore();
      final water = s.saveProduct(
        name: 'Water',
        unit: 'bottle',
        stock: 5,
        lowStockAt: 2,
        priceCents: 50,
        costCents: 30,
      );
      final oil = s.saveProduct(
        name: 'Oil',
        unit: 'bottle',
        stock: 1,
        lowStockAt: 2,
        priceCents: 250,
        costCents: 200,
      );

      expect(
        () => s.sellCart([
          SaleCartLine(productId: water.id, quantity: 2),
          SaleCartLine(productId: oil.id, quantity: 3),
        ]),
        throwsStateError,
      );
      // Water stock must remain untouched when Oil fails validation.
      expect(s.productById(water.id)!.stock, 5);
      expect(s.productById(oil.id)!.stock, 1);
      expect(s.txns, isEmpty);
    });

    test('SubscriptionPlan persists and controls AI Image Studio access',
        () async {
      final storage = MemoryStorage();
      final s = await newStore(storage);
      expect(s.settings.plan, SubscriptionPlan.basic);
      expect(s.settings.plan.hasAiImageStudio, isFalse);

      s.updateSettings(plan: SubscriptionPlan.aiAssistant);
      expect(s.settings.plan.hasAiImageStudio, isTrue);
      await s.flush();

      final reloaded = await newStore(storage);
      expect(reloaded.settings.plan, SubscriptionPlan.aiAssistant);
      expect(reloaded.settings.plan.hasAiImageStudio, isTrue);
    });

    test('Shop branding & extended onboarding fields persist in JSON',
        () async {
      final storage = MemoryStorage();
      final s = await newStore(storage);
      s.completeOnboarding(
        businessName: 'JJ Shop',
        languageCode: 'en',
        ownerName: 'Dara',
        businessType: 'Grocery',
        shopPhone: '012345678',
        shopAddress: 'Phnom Penh',
        shopHours: '07:00 - 21:00',
        shopLogoFile: 'shop_logo_1.png',
        shopBannerFile: 'shop_banner_1.png',
      );
      await s.flush();

      final reloaded = await newStore(storage);
      expect(reloaded.settings.businessName, 'JJ Shop');
      expect(reloaded.settings.ownerName, 'Dara');
      expect(reloaded.settings.businessType, 'Grocery');
      expect(reloaded.settings.shopPhone, '012345678');
      expect(reloaded.settings.shopAddress, 'Phnom Penh');
      expect(reloaded.settings.shopHours, '07:00 - 21:00');
      expect(reloaded.settings.shopLogoFile, 'shop_logo_1.png');
      expect(reloaded.settings.shopBannerFile, 'shop_banner_1.png');
    });

    testWidgets(
        'AiImageService local studio removes background to crisp pure white',
        (tester) async {
      late Uint8List cleanedBytes;
      await tester.runAsync(() async {
        // Generate a synthetic 120x120 photo: grey background + vibrant green center product.
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          const Rect.fromLTWH(0, 0, 120, 120),
          Paint()..color = const Color(0xFFB5B8B4),
        );
        canvas.drawRect(
          const Rect.fromLTWH(35, 25, 50, 70),
          Paint()..color = const Color(0xFF2E7D32),
        );
        final pic = recorder.endRecording();
        final img = await pic.toImage(120, 120);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        pic.dispose();
        img.dispose();

        final result = await AiImageService.cleanProductPhoto(
          png!.buffer.asUint8List(),
        );
        expect(result.backend, AiImageBackend.localStudio);
        expect(result.usedRemoteAi, isFalse);
        cleanedBytes = result.pngBytes;

        // Decode output and verify square pure-white (#FFFFFF) corner background.
        final outCodec = await ui.instantiateImageCodec(cleanedBytes);
        final outFrame = await outCodec.getNextFrame();
        final outImg = outFrame.image;
        expect(outImg.width, outImg.height);
        expect(outImg.width, greaterThanOrEqualTo(600));
        final rgba = await outImg.toByteData(format: ui.ImageByteFormat.rawRgba);
        final bytes = rgba!.buffer.asUint8List();
        // Top-left corner pixel must be pure white (#FFFFFF).
        expect(bytes[0], 255);
        expect(bytes[1], 255);
        expect(bytes[2], 255);
        expect(bytes[3], 255);
        outCodec.dispose();
        outImg.dispose();
      });
    });

    testWidgets(
        'AiImageService prefers Python AI Studio backend when reachable',
        (tester) async {
      await tester.runAsync(() async {
        final fakeOut = Uint8List.fromList([137, 80, 78, 71, 1, 2, 3, 4]);
        addTearDown(() {
          AiImageService.testPythonStudioUrl = null;
          AiImageService.testPythonStudioTransport = null;
        });

        Uri? capturedUri;
        Map<String, dynamic>? receivedBody;
        AiImageService.testPythonStudioUrl =
            'http://127.0.0.1:8765/v1/clean-product';
        AiImageService.testPythonStudioTransport = (uri, rawJson) async {
          capturedUri = uri;
          receivedBody = jsonDecode(rawJson) as Map<String, dynamic>;
          return (
            statusCode: 200,
            contentType: 'application/json',
            body: Uint8List.fromList(utf8.encode(jsonEncode({
              'imageBase64': base64Encode(fakeOut),
              'backend': 'pythonStudio',
              'width': 1024,
              'height': 1024,
            }))),
          );
        };

        final res = await AiImageService.cleanProductPhoto(
          Uint8List.fromList([9, 8, 7]),
        );

        expect(capturedUri?.path, '/v1/clean-product');
        expect(receivedBody?['task'], 'remove_background_white_studio');
        expect(receivedBody?['background'], '#FFFFFF');
        expect(receivedBody?['canvasSize'], 1024);
        expect(res.backend, AiImageBackend.pythonStudio);
        expect(res.usedRemoteAi, isTrue);
        expect(res.pngBytes, fakeOut);
      });
    });
  });
}
