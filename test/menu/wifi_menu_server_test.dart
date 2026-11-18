import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/menu/menu_models.dart';
import 'package:angkor_business/menu/menu_store.dart';
import 'package:angkor_business/menu/order_engine.dart';
import 'package:angkor_business/menu/wifi_menu_server.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 11, 18, 10, 0);

MenuStore sampleMenu() {
  final m = MenuStore(MemoryStorage(), clock: () => now, random: Random(7));
  m.loadSampleMenu();
  return m;
}

/// An item that can be ordered without picking any option.
MenuItem simpleItem(MenuStore m) =>
    m.items.firstWhere((i) => i.groups.every((g) => g.minSelect == 0));

const key1 = 'customerCheckoutKey0001';

Map<String, dynamic> orderBody(MenuStore m,
        {String? token, String key = key1, int qty = 2, String name = ''}) =>
    {
      'p_public_id': m.settings.shopId,
      'p_table_token': token,
      'p_idempotency_key': key,
      'p_customer_name': name,
      'p_lines': [
        {
          'itemId': simpleItem(m).id,
          'quantity': qty,
          'choices': <String, dynamic>{},
          // A tampered page may send a price: it must be ignored.
          'priceCents': 1,
        },
      ],
    };

Matcher apiError(String code) =>
    throwsA(isA<MenuApiError>().having((e) => e.code, 'code', code));

