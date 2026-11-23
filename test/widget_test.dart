import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:angkor_business/app.dart';
import 'package:angkor_business/core/services/ai_image_service.dart';
import 'package:angkor_business/core/services/product_photos.dart';
import 'package:angkor_business/core/services/shop_photos.dart';
import 'package:angkor_business/core/theme/angkor_theme.dart';
import 'package:angkor_business/core/widgets/common.dart';
import 'package:angkor_business/data/models.dart';
import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/features/menu/menu_screen.dart';
import 'package:angkor_business/features/more/plans_screen.dart';
import 'package:angkor_business/features/more/shop_info_screen.dart';
import 'package:angkor_business/features/onboarding/onboarding_screen.dart';
import 'package:angkor_business/features/shell/options_launcher.dart';
import 'package:angkor_business/features/shell/shell.dart';
import 'package:angkor_business/menu/menu_store.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 11, 17, 15, 0);

Future<BusinessStore> pumpApp(WidgetTester tester,
    {bool sample = false, String lang = 'en', bool splash = false}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final store = await BusinessStore.load(MemoryStorage(), clock: () => now);
  store.updateSettings(languageCode: lang);
  if (sample) store.loadSampleData();
  await tester.pumpWidget(AngkorBusinessApp(store: store, showSplash: splash));
  await tester.pumpAndSettle();
  return store;
}

Finder tab(String label) => find.descendant(
    of: find.byType(KbiBottomBar), matching: find.text(label));

Finder recordNavButton() => find.byKey(const Key('nav-record-btn'));

/// Opens a feature from the Options launcher (bottom bar → Options → box).
Future<void> openOption(WidgetTester tester, String label,
    {String options = 'Options'}) async {
  await tester.tap(tab(options));
  await tester.pumpAndSettle();
  expect(find.byType(OptionsLauncher), findsOneWidget);
  await tester.tap(find.descendant(
      of: find.byType(OptionsLauncher), matching: find.text(label)));
  await tester.pumpAndSettle();
}

