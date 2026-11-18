// Renders the main screens to PNG files with the real fonts, for design
// review. Skipped in normal test runs. To generate:
//
//   flutter test test/screenshots_test.dart --dart-define=SCREENSHOTS=true
//
// Output: build/screenshots/*.png (build/ is git-ignored).
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:angkor_business/app.dart';
import 'package:angkor_business/app_scope.dart';
import 'package:angkor_business/core/theme/angkor_theme.dart';
import 'package:angkor_business/features/menu/menu_widgets.dart';
import 'package:angkor_business/features/menu/order_menu_screen.dart';
import 'package:angkor_business/features/notifications/notifications_screen.dart';
import 'package:angkor_business/menu/menu_models.dart';
import 'package:angkor_business/menu/menu_store.dart';
import 'package:angkor_business/menu/order_alerts.dart';
import 'package:angkor_business/menu/order_engine.dart';
import 'package:angkor_business/core/i18n/strings.dart';
import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/features/shell/options_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(rootBundle.load(f));
    }
    await loader.load();
  }

  const w = ['Regular', 'Medium', 'SemiBold', 'Bold'];
  await family('KantumruyPro', [
    for (final x in w) 'assets/fonts/KantumruyPro-$x.ttf',
  ]);
  await family('PlusJakartaSans', [
    for (final x in w) 'assets/fonts/PlusJakartaSans-$x.ttf',
  ]);
  final root =
      Platform.environment['FLUTTER_ROOT'] ?? '/opt/homebrew/share/flutter';
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await loader.load();
  }
  // iPhone system font (San Francisco) from macOS, under the names Flutter
  // uses for the iOS system font, so previews match the real device.
  final sf = File('/System/Library/Fonts/SFNS.ttf');
  if (sf.existsSync()) {
    for (final name in ['CupertinoSystemDisplay', 'CupertinoSystemText']) {
      final loader = FontLoader(name)
        ..addFont(Future.value(ByteData.sublistView(sf.readAsBytesSync())));
      await loader.load();
    }
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('shot')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/screenshots/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

void main() {
  testWidgets(
    'render screens',
    (tester) async {
      await tester.runAsync(_loadFonts);
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      for (final lang in ['km', 'en']) {
        final store = await BusinessStore.load(
          MemoryStorage(),
          clock: () => DateTime(2026, 11, 17, 15, 0),
        );
        store.updateSettings(languageCode: lang);
        store.loadSampleData();
        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('shot'),
            child: AngkorBusinessApp(store: store, showSplash: false),
          ),
        );
        await tester.pumpAndSettle();
        await _shot(tester, '${lang}_1_home');

        final st = S(lang == 'km');
        var first = true;
        Future<void> option(String label, String name) async {
          await tester.tap(find.byType(NavigationDestination).at(2));
          await tester.pumpAndSettle();
          if (first) await _shot(tester, '${lang}_1b_options');
          first = false;
          await tester.tap(
            find.descendant(
              of: find.byType(OptionsLauncher),
              matching: find.text(label),
            ),
          );
          await _shot(tester, '${lang}_$name');
          await tester.pageBack();
          await tester.pumpAndSettle();
        }

        await option(st.navRecords, '2_records');
        await tester.tap(find.byType(NavigationDestination).at(1));
        await _shot(tester, '${lang}_3_assistant');
        await tester.tap(find.byType(ActionChip).first);
        await _shot(tester, '${lang}_3b_assistant_answer');
        await tester.tap(find.byKey(const Key('assistant-back-btn')));
        await tester.pumpAndSettle();
        await option(st.navStock, '4_stock');
        await option(st.navDebts, '5_debts');
        await tester.tap(find.byType(FloatingActionButton).first);
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(lang == 'km' ? 'និយាយ ឬវាយ' : 'Speak or type'),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextField).first,
          'ថ្ងៃនេះលក់បាន 250 ដុល្លារ ចំណាយ 80 ដុល្លារ',
        );
        await _shot(tester, '${lang}_6_record_sheet');
        Navigator.of(tester.element(find.byType(TextField).first)).pop();
        await tester.pumpAndSettle();
        await option(st.settingsTitle, '7_settings');
      }
    },
    skip: !_enabled,
    // Render as an iPhone (system font, Cupertino controls).
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'render menu screens',
    (tester) async {
      await tester.runAsync(_loadFonts);
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final now = DateTime(2026, 11, 18, 10, 0);
      final biz = await BusinessStore.load(MemoryStorage(), clock: () => now);
      biz.completeOnboarding(businessName: 'Sokha Café', languageCode: 'en');
      final menu = MenuStore(
        MemoryStorage(),
        clock: () => now,
        random: Random(2),
      );
      menu.loadSampleMenu();
      final item = menu.items.firstWhere(
        (i) => i.groups.every((g) => g.minSelect == 0),
      );
      for (var i = 0; i < 3; i++) {
        menu.submitOrder(
          OrderRequest(
            source: OrderSource.tableQr,
            fulfillment: Fulfillment.dineIn,
            idempotencyKey: 'shotOrderKey00000000$i',
            tableToken: menu.tables[i].qrToken,
            lines: [LineRequest(itemId: item.id, quantity: i + 1)],
          ),
        );
      }
      final alerts = OrderAlerts(menu, seenUntil: menu.orders.last.createdAt);

      Widget host(Widget child) => RepaintBoundary(
        key: const ValueKey('shot'),
        child: AppScope(
          store: biz,
          child: MaterialApp(
            theme: AngkorTheme.themeFor(isKm: false),
            home: MenuScope(
              store: menu,
              child: SyncScope(sync: null, child: child),
            ),
          ),
        ),
      );

      await tester.pumpWidget(
        host(const OrderMenuScreen(mode: OrderMenuMode.preview)),
      );
      // Let the photo assets decode.
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }
      await _shot(tester, 'm_1_menu_preview');

      await tester.pumpWidget(host(NotificationsScreen(alerts: alerts)));
      await _shot(tester, 'm_2_notifications');

      await tester.pumpWidget(
        host(
          Builder(
            builder: (context) => Scaffold(
              backgroundColor: AngkorTheme.lightGray,
              body: Center(
                child: TextButton(
                  onPressed: () => OrderToast.show(
                    context,
                    title: 'New order #004 · Table 2',
                    subtitle: '2× Iced milk coffee · \$3.00',
                    onTap: () {},
                  ),
                  child: const Text('go'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await _shot(tester, 'm_3_toast');
      OrderToast.dismiss();
    },
    skip: !_enabled,
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