void main() {
  group('WifiMenuApi', () {
    late MenuStore menu;
    late WifiMenuApi api;
    final arrived = <MenuOrder>[];

    setUp(() {
      menu = sampleMenu();
      arrived.clear();
      api = WifiMenuApi(menu, () => (name: 'Sokha Café', khrPerUsd: 4100),
          onNewOrder: arrived.add);
    });

    test('public menu: shop, table and only published items', () {
      final t = menu.tables.first;
      final hidden = menu.items.last;
      menu.setItemPublished(hidden.id, false);
      final j = api.call('get_public_menu',
          {'p_public_id': menu.settings.shopId, 'p_table_token': t.qrToken})!;
      expect(j['shop']['name'], 'Sokha Café');
      expect(j['shop']['khrPerUsd'], 4100);
      expect(j['table'], {'name': t.name, 'active': true});
      expect(j['tableTokenValid'], isTrue);
      final items = j['items'] as List;
      expect(items, isNotEmpty);
      expect([for (final i in items) i['id']], isNot(contains(hidden.id)));
      // Photos are served by item id from this phone, never by file path.
      for (final i in items) {
        if (i['imageUrl'] != null) expect(i['imageUrl'], '/img/${i['id']}');
      }
    });

    test('unknown shop and forged table token', () {
      expect(() => api.call('get_public_menu', {'p_public_id': 'nope'}),
          apiError('shopNotFound'));
      final j = api.call('get_public_menu',
          {'p_public_id': menu.settings.shopId, 'p_table_token': 'forged'})!;
      expect(j['tableTokenValid'], isFalse);
    });

    test('table order is priced on the phone, deduplicated and trackable', () {
      final t = menu.tables[2];
      final item = simpleItem(menu);
      final r = api.call('place_order', orderBody(menu, token: t.qrToken))!;
      expect(r['totalCents'], item.priceCents * 2);
      expect(r['duplicate'], isFalse);
      expect(arrived, hasLength(1));

      final order = menu.orders.single;
      expect(order.source, OrderSource.tableQr);
      expect(order.tableId, t.id);
      expect(order.status, OrderStatus.newOrder);

      // Double tap / retry: same order, no second alert.
      final again = api.call('place_order', orderBody(menu, token: t.qrToken))!;
      expect(again['duplicate'], isTrue);
      expect(again['number'], r['number']);
      expect(menu.orders, hasLength(1));
      expect(arrived, hasLength(1));

      // Staff moves it along; the customer's page sees it.
      menu.setStatus(order.id, OrderStatus.accepted);
      final st = api.call(
          'get_order_status', {'p_tracking_token': r['trackingToken']})!;
      expect(st['status'], 'accepted');
      expect(st['tableName'], t.name);
      expect(st['lines'][0]['quantity'], 2);
      expect(st['lines'][0]['name'], item.name.toJson());
      // Receipt details: line prices and the riel rate.
      expect(st['lines'][0]['totalCents'], item.priceCents * 2);
      expect(st['khrPerUsd'], 4100);
    });

    test('pickup needs a name; staff orders are never trackable', () {
      expect(() => api.call('place_order', orderBody(menu)),
          apiError('nameRequired'));
      final r = api.call('place_order', orderBody(menu, name: 'Dara'))!;
      expect(menu.orders.single.source, OrderSource.online);
      expect(menu.orders.single.fulfillment, Fulfillment.takeaway);
      expect(r['status'], 'newOrder');

      final staff = menu.submitOrder(OrderRequest(
        source: OrderSource.staff,
        fulfillment: Fulfillment.dineIn,
        idempotencyKey: 'staffOrderKey00000001',
        lines: [LineRequest(itemId: simpleItem(menu).id, quantity: 1)],
      ));
      expect(
          api.call('get_order_status',
              {'p_tracking_token': staff.order.idempotencyKey}),
          isNull);
      // A customer can't reuse a staff key to read or change that order.
      expect(
          () => api.call(
              'place_order',
              orderBody(menu,
                  token: menu.tables.first.qrToken,
                  key: staff.order.idempotencyKey)),
          apiError('invalidKey'));
    });

    test('engine rules come back as kbi codes', () {
      final t = menu.tables.first;
      expect(() => api.call('place_order', orderBody(menu, token: 'forged')),
          apiError('tableInvalid'));
      expect(
          () => api.call(
              'place_order', orderBody(menu, token: t.qrToken, qty: 0)),
          apiError('invalidQuantity'));
      expect(
          () => api.call('place_order',
              orderBody(menu, token: t.qrToken, key: 'short')),
          apiError('invalidKey'));
      menu.setOrderingOpen(false);
      expect(() => api.call('place_order', orderBody(menu, token: t.qrToken)),
          apiError('orderingClosed'));
      expect(menu.orders, isEmpty);
    });

    test('malformed input is rejected, not crashed on', () {
      final body = orderBody(menu, token: menu.tables.first.qrToken)
        ..['p_lines'] = [
          {'itemId': 42, 'quantity': 'two'},
        ];
      expect(() => api.call('place_order', body), apiError('itemNotFound'));
      body['p_lines'] = 'not a list';
      expect(() => api.call('place_order', body), apiError('emptyOrder'));
      expect(() => api.call('drop_tables', {}), apiError('unknown'));
    });
  });

  group('WifiMenuServer over HTTP', () {
    late MenuStore menu;
    late WifiMenuServer server;
    late HttpClient client;

    setUp(() async {
      menu = sampleMenu();
      server = WifiMenuServer(
        findAddress: () async => '127.0.0.1',
        loadAsset: (asset) async =>
            Uint8List.fromList(utf8.encode('<!-- $asset -->')),
        ports: const [0],
        bindAddress: InternetAddress.loopbackIPv4,
      );
      await server.start(menu, () => (name: 'Sokha Café', khrPerUsd: 4100));
      client = HttpClient();
    });

    tearDown(() async {
      client.close(force: true);
      await server.stop();
    });

    Future<(int, String)> get(String path) async {
      final req = await client.getUrl(Uri.parse('${server.baseUrl}$path'));
      final res = await req.close();
      return (res.statusCode, await utf8.decodeStream(res));
    }

    Future<(int, dynamic)> rpc(String fn, Map<String, dynamic> body) async {
      final req =
          await client.postUrl(Uri.parse('${server.baseUrl}/rest/v1/rpc/$fn'));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
      final res = await req.close();
      return (res.statusCode, jsonDecode(await utf8.decodeStream(res)));
    }

    test('ready: the QR address is set automatically', () {
      expect(server.status, WifiMenuStatus.ready);
      expect(server.baseUrl, startsWith('http://127.0.0.1:'));
      expect(menu.wifiBaseUrl, server.baseUrl);
      expect(menu.qrReady, isTrue);
      final t = menu.tables.first;
      expect(OrderEngine.tableUrl(menu.linkSettings, t),
          '${server.baseUrl}/m/${menu.settings.shopId}?t=${t.qrToken}');
    });

    test('serves the customer page for menu and tracking links', () async {
      final t = menu.tables.first;
      var (code, body) =
          await get('/m/${menu.settings.shopId}?t=${t.qrToken}');
      expect(code, 200);
      expect(body, contains('web_menu/index.html'));
      (_, body) = await get('/o/abc');
      expect(body, contains('web_menu/index.html'));
      (_, body) = await get('/app.js');
      expect(body, contains('web_menu/app.js'));
      (_, body) = await get('/config.js');
      expect(body, contains('window.location.origin'));
      (code, _) = await get('/pubspec.yaml');
      expect(code, 404);
      (code, _) = await get('/img/not-an-item');
      expect(code, 404);
    });

    test('a customer orders over the network and staff see it', () async {
      final t = menu.tables.first;
      final (code, menuJson) = await rpc('get_public_menu',
          {'p_public_id': menu.settings.shopId, 'p_table_token': t.qrToken});
      expect(code, 200);
      expect(menuJson['table']['name'], t.name);

      final (c2, receipt) =
          await rpc('place_order', orderBody(menu, token: t.qrToken));
      expect(c2, 200);
      expect(receipt['number'], 1);
      expect(menu.newOrderCount, 1);
      expect(menu.orders.single.tableName, t.name);

      final (c3, err) = await rpc('place_order',
          orderBody(menu, token: 'forged', key: 'anotherCheckoutKey01'));
      expect(c3, 400);
      expect(err, {'message': 'kbi:tableInvalid'});
    });

    test('no Wi-Fi: no QR address, and it recovers on retry', () async {
      String? ip;
      final s = WifiMenuServer(
        findAddress: () async => ip,
        ports: const [0],
        bindAddress: InternetAddress.loopbackIPv4,
      );
      final m = sampleMenu();
      await s.start(m, () => (name: 'x', khrPerUsd: 4000));
      expect(s.status, WifiMenuStatus.noWifi);
      expect(m.qrReady, isFalse);

      ip = '127.0.0.1';
      await s.start(m, () => (name: 'x', khrPerUsd: 4000));
      expect(s.status, WifiMenuStatus.ready);
      expect(m.qrReady, isTrue);
      await s.stop();
      expect(m.qrReady, isFalse);
    });
  });

  group('Wi-Fi address detection', () {
    test('Wi-Fi and hotspot first; mobile data and VPN never', () {
      expect(WifiMenuServer.interfaceRank('en0'), 0);
      expect(WifiMenuServer.interfaceRank('wlan0'), 0);
      expect(WifiMenuServer.interfaceRank('bridge100'), 1);
      expect(WifiMenuServer.interfaceRank('ap0'), 1);
      expect(WifiMenuServer.interfaceRank('pdp_ip0'), isNull);
      expect(WifiMenuServer.interfaceRank('rmnet_data0'), isNull);
      expect(WifiMenuServer.interfaceRank('utun3'), isNull);
      expect(WifiMenuServer.interfaceRank('tun0'), isNull);
    });

    test('only private addresses', () {
      expect(WifiMenuServer.isPrivateIPv4('192.168.1.23'), isTrue);
      expect(WifiMenuServer.isPrivateIPv4('10.0.0.5'), isTrue);
      expect(WifiMenuServer.isPrivateIPv4('172.20.10.1'), isTrue);
      expect(WifiMenuServer.isPrivateIPv4('172.32.0.1'), isFalse);
      expect(WifiMenuServer.isPrivateIPv4('8.8.8.8'), isFalse);
      expect(WifiMenuServer.isPrivateIPv4('nonsense'), isFalse);
    });
  });

  test('an old hand-typed Wi-Fi address is ignored (it goes stale)', () {
    final m = sampleMenu();
    m.setPublicBaseUrl('http://192.168.1.51:4000');
    expect(m.qrReady, isFalse);
    m.setWifiBaseUrl('http://192.168.1.77:8080');
    expect(m.linkSettings.publicBaseUrl, 'http://192.168.1.77:8080');
  });
}
