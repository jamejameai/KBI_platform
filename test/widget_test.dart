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
import 'package:angkor_business/features/home/home_screen.dart';
import 'package:angkor_business/features/menu/menu_screen.dart';
import 'package:angkor_business/features/more/plans_screen.dart';
import 'package:angkor_business/features/onboarding/onboarding_screen.dart';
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

Finder aiNavButton() => find.byKey(const Key('nav-ai-btn'));

Finder shopSettingsToggle() => find.byKey(const Key('shop-settings-toggle'));

/// Expands the collapsible Shop & settings section on Home if currently hidden.
Future<void> expandShopSettings(WidgetTester tester) async {
  if (find.byKey(const Key('feature-box-settings')).evaluate().isNotEmpty) {
    return;
  }
  final homeScroll = find.descendant(
    of: find.byType(HomeScreen),
    matching: find.byType(Scrollable),
  );
  final toggle = shopSettingsToggle();
  if (homeScroll.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(toggle, 200, scrollable: homeScroll.first);
  }
  await tester.ensureVisible(toggle);
  await tester.pumpAndSettle();
  await tester.tap(toggle);
  await tester.pumpAndSettle();
}

/// Opens the Record sheet via the Records screen FAB.
Future<void> openRecordSheetFromHome(WidgetTester tester,
    {String recordsLabel = 'Records'}) async {
  if (find.byType(FloatingActionButton).evaluate().isEmpty) {
    await openHomeFeature(tester, recordsLabel);
  }
  await tester.tap(find.byType(FloatingActionButton));
  await tester.pumpAndSettle();
}