void main() {
  // The app-wide menu store is cached; give every test a fresh one.
  setUp(MenuStore.resetShared);

  testWidgets('splash shows only the KBI logo, then onboarding',
      (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final store = await BusinessStore.load(MemoryStorage(), clock: () => now);
    store.updateSettings(languageCode: 'en');
    await tester.pumpWidget(AngkorBusinessApp(store: store));
    await tester.pump(const Duration(milliseconds: 500));
    // The logo image already says KBI: no extra name or tagline under it.
    expect(find.byType(AngkorLogo), findsOneWidget);
    expect(find.text('KBI'), findsNothing);
    expect(find.text('KHMER BUSINESS INTELLIGENCE'), findsNothing);
    expect(find.byType(OnboardingScreen), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
  });

  testWidgets('onboarding requires a name, then opens Home', (tester) async {
    final store = await pumpApp(tester);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Required'), findsOneWidget);
    expect(store.settings.onboarded, isFalse);

    await tester.enterText(find.byType(TextFormField), 'Dara Shop');
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(store.settings.onboarded, isTrue);
    expect(find.text('Owner : Dara Shop'), findsOneWidget);
    expect(find.text('Kampuchea Business Intelligence'), findsOneWidget);
    expect(find.text("Today's profit"), findsOneWidget);
  });

  testWidgets(
      'record sheet shows form only with one optional text note and saves sale & expense',
      (tester) async {
    final store = await pumpApp(tester);
    store.completeOnboarding(businessName: 'Shop', languageCode: 'en');
    await tester.pumpAndSettle();

    await tester.tap(recordNavButton());
    await tester.pumpAndSettle();
    // Voice switch is removed: only the form with a single note field is shown.
    expect(find.text('Speak or type'), findsNothing);
    await tester.tap(find.text('Manual amount'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Note (optional)'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '250');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Note (optional)'),
      'Morning sales',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Collect money'));
    await tester.pumpAndSettle();

    await tester.tap(recordNavButton());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expense'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Note (optional)'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '80');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Note (optional)'),
      'Stock restock',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
    await tester.pumpAndSettle();

    expect(store.txns.length, 2);
    expect(store.txns.where((t) => t.isSale).single.amountCents, 25000);
    expect(store.txns.where((t) => t.isSale).single.note, 'Morning sales');
    expect(store.txns.where((t) => !t.isSale).single.amountCents, 8000);
    expect(store.txns.where((t) => !t.isSale).single.note, 'Stock restock');
    // Dashboard updated: today's profit is $170.
    expect(find.text('\$170.00'), findsWidgets);
  });

  testWidgets('bottom bar has Home, AI and Options', (tester) async {
    await pumpApp(tester, sample: true);
    expect(find.byType(KbiBottomBar), findsOneWidget);
    for (final label in ['Home', 'AI', 'Options']) {
      expect(tab(label), findsOneWidget);
    }
    expect(recordNavButton(), findsOneWidget);
    // No settings gear on Home any more: everything is in Options.
    expect(find.byIcon(LucideIcons.settings), findsNothing);
  });

  testWidgets('every feature opens from Options without errors (sample data)',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester, sample: true);
    for (final label in [
      'Records',
      'Stock',
      'Debts',
      'Menu & orders',
      'Daily report',
      'Suppliers',
      'Shop info',
      'AI settings',
      'Plans',
      'Settings',
    ]) {
      await openOption(tester, label);
      expect(tester.takeException(), isNull, reason: label);
      expect(find.byType(OptionsLauncher), findsNothing, reason: label);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text("Today's profit"), findsOneWidget, reason: label);
    }

    // The close button and the backdrop both dismiss the launcher.
    await tester.tap(tab('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(OptionsLauncher), findsNothing);

    await tester.tap(tab('AI'));
    await tester.pumpAndSettle();
    expect(find.byType(KbiBottomBar), findsNothing);
    expect(find.byKey(const Key('back-to-home-floating-btn')), findsNothing);
    await tester.tap(find.byKey(const Key('assistant-back-btn')));
    await tester.pumpAndSettle();
    expect(find.byType(KbiBottomBar), findsOneWidget);
  });

  testWidgets('Options changes language and exchange rate in place',
      (tester) async {
    final store = await pumpApp(tester, sample: true);
    await openOption(tester, 'Language');
    await tester.tap(find.text('ភាសាខ្មែរ'));
    await tester.pumpAndSettle();
    expect(store.settings.languageCode, 'km');
    expect(find.text('ចំណេញថ្ងៃនេះ'), findsOneWidget);

    await openOption(tester, 'អត្រាប្តូរប្រាក់', options: 'ជម្រើស');
    await tester.enterText(find.byType(TextFormField), '4050');
    await tester.tap(find.text('រក្សាទុក'));
    await tester.pumpAndSettle();
    expect(store.settings.khrPerUsd, 4050);
    expect(tester.takeException(), isNull);
  });

  testWidgets('assistant answers a suggested question from records',
      (tester) async {
    final store = await pumpApp(tester);
    store.completeOnboarding(businessName: 'Shop', languageCode: 'en');
    store.addTxn(
        type: TxnType.sale, originalMinor: 25000, currency: Currency.usd);
    store.addTxn(
        type: TxnType.expense, originalMinor: 8000, currency: Currency.usd);
    await tester.pumpAndSettle();

    await tester.tap(tab('AI'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How much profit this month?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('\$170.00'), findsOneWidget);
  });

  testWidgets('sell from stock lowers stock and records a sale',
      (tester) async {
    final store = await pumpApp(tester);
    store.completeOnboarding(businessName: 'Shop', languageCode: 'en');
    final p = store.saveProduct(
        name: 'Water',
        unit: 'bottle',
        stock: 10,
        lowStockAt: 2,
        priceCents: 50,
        costCents: 30);
    await tester.pumpAndSettle();
    await openOption(tester, 'Stock');
    await tester.tap(find.text('Water'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sell'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '3');
    await tester.pumpAndSettle();
    expect(find.text('Total: \$1.50'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
    await tester.pumpAndSettle();
    expect(store.productById(p.id)!.stock, 7);
    expect(store.txns.single.amountCents, 150);
  });

  testWidgets('Options → Menu & orders opens the Digital Menu',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester, sample: true);
    await openOption(tester, 'Menu & orders');
    expect(find.byType(MenuScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Khmer UI renders Home, Options and the daily report',
      (tester) async {
    await pumpApp(tester, sample: true, lang: 'km');
    expect(find.text('ចំណេញថ្ងៃនេះ'), findsOneWidget);
    await openOption(tester, 'របាយការណ៍ប្រចាំថ្ងៃ', options: 'ជម្រើស');
    // The share button is at the bottom of the report: scroll to it.
    await tester.scrollUntilVisible(find.text('ចែករំលែកទៅ Telegram'), 300,
        scrollable: find.byType(Scrollable).last);
    expect(find.text('ចែករំលែកទៅ Telegram'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'record sheet connects with Stock: multi-item select, auto-calculate, green Collect money button & Undo',
      (tester) async {
    final store = await pumpApp(tester);
    store.completeOnboarding(businessName: 'Shop', languageCode: 'en');
    final water = store.saveProduct(
        name: 'Water',
        unit: 'bottle',
        stock: 10,
        lowStockAt: 2,
        priceCents: 50,
        costCents: 30);
    final rice = store.saveProduct(
        name: 'Rice',
        unit: 'kg',
        stock: 5,
        lowStockAt: 2,
        priceCents: 120,
        costCents: 90);
    await tester.pumpAndSettle();

    // Open Record modal -> lands directly on Stock-connected Sale form.
    await tester.tap(recordNavButton());
    await tester.pumpAndSettle();
    expect(find.text('Select sold items'), findsOneWidget);

    // Tap Water twice (qty = 2 -> $1.00) and Rice once (qty = 1 -> $1.20).
    await tester.tap(find.text('Water'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Water'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rice'));
    await tester.pumpAndSettle();

    // Auto-calculated total = $2.20 on the green Collect money button with white text.
    final collectBtnFinder = find.widgetWithText(ElevatedButton, 'Collect money · \$2.20');
    expect(collectBtnFinder, findsOneWidget);
    final collectBtn = tester.widget<ElevatedButton>(collectBtnFinder);
    expect(collectBtn.style?.backgroundColor?.resolve({}), AngkorTheme.success);
    expect(collectBtn.style?.foregroundColor?.resolve({}), AngkorTheme.white);

    await tester.tap(collectBtnFinder);
    await tester.pumpAndSettle();

    // Both products deducted and 1 combined sale recorded.
    expect(store.productById(water.id)!.stock, 8);
    expect(store.productById(rice.id)!.stock, 4);
    expect(store.txns.single.amountCents, 220);
    expect(store.txns.single.items.length, 2);

    // Done notification shows briefly without Undo and auto-dismisses after 2.5s.
    expect(find.text('Recorded 1 item'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Recorded 1 item'), findsNothing);
  });

  testWidgets('record sheet prompts to add stock when Stock is empty',
      (tester) async {
    final store = await pumpApp(tester);
    store.completeOnboarding(businessName: 'Shop', languageCode: 'en');
    await tester.pumpAndSettle();

    await tester.tap(recordNavButton());
    await tester.pumpAndSettle();
    expect(find.text('Add products to Stock first'), findsOneWidget);
    expect(find.text('Manual amount'), findsOneWidget);
  });

  testWidgets(
      'Stock product form photo upload + AI white-background cleanup gated by plan',
      (tester) async {
    final tempDir = Directory.systemTemp.createTempSync('kbi_prod_photos_test');
    addTearDown(() {
      ProductPhotos.pickOverride = null;
      ProductPhotos.setTestDirectory(null);
      AiImageService.testProcessor = null;
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    ProductPhotos.setTestDirectory(tempDir);

    // Create a valid 20x20 PNG file to act as the picked camera/gallery photo.
    late List<int> pngBytes;
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 20, 20),
        Paint()..color = const Color(0xFF999999),
      );
      canvas.drawRect(
        const Rect.fromLTWH(5, 5, 10, 10),
        Paint()..color = const Color(0xFF1B5E20),
      );
      final pic = recorder.endRecording();
      final img = await pic.toImage(20, 20);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      pngBytes = bd!.buffer.asUint8List();
      pic.dispose();
      img.dispose();
    });

    ProductPhotos.pickOverride = (_) async {
      final f = File('${tempDir.path}/picked_raw.png');
      f.writeAsBytesSync(pngBytes, flush: true);
      return 'picked_raw.png';
    };
    AiImageService.testProcessor = (bytes) async => AiImageResult(
          pngBytes: bytes,
          backend: AiImageBackend.localStudio,
          usedRemoteAi: false,
        );

    final store = await pumpApp(tester);
    store.completeOnboarding(businessName: 'Shop', languageCode: 'en');
    await tester.pumpAndSettle();

    await openOption(tester, 'Stock');
    await tester.tap(find.byTooltip('Add product'));
    await tester.pumpAndSettle();

    // Pick photo on Basic plan ($0) -> photo uploads, AI cleanup stays locked.
    await tester.tap(find.text('Gallery'));
    for (var i = 0; i < 30; i++) {
      await tester.pump();
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      if (find.text('AI Plan').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.text('AI Plan'), findsOneWidget);
    expect(find.text('Cleaned with AI · White background'), findsNothing);

    // Tap locked AI bar -> View plans -> switch to AI Assistant ($5) plan.
    await tester.tap(find.text('AI Photo Assistant'));
    await tester.pumpAndSettle();
    expect(find.text('Unlock AI Photo Assistant'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'View plans'));
    await tester.pumpAndSettle();

    final plansScroll = find.descendant(
      of: find.byType(PlansScreen),
      matching: find.byType(Scrollable),
    );
    // Scroll to the AI Assistant ($5) plan button and tap it.
    final aiPlanBtn = find.byKey(const ValueKey('activate_plan_aiAssistant'));
    await tester.scrollUntilVisible(
      aiPlanBtn,
      200,
      scrollable: plansScroll,
    );
    await tester.ensureVisible(aiPlanBtn);
    await tester.pumpAndSettle();
    await tester.tap(aiPlanBtn);
    await tester.pumpAndSettle();
    expect(store.settings.plan, SubscriptionPlan.aiAssistant);

    // Pop back to ProductForm -> AI Photo Assistant is now unlocked!
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Clean with AI'), findsOneWidget);

    await tester.tap(find.text('Clean with AI'));
    for (var i = 0; i < 30; i++) {
      await tester.pump();
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      if (find.text('Cleaned with AI · White background').evaluate().isNotEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
    expect(find.text('Cleaned with AI · White background'), findsOneWidget);

    // Fill required product fields and save.
    await tester.enterText(find.byType(TextFormField).at(0), 'Green Tea');
    await tester.enterText(find.byType(TextFormField).at(1), 'bottle');
    await tester.enterText(find.byType(TextFormField).at(2), '1.50');
    await tester.enterText(find.byType(TextFormField).at(4), '24');
    await tester.tap(find.text('Save').first);
    for (var i = 0; i < 30; i++) {
      await tester.pump();
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      if (store.products.isNotEmpty) break;
    }
    await tester.pumpAndSettle();

    expect(store.products.single.name, 'Green Tea');
    expect(store.products.single.photoFile, isNotNull);
    expect(store.products.single.photoFile, startsWith('prod_ai_'));
  });

  testWidgets(
      'AI plan user gets automatic AI cleanup on upload with Use original revert',
      (tester) async {
    final tempDir = Directory.systemTemp.createTempSync('kbi_ai_auto_test');
    addTearDown(() {
      ProductPhotos.pickOverride = null;
      ProductPhotos.setTestDirectory(null);
      AiImageService.testProcessor = null;
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    ProductPhotos.setTestDirectory(tempDir);
    late List<int> pngBytes;
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 20, 20),
        Paint()..color = const Color(0xFF888888),
      );
      final pic = recorder.endRecording();
      final img = await pic.toImage(20, 20);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      pngBytes = bd!.buffer.asUint8List();
      pic.dispose();
      img.dispose();
    });

    ProductPhotos.pickOverride = (_) async {
      final f = File('${tempDir.path}/raw_item.png');
      f.writeAsBytesSync(pngBytes, flush: true);
      return 'raw_item.png';
    };
    AiImageService.testProcessor = (bytes) async => AiImageResult(
          pngBytes: bytes,
          backend: AiImageBackend.localStudio,
          usedRemoteAi: false,
        );

    final store = await pumpApp(tester);
    store.completeOnboarding(businessName: 'Shop', languageCode: 'en');
    store.updateSettings(plan: SubscriptionPlan.advanced);
    await tester.pumpAndSettle();

    await openOption(tester, 'Stock');
    await tester.tap(find.byTooltip('Add product'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Gallery'));
    for (var i = 0; i < 30; i++) {
      await tester.pump();
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      if (find.text('Cleaned with AI · White background').evaluate().isNotEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
    expect(find.text('Cleaned with AI · White background'), findsOneWidget);
    expect(find.text('Use original'), findsOneWidget);

    await tester.tap(find.text('Use original'));
    await tester.pumpAndSettle();
    expect(find.text('Cleaned with AI · White background'), findsNothing);
    expect(find.text('Clean with AI'), findsOneWidget);
  });

  testWidgets('Khmer UI renders Home header and Stock-connected Collect money',
      (tester) async {
    await pumpApp(tester, sample: true, lang: 'km');
    expect(find.text('Kampuchea Business Intelligence'), findsOneWidget);

    await tester.tap(recordNavButton());
    await tester.pumpAndSettle();
    expect(find.text('ជ្រើសរើសទំនិញដែលបានលក់'), findsOneWidget);

    await tester.tap(find.text('ទឹកសុទ្ធ'));
    await tester.pumpAndSettle();
    final collectBtn = find.widgetWithText(ElevatedButton, 'ប្រមូលប្រាក់ · \$0.50');
    expect(collectBtn, findsOneWidget);
    final widgetBtn = tester.widget<ElevatedButton>(collectBtn);
    expect(widgetBtn.style?.backgroundColor?.resolve({}), AngkorTheme.success);
    expect(widgetBtn.style?.foregroundColor?.resolve({}), AngkorTheme.white);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'onboarding customizes brand logo, banner, details and renders Owner : Shop hero card on Home',
      (tester) async {
    final tempDir = Directory.systemTemp.createTempSync('kbi_shop_photos_test');
    addTearDown(() {
      ShopPhotos.pickOverride = null;
      ShopPhotos.setTestDirectory(null);
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    ShopPhotos.setTestDirectory(tempDir);

    late List<int> pngBytes;
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 24, 24),
        Paint()..color = const Color(0xFF2E7D32),
      );
      final pic = recorder.endRecording();
      final img = await pic.toImage(24, 24);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      pngBytes = bd!.buffer.asUint8List();
      pic.dispose();
      img.dispose();
    });

    ShopPhotos.pickOverride = (_, prefix) async {
      final name = '${prefix}_custom.png';
      File('${tempDir.path}/$name').writeAsBytesSync(pngBytes, flush: true);
      return name;
    };

    final store = await pumpApp(tester);
    await tester.enterText(find.byType(TextFormField), 'JJ Shop');
    await tester.pumpAndSettle();

    // Pick shop brand logo.
    await tester.tap(find.byKey(const ValueKey('shop_logo_picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gallery'));
    for (var i = 0; i < 20; i++) {
      await tester.pump();
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)));
      if (find.text('Change logo').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.text('Change logo'), findsOneWidget);

    // Pick shop banner.
    await tester.tap(find.byKey(const ValueKey('shop_banner_picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gallery'));
    for (var i = 0; i < 20; i++) {
      await tester.pump();
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)));
      if (find.text('Change banner').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.text('Change banner'), findsOneWidget);

    // Expand More shop details and fill optional owner, type & hours.
    await tester.tap(find.byKey(const ValueKey('onboarding_more_details_toggle')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(1), 'Dara');
    await tester.enterText(find.byType(TextFormField).at(2), 'Mini-mart');
    await tester.enterText(find.byType(TextFormField).at(5), '07:00 - 21:00');

    final startBtn = find.widgetWithText(ElevatedButton, 'Get started');
    await tester.scrollUntilVisible(
      startBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(startBtn);
    await tester.pumpAndSettle();
    await tester.tap(startBtn);
    await tester.pumpAndSettle();

    expect(store.settings.onboarded, isTrue);
    expect(store.settings.shopLogoFile, 'shop_logo_custom.png');
    expect(store.settings.shopBannerFile, 'shop_banner_custom.png');
    expect(find.text('Owner : JJ Shop'), findsOneWidget);
    expect(find.text('Dara · Mini-mart · 07:00 - 21:00'), findsOneWidget);
    expect(find.byType(ShopBannerImage), findsOneWidget);
    expect(find.byType(ShopLogoAvatar), findsOneWidget);

    // Quick Edit button opens ShopInfoScreen with branding picker.
    await tester.tap(find.byTooltip('Edit shop'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopInfoScreen), findsOneWidget);
    expect(find.byType(ShopBrandMediaPicker), findsOneWidget);
  });

  testWidgets('debts tab safely renders empty customer name as question mark',
      (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemoryStorage();
    await storage.write(jsonEncode({
      'version': 1,
      'settings': {
        'onboarded': true,
        'businessName': 'Shop',
        'languageCode': 'en',
      },
      'customers': [
        {
          'id': 'c1',
          'name': '',
          'phone': '',
          'entries': [
            {
              'id': 'd1',
              'amountCents': 500,
              'isPayment': false,
              'date': now.toIso8601String(),
              'note': '',
            }
          ],
        }
      ],
    }));
    final store = await BusinessStore.load(storage, clock: () => now);
    await tester.pumpWidget(AngkorBusinessApp(store: store, showSplash: false));
    await tester.pumpAndSettle();

    await openOption(tester, 'Debts');

    expect(find.text('?'), findsOneWidget);
    expect(find.text('\$5.00'), findsWidgets);
  });
}
