import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/features/menu/menu_screen.dart';
import 'package:angkor_business/menu/business_ledger.dart';
import 'package:angkor_business/menu/menu_models.dart';
import 'package:angkor_business/menu/menu_store.dart';
import 'package:angkor_business/menu/menu_sync.dart';
import 'package:angkor_business/menu/order_engine.dart';
import 'package:angkor_business/menu/remote/menu_remote.dart';
import 'package:angkor_business/app_scope.dart';
import 'package:angkor_business/core/theme/angkor_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FakeRemote implements MenuRemote {
  bool signedInState = false;
  String? emailAddress;
  String publicId = 'srv-shop-001';
  String shopName = '';
  bool orderingOpen = true;

  int sendCodeCalls = 0;
  int verifyCodeCalls = 0;
  int signOutCalls = 0;
  int ensureShopCalls = 0;
  int updateShopCalls = 0;
  int publishCalls = 0;
  int myOrdersCalls = 0;
  int setStatusCalls = 0;
  int placeStaffOrderCalls = 0;

  Map<String, dynamic>? lastPublishedMenu;
  List<Map<String, dynamic>>? lastPublishedTables;
  String? lastShopNameHint;
  String? lastPaymentMethodSent;

  RemoteError? failNextSendCode;
  RemoteError? failNextVerifyCode;
  RemoteError? failNextPublish;
  RemoteError? failNextMyOrders;
  RemoteError? failNextSetStatus;
  RemoteError? failNextPlaceStaffOrder;

  final List<Map<String, dynamic>> remoteOrders = [];
  int _nextNumber = 1;
  final _changes = StreamController<void>.broadcast();

  void emitOrderChange() => _changes.add(null);

  @override
  bool get isSignedIn => signedInState;

  @override
  String? get email => emailAddress;

  @override
  String? get lastDevCode => null;

  @override
  Future<void> sendCode(String email) async {
    sendCodeCalls++;
    if (failNextSendCode != null) {
      final e = failNextSendCode!;
      failNextSendCode = null;
      throw e;
    }
  }

  @override
  Future<void> verifyCode(String email, String code) async {
    verifyCodeCalls++;
    if (failNextVerifyCode != null) {
      final e = failNextVerifyCode!;
      failNextVerifyCode = null;
      throw e;
    }
    signedInState = true;
    emailAddress = email;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    signedInState = false;
    emailAddress = null;
  }

  String? webhookUrl;

  @override
  Future<RemoteShop> ensureShop(String name) async {
    ensureShopCalls++;
    lastShopNameHint = name;
    if (shopName.isEmpty) shopName = name;
    return RemoteShop(
        publicId: publicId,
        name: shopName,
        orderingOpen: orderingOpen,
        webhookUrl: webhookUrl);
  }

  @override
  Future<RemoteShop> updateShop(
      {String? name, bool? orderingOpen, String? webhookUrl}) async {
    updateShopCalls++;
    if (name != null) shopName = name;
    if (orderingOpen != null) this.orderingOpen = orderingOpen;
    if (webhookUrl != null) this.webhookUrl = webhookUrl;
    return RemoteShop(
        publicId: publicId,
        name: shopName,
        orderingOpen: this.orderingOpen,
        webhookUrl: this.webhookUrl);
  }

  @override
  Future<Map<String, dynamic>> testWebhook(String url) async => {
        'ok': true,
        'status': 200,
        'durationMs': 12,
        'snippet': '{"received":true}',
      };

  @override
  Future<String?> uploadImage(Uint8List bytes, String mime) async => null;

  @override
  Future<int> publish(
      Map<String, dynamic> menu, List<Map<String, dynamic>> tables) async {
    publishCalls++;
    if (failNextPublish != null) {
      final e = failNextPublish!;
      failNextPublish = null;
      throw e;
    }
    lastPublishedMenu = menu;
    lastPublishedTables = tables;
    return publishCalls;
  }

  @override
  Future<List<Map<String, dynamic>>> myOrders({DateTime? since}) async {
    myOrdersCalls++;
    if (failNextMyOrders != null) {
      final e = failNextMyOrders!;
      failNextMyOrders = null;
      throw e;
    }
    return [for (final o in remoteOrders) Map<String, dynamic>.from(o)];
  }

  @override
  Future<Map<String, dynamic>> setStatus(String orderId, String status,
      {String? paymentMethod}) async {
    setStatusCalls++;
    lastPaymentMethodSent = paymentMethod;
    if (failNextSetStatus != null) {
      final e = failNextSetStatus!;
      failNextSetStatus = null;
      throw e;
    }
    final i = remoteOrders.indexWhere((o) => o['id'] == orderId);
    if (i < 0) throw const RemoteError('notAuthorized');
    final o = Map<String, dynamic>.from(remoteOrders[i]);
    final now = DateTime.now().toUtc().toIso8601String();
    final history = [
      ...((o['history'] as List?) ?? const []),
      {'status': status, 'at': now},
    ];
    o['status'] = status;
    o['updatedAt'] = now;
    o['history'] = history;
    if (status == 'completed') {
      o['paymentStatus'] = 'paid';
      o['paymentMethod'] = paymentMethod;
    }
    remoteOrders[i] = o;
    return Map<String, dynamic>.from(o);
  }

  @override
  Future<Map<String, dynamic>> placeStaffOrder({
    required String idempotencyKey,
    required List<Map<String, dynamic>> lines,
    required String fulfillment,
    String? tableId,
    String note = '',
    String customerName = '',
  }) async {
    placeStaffOrderCalls++;
    if (failNextPlaceStaffOrder != null) {
      final e = failNextPlaceStaffOrder!;
      failNextPlaceStaffOrder = null;
      throw e;
    }
    final existing = remoteOrders
        .where((o) => o['idempotencyKey'] == idempotencyKey)
        .firstOrNull;
    if (existing != null) {
      return {...existing, 'duplicate': true};
    }
    final now = DateTime.now().toUtc().toIso8601String();
    final table = lastPublishedTables
        ?.where((t) => t['id'] == tableId)
        .firstOrNull;
    final created = {
      'id': 'srv-order-${remoteOrders.length + 1}',
      'number': _nextNumber++,
      'source': 'staff',
      'fulfillment': fulfillment,
      'lines': [
        for (final l in lines)
          {
            'itemId': l['itemId'],
            'name': {'en': 'Coffee', 'km': 'កាហ្វេ'},
            'basePriceCents': 150,
            'quantity': l['quantity'],
            'options': const [],
            'note': l['note'] ?? '',
          },
      ],
      'createdAt': now,
      'updatedAt': now,
      'idempotencyKey': idempotencyKey,
      'tableId': tableId,
      'tableName': table?['name'],
      'note': note,
      'customerName': customerName,
      'customerPhone': '',
      'status': 'accepted',
      'paymentStatus': 'unpaid',
      'paymentMethod': null,
      'history': [
        {'status': 'newOrder', 'at': now},
        {'status': 'accepted', 'at': now},
      ],
      'duplicate': false,
    };
    remoteOrders.add(created);
    return Map<String, dynamic>.from(created);
  }

  @override
  Stream<void> orderChanges() => _changes.stream;

  void dispose() => _changes.close();
}

