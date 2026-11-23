import 'dart:math';

import 'package:angkor_business/app_scope.dart';
import 'package:angkor_business/core/theme/angkor_theme.dart';
import 'package:angkor_business/data/models.dart';
import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/features/menu/item_editor_screen.dart';
import 'package:angkor_business/features/menu/menu_screen.dart';
import 'package:angkor_business/features/menu/menu_widgets.dart';
import 'package:angkor_business/menu/menu_models.dart';
import 'package:angkor_business/menu/menu_photos.dart';
import 'package:angkor_business/menu/menu_store.dart';
import 'package:angkor_business/menu/order_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';

final now = DateTime(2026, 11, 17, 9, 0);

Future<(BusinessStore, MenuStore)> pumpMenu(WidgetTester tester,
    {String lang = 'en', bool sample = false, Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final biz = await BusinessStore.load(MemoryStorage(), clock: () => now);
  biz.completeOnboarding(businessName: 'Sokha Café', languageCode: lang);
  final menu = MenuStore(MemoryStorage(), clock: () => now, random: Random(3));
  if (sample) menu.loadSampleMenu();
  await tester.pumpWidget(AppScope(
    store: biz,
    child: MaterialApp(
      theme: AngkorTheme.themeFor(isKm: lang == 'km'),
      home: MenuScreen(storeOverride: menu),
    ),
  ));
  await tester.pumpAndSettle();
  return (biz, menu);
}

Future<void> tapText(WidgetTester tester, String text) async {
  final f = find.text(text).last;
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('empty menu starts on the builder and loads the example menu',
      (tester) async {
    final (_, menu) = await pumpMenu(tester);
    expect(find.text('Create your menu'), findsOneWidget);
    await tapText(tester, 'Use example café menu');
    expect(menu.items.length, 7);
    expect(menu.items.every((i) => MenuPhotos.isAsset(i.photoFile)), isTrue);
    expect(find.text('Iced milk coffee'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'full journey: staff order → kitchen → payment → sale recorded',
      (tester) async {
    final (biz, menu) = await pumpMenu(tester, sample: true);

    // Orders tab is empty; take a new order.
    await tapText(tester, 'Orders');
    expect(find.text('No open orders'), findsOneWidget);
    await tester.tap(find.widgetWithText(FloatingActionButton, 'New order'));
    await tester.pumpAndSettle();

    // Customer-style menu: open Latte, defaults are pre-selected
    // (Small, 100% sugar, Normal ice), pick Large (+$0.50).
    await tapText(tester, 'Latte');
    await tapText(tester, 'Large +\$0.50');
    expect(find.text('Add · \$2.75'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Less sweet');
    await tapText(tester, 'Add · \$2.75');

    await tapText(tester, 'View order (1)');
    await tapText(tester, 'Place order');
    expect(menu.orders.single.totalCents, 275);
    expect(menu.orders.single.status, OrderStatus.accepted);
    expect(find.text('#001'), findsOneWidget);

    // Kitchen display: start, then ready.
    await tester.tap(find.byTooltip('Kitchen'));
    await tester.pumpAndSettle();
    expect(find.text('Less sweet'), findsOneWidget);
    await tapText(tester, 'Start preparing');
    await tapText(tester, 'Mark ready');
    expect(menu.orders.single.status, OrderStatus.ready);
    expect(find.text('Nothing to prepare'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Takeaway that is ready → take payment → recorded in the main records.
    await tapText(tester, 'Take payment');
    await tapText(tester, 'Payment received');
    expect(menu.orders.single.status, OrderStatus.completed);
    expect(menu.orders.single.paymentStatus, PaymentStatus.paid);
    final sale = biz.txns.single;
    expect(sale.type, TxnType.sale);
    expect(sale.amountCents, 275);
    expect(sale.note, 'Menu order #001');
    expect(find.text('Completed and recorded as a sale'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('required options block adding until chosen', (tester) async {
    final (_, menu) = await pumpMenu(tester);
    final cat = menu.saveCategory(name: const LocalText(en: 'Drinks'));
    final size = OptionGroup(
      id: 'g',
      name: const LocalText(en: 'Size'),
      minSelect: 1,
      choices: const [
        OptionChoice(id: 's', name: LocalText(en: 'Small')),
        OptionChoice(id: 'l', name: LocalText(en: 'Large'), priceDeltaCents: 50),
      ],
    );
    menu.saveItem(
        categoryId: cat.id,
        name: const LocalText(en: 'Tea'),
        priceCents: 100,
        groups: [size]);
    await tester.pumpAndSettle();
    await tapText(tester, 'Orders');
    await tester.tap(find.widgetWithText(FloatingActionButton, 'New order'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Tea');
    final add = find.widgetWithText(ElevatedButton, 'Please choose the required options');
    expect(tester.widget<ElevatedButton>(add).onPressed, isNull);
    await tapText(tester, 'Small');
    expect(find.text('Add · \$1.00'), findsOneWidget);
  });

  testWidgets('owner creates a category and an item from the UI',
      (tester) async {
    final (_, menu) = await pumpMenu(tester);
    await tapText(tester, 'Add category');
    await tester.enterText(find.byType(TextFormField).at(1), 'Juice');
    await tapText(tester, 'Save');
    expect(menu.categories.single.name.en, 'Juice');

    await tester.tap(find.widgetWithText(FloatingActionButton, 'Add item'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Add photo');
    await tapText(tester, 'Sample photos');
    await tapText(tester, 'Latte');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Name (English)'), 'Orange juice');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Price'), '2.5');
    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();
    final item = menu.items.single;
    expect(item.name.en, 'Orange juice');
    expect(item.priceCents, 250);
    expect(item.photoFile, 'asset:assets/images/menu_latte.jpg');
    expect(find.text('Orange juice'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tables: QR codes use the phone Wi-Fi menu, no address to type',
      (tester) async {
    final (_, menu) = await pumpMenu(tester, sample: true);
    await tapText(tester, 'Tables');
    expect(find.text('Table 6'), findsOneWidget);
    // Not on Wi-Fi yet: plain instructions, never a server-address field.
    expect(find.text('Connect this phone to Wi-Fi'), findsOneWidget);
    expect(find.textContaining('192.168'), findsNothing);

    await tester.tap(find.widgetWithText(FloatingActionButton, 'Add table'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'How many'), '2');
    await tapText(tester, 'Add');
    expect(menu.tables.length, 8);
    expect(menu.tables.last.name, '8');

    await tapText(tester, 'Table 1');
    expect(find.byType(QrImageView), findsNothing);
    Navigator.of(tester.element(find.text('Table 1').last)).pop();
    await tester.pumpAndSettle();

    // The Wi-Fi menu found the phone's address: QR codes appear by themselves.
    menu.setWifiBaseUrl('http://192.168.1.23:8080');
    await tester.pumpAndSettle();
    expect(find.text('QR ordering is on'), findsOneWidget);
    await tapText(tester, 'Table 1');
    final t = menu.tables.first;
    final qr = tester.widget<QrImageView>(find.byType(QrImageView));
    expect(find.text('Open QR menu'), findsAtLeastNWidgets(1));
    expect(OrderEngine.tableUrl(menu.linkSettings, t),
        'http://192.168.1.23:8080/m/${menu.settings.shopId}?t=${t.qrToken}');
    expect(qr, isNotNull);
    // The raw address is not printed on screen.
    expect(find.textContaining('http://'), findsNothing);
    Navigator.of(tester.element(find.text('Table 1').last)).pop();
    await tester.pumpAndSettle();

    // A connected hosted (https) menu takes priority over Wi-Fi.
    menu.setPublicBaseUrl('https://menu.example.com');
    expect(OrderEngine.tableUrl(menu.linkSettings, t),
        'https://menu.example.com/m/${menu.settings.shopId}?t=${t.qrToken}');
    expect(tester.takeException(), isNull);
  });

  testWidgets('menu settings sheet has no server-address field',
      (tester) async {
    await pumpMenu(tester, sample: true);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(MenuSettingsSheet), findsOneWidget);
    expect(find.text('Accept new orders'), findsOneWidget);
    expect(find.text('Connect this phone to Wi-Fi'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.textContaining('https://'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Khmer UI renders every menu screen', (tester) async {
    await pumpMenu(tester, lang: 'km', sample: true);
    for (final label in ['ការកុម្ម៉ង់', 'ម៉ឺនុយ', 'តុ']) {
      await tapText(tester, label);
      expect(tester.takeException(), isNull, reason: label);
    }
    expect(find.text('កាហ្វេ'), findsNothing); // on Tables tab now
    await tester.tap(find.byTooltip('មើលដូចអតិថិជន'));
    await tester.pumpAndSettle();
    expect(find.text('ឡាតេ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kitchen display works on a tablet', (tester) async {
    final (_, menu) = await pumpMenu(tester,
        sample: true, size: const Size(1280, 800));
    final table = menu.tables.first;
    final latte = menu.items.firstWhere((i) => i.name.en == 'Latte');
    final defaults = {
      for (final g in latte.groups)
        g.id: g.choices.where((c) => c.isDefault).map((c) => c.id).toList()
    };
    for (var i = 0; i < 5; i++) {
      menu.submitOrder(OrderRequest(
        source: OrderSource.staff,
        fulfillment: Fulfillment.dineIn,
        idempotencyKey: 'kitchen-test-key-000$i',
        tableId: table.id,
        lines: [LineRequest(itemId: latte.id, quantity: 2, choices: defaults)],
      ));
    }
    await tester.tap(find.byTooltip('Kitchen'));
    await tester.pumpAndSettle();
    expect(find.text('Start preparing'), findsNWidgets(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('OptionGroupEditor choice deletion disposes cleanly post-frame',
      (tester) async {
    final (biz, _) = await pumpMenu(tester, size: const Size(600, 900));
    await tester.pumpWidget(AppScope(
      store: biz,
      child: MaterialApp(
        theme: AngkorTheme.themeFor(isKm: false),
        home: Scaffold(
          body: OptionGroupEditor(newId: (p) => '${p}_1'),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byIcon(LucideIcons.x), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('ItemEditorScreen renders safely even when categories are empty',
      (tester) async {
    final (biz, menu) = await pumpMenu(tester, size: const Size(600, 900));
    await tester.pumpWidget(AppScope(
      store: biz,
      child: MenuScope(
        store: menu,
        child: MaterialApp(
          theme: AngkorTheme.themeFor(isKm: false),
          home: const Scaffold(
            body: ItemEditorScreen(),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