/// Opens a feature directly from a feature box on Home (auto-expanding
/// Shop & settings when needed).
Future<void> openHomeFeature(
  WidgetTester tester,
  String label, {
  bool inShopSection = false,
}) async {
  if (inShopSection) {
    await expandShopSettings(tester);
  }
  final homeScroll = find.descendant(
    of: find.byType(HomeScreen),
    matching: find.byType(Scrollable),
  );
  final target = find.descendant(
    of: find.byType(HomeScreen),
    matching: find.text(label),
  );
  if (homeScroll.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(
      target,
      200,
      scrollable: homeScroll.first,
    );
  }
  await tester.ensureVisible(target.first);
  await tester.pumpAndSettle();
  await tester.tap(target.first);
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
    expect(find.text('KBI Platform'), findsOneWidget);
    // Owner business name is not repeated in the navbar; Shop info is inside collapsible Shop & settings.
    expect(find.text('Dara Shop'), findsNothing);
    expect(find.text('Welcome, Dara Shop'), findsNothing);
    expect(find.byKey(const Key('feature-box-report')), findsOneWidget);
    expect(find.text('NEW'), findsNothing);
  });

  testWidgets(
      'record sheet shows form only with one optional text note and saves sale & expense',
      (tester) async {
    final store = await pumpApp(tester);
    store.completeOnboarding(businessName: 'Shop', languageCode: 'en');
    await tester.pumpAndSettle();

    await openRecordSheetFromHome(tester);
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

    await openRecordSheetFromHome(tester);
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
    // Return to Home: Report box updated with today's net profit +$170.00.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('+\$170.00'), findsOneWidget);
  });

  testWidgets('footer is removed, navbar has AI button, and Shop & settings starts collapsed',
      (tester) async {
    await pumpApp(tester, sample: true);
    // No bottom bar footer anywhere.
    expect(find.byType(BottomNavigationBar), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byKey(const Key('nav-tab-home')), findsNothing);
    expect(find.byKey(const Key('nav-record-btn')), findsNothing);

    // Navbar has KBI Platform + AI button (no business name subtitle).
    expect(find.text('KBI Platform'), findsOneWidget);
    expect(find.text('Sokha Grocery'), findsNothing);
    expect(aiNavButton(), findsOneWidget);

    // Report card has no NEW badge.
    expect(find.byKey(const Key('feature-box-report')), findsOneWidget);
    expect(find.text('NEW'), findsNothing);

    // Shop & settings starts hidden until arrow toggle is tapped.
    expect(shopSettingsToggle(), findsOneWidget);
    expect(find.byKey(const Key('feature-box-settings')), findsNothing);
    expect(find.byIcon(LucideIcons.settings), findsNothing);

    await expandShopSettings(tester);
    expect(find.byKey(const Key('feature-box-settings')), findsOneWidget);
    expect(find.byIcon(LucideIcons.settings), findsOneWidget);

    // Tapping the toggle again collapses it cleanly.
    await tester.tap(shopSettingsToggle());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('feature-box-settings')), findsNothing);
  });

  testWidgets('every feature opens directly from Home feature boxes without errors (sample data)',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester, sample: true);
    for (final label in [
      'Report',
      'Records',
      'Stock',
      'Debts',
      'Menu & orders',
      'Analytics',
      'Suppliers',
    ]) {
      await openHomeFeature(tester, label);
      expect(tester.takeException(), isNull, reason: label);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget, reason: label);
    }

    for (final label in [
      'Shop info',
      'AI settings',
      'Plans',
      'Settings',
    ]) {
      await openHomeFeature(tester, label, inShopSection: true);
      expect(tester.takeException(), isNull, reason: label);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget, reason: label);
    }

    await tester.tap(aiNavButton());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('back-to-home-floating-btn')), findsNothing);
    await tester.tap(find.byKey(const Key('assistant-back-btn')));
    await tester.pumpAndSettle();
    expect(aiNavButton(), findsOneWidget);
  });

  testWidgets('Home feature boxes change language and exchange rate in place',
      (tester) async {
    final store = await pumpApp(tester, sample: true);
    await openHomeFeature(tester, 'Language', inShopSection: true);
    await tester.tap(find.text('ភាសាខ្មែរ'));
    await tester.pumpAndSettle();
    expect(store.settings.languageCode, 'km');
    expect(find.text('ភាសា'), findsOneWidget);

    await openHomeFeature(tester, 'អត្រាប្តូរប្រាក់', inShopSection: true);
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

    await tester.tap(aiNavButton());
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
    await openHomeFeature(tester, 'Stock');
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

  testWidgets('Home → Menu & orders opens the Digital Menu',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester, sample: true);
    await openHomeFeature(tester, 'Menu & orders');
    expect(find.byType(MenuScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Khmer UI renders Home feature boxes and the full Report',
      (tester) async {
    await pumpApp(tester, sample: true, lang: 'km');
    expect(find.text('របាយការណ៍'), findsOneWidget);
    await openHomeFeature(tester, 'របាយការណ៍');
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
    await openRecordSheetFromHome(tester);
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

    await openRecordSheetFromHome(tester);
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

    await openHomeFeature(tester, 'Stock');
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

    await openHomeFeature(tester, 'Stock');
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
    expect(find.text('KBI Platform'), findsOneWidget);
    expect(find.text('សូមស្វាគមន៍, សុខា'), findsNothing);
    expect(find.text('ថ្មី'), findsNothing);

    await openRecordSheetFromHome(tester, recordsLabel: 'កំណត់ត្រា');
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
    expect(store.settings.ownerName, 'Dara');
    expect(store.settings.businessType, 'Mini-mart');
    expect(store.settings.shopHours, '07:00 - 21:00');
    expect(find.text('KBI Platform'), findsOneWidget);
    expect(find.text('JJ Shop'), findsNothing);
    expect(find.text('Welcome, Dara'), findsNothing);
    expect(find.text('Owner : JJ Shop'), findsNothing);
    expect(find.text('Dara · Mini-mart · 07:00 - 21:00'), findsNothing);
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

    await openHomeFeature(tester, 'Debts');

    expect(find.text('?'), findsOneWidget);
    expect(find.text('\$5.00'), findsWidgets);
  });
}