Map<String, dynamic> remoteQrOrder({
  String id = 'rem-1',
  int number = 7,
  String status = 'newOrder',
  String itemId = 'item-1',
  String? productId,
  int priceCents = 150,
  int quantity = 1,
  String customerPhone = '',
  String source = 'tableQr',
  String fulfillment = 'dineIn',
  DateTime? at,
}) {
  final ts = (at ?? DateTime.utc(2026, 11, 17, 9, 5)).toIso8601String();
  return {
    'id': id,
    'number': number,
    'source': source,
    'fulfillment': fulfillment,
    'lines': [
      {
        'itemId': itemId,
        'name': {'km': 'កាហ្វេ', 'en': 'Coffee'},
        'basePriceCents': priceCents,
        'quantity': quantity,
        'options': const [],
        'note': '',
        'productId': ?productId,
      },
    ],
    'createdAt': ts,
    'updatedAt': ts,
    'idempotencyKey': 'key-$id-000000000000',
    'tableId': source == 'tableQr' ? 't1' : null,
    'tableName': source == 'tableQr' ? '1' : null,
    'note': '',
    'customerName': source == 'online' ? 'Dara' : '',
    'customerPhone': customerPhone,
    'status': status,
    'paymentStatus': 'unpaid',
    'paymentMethod': null,
    'history': [
      {'status': 'newOrder', 'at': ts},
      if (status != 'newOrder') {'status': status, 'at': ts},
    ],
  };
}

