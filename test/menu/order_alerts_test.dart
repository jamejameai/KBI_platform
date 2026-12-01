import 'dart:math';

import 'package:angkor_business/app_scope.dart';
import 'package:angkor_business/core/services/kbi_order_bridge.dart';
import 'package:angkor_business/core/services/order_alert_service.dart';
import 'package:angkor_business/core/theme/angkor_theme.dart';
import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/features/notifications/notifications_screen.dart';
import 'package:angkor_business/menu/menu_models.dart';
import 'package:angkor_business/menu/menu_store.dart';
import 'package:angkor_business/menu/order_alerts.dart';
import 'package:angkor_business/menu/order_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

var clock = DateTime(2026, 11, 18, 10, 0);

MenuStore sampleMenu() {
  final m = MenuStore(MemoryStorage(), clock: () => clock, random: Random(5));
  m.loadSampleMenu();
  return m;
}

MenuItem simpleItem(MenuStore m) =>
    m.items.firstWhere((i) => i.groups.every((g) => g.minSelect == 0));

int _n = 0;
MenuOrder qrOrder(MenuStore m, {int qty = 1}) => m
    .submitOrder(OrderRequest(
      source: OrderSource.tableQr,
      fulfillment: Fulfillment.dineIn,
      idempotencyKey: 'customerKey${(_n++).toString().padLeft(10, '0')}',
      tableToken: m.tables[_n % 3].qrToken,
      lines: [LineRequest(itemId: simpleItem(m).id, quantity: qty)],
    ))
    .order;

MenuOrder staffOrder(MenuStore m) => m
    .submitOrder(OrderRequest(
      source: OrderSource.staff,
      fulfillment: Fulfillment.takeaway,
      idempotencyKey: 'staffKey${(_n++).toString().padLeft(12, '0')}',
      lines: [LineRequest(itemId: simpleItem(m).id, quantity: 1)],
    ))
    .order;

void main() {
  group('OrderAlerts', () {
    test('lists customer orders only, newest first, with unread count', () {
      final m = sampleMenu();
      final alerts = OrderAlerts(m);
      staffOrder(m);
      final a = qrOrder(m);
      clock = clock.add(const Duration(minutes: 1));
      final b = qrOrder(m, qty: 2);
      expect(alerts.items.map((o) => o.id), [b.id, a.id]);
      expect(alerts.unreadCount, 2);
    });

    test('mark all read saves the time and clears the badge', () {
      final m = sampleMenu();
      DateTime? saved;
      final alerts = OrderAlerts(m, onSeen: (t) => saved = t);
      final a = qrOrder(m);
      var changes = 0;
      alerts.addListener(() => changes++);
      alerts.markAllRead();
      expect(alerts.unreadCount, 0);
      expect(saved, a.createdAt);
      expect(changes, 1);

      // A later order is new again; reloading with the saved time keeps
      // the earlier one read.
      clock = clock.add(const Duration(minutes: 2));
      final b = qrOrder(m);
      final reloaded = OrderAlerts(m, seenUntil: saved);
      expect(reloaded.isUnread(a), isFalse);
      expect(reloaded.isUnread(b), isTrue);
      expect(reloaded.unreadCount, 1);
    });
  });

  group('Notifications page', () {
    Future<(MenuStore, OrderAlerts)> pump(WidgetTester tester,
        {bool withOrders = true}) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final biz =
          await BusinessStore.load(MemoryStorage(), clock: () => clock);
      biz.completeOnboarding(businessName: 'Sokha Café', languageCode: 'en');
      final m = sampleMenu();
      final alerts = OrderAlerts(m);
      if (withOrders) {
        qrOrder(m, qty: 2);
        alerts.markAllRead();
        clock = clock.add(const Duration(minutes: 5));
        qrOrder(m);
      }
      await tester.pumpWidget(AppScope(
        store: biz,
        child: MaterialApp(
          theme: AngkorTheme.themeFor(isKm: false),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => openNotifications(context, alerts),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return (m, alerts);
    }

    testWidgets('shows New and Earlier, clears the badge, opens the order',
        (tester) async {
      final (m, alerts) = await pump(tester);
      expect(find.text('Unread'), findsOneWidget);
      expect(find.text('Earlier'), findsOneWidget);
      expect(find.text('Kampuchea Business Intelligence'), findsWidgets);
      expect(alerts.unreadCount, 0, reason: 'opening the page marks it read');
      final item = simpleItem(m);
      expect(find.textContaining('2× ${item.name.en}'), findsOneWidget);

      await tester.tap(find.textContaining('#002'));
      await tester.pumpAndSettle();
      expect(find.text('Accept'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sound for new orders can be turned off and stays off',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final ring = OrderAlertService.instance;
      await ring.setSoundOn(true);
      await pump(tester);
      expect(find.text('Sound for new orders'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(ring.soundOn.value, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('kbi_order_sound_on_v1'), isFalse);
      await ring.setSoundOn(true);
    });

    testWidgets('empty inbox explains what will appear', (tester) async {
      await pump(tester, withOrders: false);
      expect(find.text('No notifications yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('order toast slides in, opens on tap, leaves by itself',
      (tester) async {
    var opened = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AngkorTheme.themeFor(isKm: false),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => OrderToast.show(context,
                title: 'New order #003 · Table 2',
                subtitle: '2× Latte · \$4.50',
                onTap: () => opened++),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Kampuchea Business Intelligence'), findsOneWidget);
    expect(find.text('New order #003 · Table 2'), findsOneWidget);
    await tester.tap(find.text('New order #003 · Table 2'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(find.text('New order #003 · Table 2'), findsNothing);

    // Shown again, it dismisses itself after a few seconds.
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('2× Latte · \$4.50'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('2× Latte · \$4.50'), findsNothing);
  });

  testWidgets('modern Telegram order toast supports 1-tap Accept and channel pill',
      (tester) async {
    var accepted = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AngkorTheme.themeFor(isKm: false),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => OrderToast.show(
              context,
              title: 'New order #012 · Takeaway · Sophea',
              subtitle: '2× Matcha Latte · \$7.00',
              channelLabel: 'Telegram',
              amount: '\$7.00',
              isTelegram: true,
              acceptLabel: 'Accept',
              onAccept: () => accepted++,
              onTap: () {},
            ),
            child: const Text('trigger'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('trigger'));
    await tester.pumpAndSettle();
    expect(find.text('Telegram'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(accepted, 1);
    expect(find.text('New order #012 · Takeaway · Sophea'), findsNothing);
  });

  test('KbiOrderBridge parses synced Laravel Telegram orders cleanly', () {
    final m = sampleMenu();
    final arrivals = m.upsertRemoteOrders([
      {
        'id': 'kbi_42',
        'number': 42,
        'source': 'telegram',
        'fulfillment': 'takeaway',
        'status': 'newOrder',
        'paymentStatus': 'unpaid',
        'idempotencyKey': 'tg_sync_key_0001',
        'customerName': 'Dara',
        'customerPhone': '012999888',
        'note': 'Less ice',
        'createdAt': '2026-12-01T06:00:00Z',
        'updatedAt': '2026-12-01T06:00:00Z',
        'history': [
          {'status': 'newOrder', 'at': '2026-12-01T06:00:00Z'},
        ],
        'lines': [
          {
            'itemId': 'kbi_p_1',
            'name': {'en': 'Iced Latte', 'km': 'ឡាតេទឹកកក'},
            'basePriceCents': 250,
            'quantity': 2,
            'note': '',
            'options': [],
          },
        ],
      },
    ]);
    expect(arrivals, 1);
    final o = m.orderByRemoteId('kbi_42')!;
    expect(o.source, OrderSource.telegram);
    expect(o.totalCents, 500);
    expect(KbiOrderBridge.isKbiOrder(o), isTrue);
    expect(KbiOrderBridge.parseKbiOrderId(o), 42);
  });
}