void main() {
  late DateTime clock;
  late MenuStore store;
  late FakeRemote remote;
  late List<int> alerts;
  late MenuSync sync;
  late MenuCategory cat;
  late MenuItem coffee;
  late DiningTable table;

  setUp(() {
    clock = DateTime(2026, 11, 17, 9, 0);
    store = MenuStore(MemoryStorage(), clock: () => clock, random: Random(5));
    cat = store.saveCategory(name: const LocalText(en: 'Drinks'));
    coffee = store.saveItem(
      categoryId: cat.id,
      name: const LocalText(km: 'កាហ្វេ', en: 'Coffee'),
      priceCents: 150,
      photoFile: 'local-only.jpg',
    );
    table = store.addTable(name: '1');
    remote = FakeRemote();
    alerts = [];
    sync = MenuSync(
      store,
      remote,
      pollEvery: const Duration(hours: 1),
      publishDelay: const Duration(milliseconds: 25),
      onNewOrders: alerts.add,
    )..shopNameHint = 'Sokha Café';
  });

  tearDown(() {
    sync.dispose();
    remote.dispose();
  });

  Future<void> signIn() async {
    await sync.verifyCode('owner@example.com', '123456');
    // Let _start()'s initial unawaited refresh finish before adding test orders.
    await Future<void>.delayed(Duration.zero);
  }

  group('sign-in and publishing', () {
    test('sign-in adopts server publicId and publishes menu and tables',
        () async {
      await sync.sendCode('owner@example.com');
      expect(remote.sendCodeCalls, 1);

      await sync.verifyCode('owner@example.com', '123456');
      expect(sync.signedIn, isTrue);
      expect(sync.email, 'owner@example.com');
      expect(remote.lastShopNameHint, 'Sokha Café');
      expect(store.settings.shopId, 'srv-shop-001');
      expect(remote.publishCalls, 1);
      expect(remote.updateShopCalls, 1);

      // Local photo file names are stripped from the published menu.
      final publishedItems = remote.lastPublishedMenu!['items'] as List;
      expect((publishedItems.single as Map).containsKey('photoFile'), isFalse);
      expect(remote.lastPublishedTables!.single['qrToken'], table.qrToken);
      expect(sync.menuPublished, isTrue);
      expect(sync.lastPublishedAt, clock);
    });

    test('menu edit triggers debounced automatic publish and open/paused sync',
        () async {
      await sync.verifyCode('owner@example.com', '123456');
      final initialPublishes = remote.publishCalls;

      // Rapid edits debounce into one publish.
      store.saveItem(
        categoryId: cat.id,
        name: const LocalText(en: 'Tea'),
        priceCents: 125,
      );
      store.saveItem(
        categoryId: cat.id,
        name: const LocalText(en: 'Matcha'),
        priceCents: 200,
      );
      expect(sync.menuPublished, isFalse);
      expect(remote.publishCalls, initialPublishes);

      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(remote.publishCalls, initialPublishes + 1);
      expect(sync.menuPublished, isTrue);
      expect((remote.lastPublishedMenu!['items'] as List).length, 3);

      // Paused state is pushed too.
      store.setOrderingOpen(false);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(remote.orderingOpen, isFalse);
    });

    test('signOut stops sync and clears session state', () async {
      await sync.verifyCode('owner@example.com', '123456');
      await sync.signOut();
      expect(sync.signedIn, isFalse);
      expect(sync.shop, isNull);
      expect(sync.menuPublished, isFalse);
      expect(remote.signOutCalls, 1);
    });
  });

  group('order sync and status transitions', () {
    test('refresh imports orders, fires alert once, avoids duplicates',
        () async {
      await signIn();
      remote.remoteOrders.add(remoteQrOrder(
        id: 'rem-1',
        number: 1,
        source: 'online',
        fulfillment: 'takeaway',
        customerPhone: '012 345 678',
      ));

      await sync.refresh();
      expect(store.orders.length, 1);
      final o = store.orders.single;
      expect(o.isRemote, isTrue);
      expect(o.id, 'rem-1');
      expect(o.customerPhone, '012 345 678');
      expect(alerts, [1]);

      // Repeated refreshes do not duplicate the order or alert again.
      await sync.refresh();
      await sync.refresh();
      expect(store.orders.length, 1);
      expect(alerts, [1]);

      // Realtime poke brings in another new order once.
      remote.remoteOrders.add(remoteQrOrder(
        id: 'rem-2',
        number: 2,
        at: DateTime.utc(2026, 11, 17, 9, 10),
      ));
      remote.emitOrderChange();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(store.orders.length, 2);
      expect(alerts, [1, 1]);
    });

    test('remote setStatus failure leaves local state unchanged', () async {
      await signIn();
      remote.remoteOrders.add(remoteQrOrder(id: 'rem-1'));
      await sync.refresh();
      final order = store.orders.single;
      expect(order.status, OrderStatus.newOrder);

      remote.failNextSetStatus = const RemoteError('network', 'offline');
      await expectLater(
        sync.setStatus(order, OrderStatus.accepted),
        throwsA(isA<RemoteError>().having((e) => e.code, 'code', 'network')),
      );
      expect(store.orderById(order.id)!.status, OrderStatus.newOrder);
      expect(sync.lastError?.code, 'network');

      // Succeeding later clears lastError and updates local status.
      final updated = await sync.setStatus(order, OrderStatus.accepted);
      expect(updated.status, OrderStatus.accepted);
      expect(sync.lastError, isNull);
    });

    test(
        'complete() whose server step fails reverts real BusinessStore ledger and stock',
        () async {
      final biz = BusinessStore(MemoryStorage(), clock: () => clock);
      final waterProduct = biz.saveProduct(
        name: 'Water',
        unit: 'bottle',
        stock: 10,
        lowStockAt: 2,
        priceCents: 50,
        costCents: 30,
      );
      final ledger = BusinessStoreLedger(biz);

      await signIn();
      remote.remoteOrders.add(remoteQrOrder(
        id: 'rem-pay',
        status: 'ready',
        fulfillment: 'takeaway',
        source: 'online',
        itemId: 'w1',
        productId: waterProduct.id,
        priceCents: 60,
        quantity: 3,
      ));
      await sync.refresh();
      final order = store.orderByRemoteId('rem-pay')!;

      remote.failNextSetStatus = const RemoteError('network', 'timeout');
      await expectLater(
        sync.complete(
          order,
          ledger: ledger,
          method: PaymentMethod.khqrCheckedByStaff,
          saleNote: 'Menu order #007',
        ),
        throwsA(isA<RemoteError>()),
      );

      // Stock, business transactions, and local order status are all reverted.
      expect(biz.productById(waterProduct.id)!.stock, 10);
      expect(biz.txns, isEmpty);
      final reverted = store.orderById(order.id)!;
      expect(reverted.status, OrderStatus.ready);
      expect(reverted.paymentStatus, PaymentStatus.unpaid);
      expect(reverted.paymentMethod, isNull);
      expect(reverted.saleTxnIds, isEmpty);

      // Completing again once online succeeds and keeps local saleTxnIds.
      final completed = await sync.complete(
        reverted,
        ledger: ledger,
        method: PaymentMethod.khqrCheckedByStaff,
        saleNote: 'Menu order #007',
      );
      expect(completed.status, OrderStatus.completed);
      expect(completed.paymentStatus, PaymentStatus.paid);
      expect(completed.paymentMethod, PaymentMethod.khqrCheckedByStaff);
      expect(completed.saleTxnIds, hasLength(1));
      expect(remote.lastPaymentMethodSent, 'khqrCheckedByStaff');
      expect(biz.productById(waterProduct.id)!.stock, 7);
      expect(biz.txns.single.amountCents, 180);

      // A subsequent refresh does not wipe local saleTxnIds.
      await sync.refresh();
      expect(store.orderById(order.id)!.saleTxnIds, completed.saleTxnIds);
    });
  });

  group('staff orders', () {
    OrderRequest staffReq(String k) => OrderRequest(
          source: OrderSource.staff,
          fulfillment: Fulfillment.dineIn,
          idempotencyKey: k,
          tableId: table.id,
          lines: [LineRequest(itemId: coffee.id, quantity: 2)],
        );

    test('when signed in uses server and deduplicates by idempotencyKey',
        () async {
      await sync.verifyCode('owner@example.com', '123456');

      final first = await sync.placeStaffOrder(staffReq('staff-key-00000001'));
      expect(first.duplicate, isFalse);
      expect(first.order.isRemote, isTrue);
      expect(first.order.number, 1);
      expect(remote.placeStaffOrderCalls, 1);

      final dup = await sync.placeStaffOrder(staffReq('staff-key-00000001'));
      expect(dup.duplicate, isTrue);
      expect(dup.order.id, first.order.id);
      expect(remote.placeStaffOrderCalls, 1);
    });

    test('when offline (signed out) stays local without remote calls',
        () async {
      final res = await sync.placeStaffOrder(staffReq('local-key-00000001'));
      expect(res.duplicate, isFalse);
      expect(res.order.isRemote, isFalse);
      expect(remote.placeStaffOrderCalls, 0);
      expect(store.orders.single.totalCents, 300);
    });
  });

  group('offline build (no dart-defines)', () {
    test('MenuSync.shared returns null and never initialises Supabase',
        () async {
      expect(RemoteConfig.enabled, isFalse);
      var connectCalled = false;
      final shared = await MenuSync.shared(store, () async {
        connectCalled = true;
        return remote;
      });
      expect(shared, isNull);
      expect(connectCalled, isFalse);
      expect(() => Supabase.instance, throwsAssertionError);
    });

    testWidgets('settings sheet hides online sign-in when offline',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      addTearDown(sync.dispose);

      final biz = await BusinessStore.load(MemoryStorage(), clock: () => clock);
      biz.completeOnboarding(businessName: 'Sokha Café', languageCode: 'en');
      await tester.pumpWidget(AppScope(
        store: biz,
        child: MaterialApp(
          theme: AngkorTheme.themeFor(),
          home: MenuScreen(storeOverride: store),
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Accept new orders'), findsOneWidget);
      expect(find.text('Online ordering'), findsNothing);
      expect(find.text('Send code'), findsNothing);
      expect(find.text('Sign in'), findsNothing);
    });
  });

  group('wired UI with syncOverride', () {
    Future<BusinessStore> pumpSyncMenu(WidgetTester tester,
        {bool sample = false}) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      addTearDown(sync.dispose);

      final biz = await BusinessStore.load(MemoryStorage(), clock: () => clock);
      biz.completeOnboarding(businessName: 'Sokha Café', languageCode: 'en');
      if (sample) store.loadSampleMenu();
      await tester.pumpWidget(AppScope(
        store: biz,
        child: MaterialApp(
          theme: AngkorTheme.themeFor(),
          home: MenuScreen(storeOverride: store, syncOverride: sync),
        ),
      ));
      await tester.pumpAndSettle();
      return biz;
    }

    testWidgets('settings sheet signs in via email code, shows shop link and signs out',
        (tester) async {
      await pumpSyncMenu(tester);
      store.setPublicBaseUrl('https://menu.example.com');
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Online ordering'), findsOneWidget);
      expect(find.text('Send code'), findsOneWidget);

      await tester.enterText(
          find.widgetWithText(TextField, 'Email'), 'owner@example.com');
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();
      expect(remote.sendCodeCalls, 1);
      expect(find.text('Sent a 6-digit code to your email'), findsOneWidget);

      await tester.enterText(
          find.widgetWithText(TextField, '6-digit code'), '654321');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(sync.signedIn, isTrue);
      expect(find.text('owner@example.com'), findsOneWidget);
      expect(find.text('https://menu.example.com/m/srv-shop-001'), findsOneWidget);
      expect(find.text('Published'), findsOneWidget);
      expect(find.text('Publish now'), findsOneWidget);

      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      expect(sync.signedIn, isFalse);
      expect(find.text('Send code'), findsOneWidget);
    });

    testWidgets(
        'orders tab shows source, customer phone, sync retry line, remote status & shortfall check',
        (tester) async {
      final biz = await pumpSyncMenu(tester);
      final waterProduct = biz.saveProduct(
        name: 'Water',
        unit: 'bottle',
        stock: 2,
        lowStockAt: 1,
        priceCents: 50,
        costCents: 30,
      );
      await sync.verifyCode('owner@example.com', '123456');
      await tester.pump();
      remote.remoteOrders.addAll([
        remoteQrOrder(
          id: 'rem-qr',
          number: 1,
          status: 'newOrder',
          source: 'tableQr',
          fulfillment: 'dineIn',
        ),
        remoteQrOrder(
          id: 'rem-web',
          number: 2,
          status: 'ready',
          source: 'online',
          fulfillment: 'takeaway',
          customerPhone: '012 999 888',
          itemId: 'w1',
          productId: waterProduct.id,
          priceCents: 60,
          quantity: 5, // exceeds stock 2
        ),
      ]);
      await sync.refresh();
      await tester.pumpAndSettle();

      expect(find.textContaining('Table QR'), findsOneWidget);
      expect(find.textContaining('Online'), findsOneWidget);
      expect(find.text('012 999 888'), findsOneWidget);

      // Network error shows the quiet retrying line.
      remote.failNextMyOrders = const RemoteError('network');
      await sync.refresh();
      await tester.pumpAndSettle();
      expect(find.text("Can't reach online orders — retrying"), findsOneWidget);

      // Remote setStatus failure leaves local order untouched.
      remote.failNextSetStatus = const RemoteError('network');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Accept'));
      await tester.pumpAndSettle();
      expect(store.orderByRemoteId('rem-qr')!.status, OrderStatus.newOrder);
      expect(find.textContaining('Could not reach the server'), findsOneWidget);

      // Succeeding advances to accepted, and Kitchen advances via sync.setStatus.
      await tester.tap(find.widgetWithText(ElevatedButton, 'Accept'));
      await tester.pumpAndSettle();
      expect(store.orderByRemoteId('rem-qr')!.status, OrderStatus.accepted);

      await tester.tap(find.byTooltip('Kitchen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start preparing'));
      await tester.pumpAndSettle();
      expect(store.orderByRemoteId('rem-qr')!.status, OrderStatus.preparing);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Completing a remote order with stock shortfall confirms first, and
      // reverts ledger + stock if the server fails.
      await tester.tap(find.text('Take payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Payment received'));
      await tester.pumpAndSettle();
      expect(find.text('Not enough stock'), findsOneWidget);

      remote.failNextSetStatus = const RemoteError('network');
      await tester.tap(find.text('Record sale'));
      await tester.pumpAndSettle();
      expect(biz.productById(waterProduct.id)!.stock, 2);
      expect(biz.txns, isEmpty);
      expect(store.orderByRemoteId('rem-web')!.status, OrderStatus.ready);
      await tester.pumpWidget(const SizedBox());
      sync.dispose();
    });

    testWidgets(
        'staff order cart goes through sync and offers local fallback on network error',
        (tester) async {
      await pumpSyncMenu(tester);
      await sync.verifyCode('owner@example.com', '123456');
      await tester.pump();

      await tester.tap(find.widgetWithText(FloatingActionButton, 'New order'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Coffee'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add · \$1.50'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View order (1)'));
      await tester.pumpAndSettle();

      remote.failNextPlaceStaffOrder = const RemoteError('network');
      await tester.ensureVisible(find.text('Place order'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Place order'));
      await tester.pumpAndSettle();

      expect(find.text('Save on this phone only'), findsOneWidget);
      await tester.tap(find.text('Save on this phone only'));
      await tester.pumpAndSettle();

      expect(store.orders.length, 1);
      final saved = store.orders.single;
      expect(saved.isRemote, isFalse);
      expect(saved.source, OrderSource.staff);
      expect(OrderEngine.isValidKey(saved.idempotencyKey), isTrue);
      await tester.pumpWidget(const SizedBox());
      sync.dispose();
    });

    testWidgets('Khmer online settings and order card render cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final biz = await BusinessStore.load(MemoryStorage(), clock: () => clock);
      biz.completeOnboarding(businessName: 'ហាងកាហ្វេ សុខា', languageCode: 'km');
      await tester.pumpWidget(AppScope(
        store: biz,
        child: MaterialApp(
          theme: AngkorTheme.themeFor(isKm: true),
          home: MenuScreen(storeOverride: store, syncOverride: sync),
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('ការកំណត់'));
      await tester.pumpAndSettle();
      expect(find.text('ការកុម្ម៉ង់អនឡាញ'), findsOneWidget);
      expect(find.text('ផ្ញើកូដ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'webhook configuration and incoming real-time order banner work cleanly',
        (tester) async {
      await pumpSyncMenu(tester);
      await sync.verifyCode('owner@example.com', '123456');
      await tester.pump();

      // Open settings sheet
      await tester.tap(find.byTooltip('Settings'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Webhook integration'), findsOneWidget);
      expect(find.text('Webhook URL'), findsOneWidget);
      expect(find.text('Test webhook'), findsOneWidget);

      // Enter invalid URL shows error
      await tester.enterText(
          find.widgetWithText(TextField, 'Webhook URL'), 'ftp://bad');
      final testWebhookBtn = find.text('Test webhook');
      await tester.ensureVisible(testWebhookBtn);
      await tester.pumpAndSettle();
      await tester.tap(testWebhookBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('Address must start with http:// or https://'),
          findsOneWidget);

      // Enter valid webhook URL and test ping
      const testUrl = 'https://example.com/api/webhook';
      await tester.enterText(
          find.widgetWithText(TextField, 'Webhook URL'), testUrl);
      await tester.ensureVisible(testWebhookBtn);
      await tester.pumpAndSettle();
      await tester.tap(testWebhookBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('Webhook test succeeded'), findsOneWidget);

      // Save webhook URL (first save button in online section)
      final saveBtn = find.widgetWithText(ElevatedButton, 'Save').first;
      await tester.ensureVisible(saveBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(store.settings.webhookUrl, testUrl);
      expect(remote.webhookUrl, testUrl);

      // Close settings sheet
      Navigator.of(tester.element(find.byType(MenuSettingsSheet))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Simulate an incoming QR order arriving in real-time
      remote.remoteOrders.add(remoteQrOrder(
        id: 'rem-wh-1',
        number: 42,
        status: 'newOrder',
        source: 'tableQr',
      ));
      await sync.refresh();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // The Apple-minimalist real-time order alert banner is displayed at top of orders
      expect(find.text('New QR order'), findsOneWidget);
      expect(find.text('#042 · Table 1'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Accept'), findsOneWidget);

      // Tap Accept on the banner
      await tester.tap(find.widgetWithText(FilledButton, 'Accept'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Order transitioned to accepted on server and banner dismissed
      expect(store.orderByRemoteId('rem-wh-1')!.status, OrderStatus.accepted);
      expect(find.text('New QR order'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      sync.dispose();
    });
  });
}
