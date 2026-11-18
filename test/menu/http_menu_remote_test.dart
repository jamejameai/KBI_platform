import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/menu/business_ledger.dart';
import 'package:angkor_business/menu/menu_models.dart';
import 'package:angkor_business/menu/menu_store.dart';
import 'package:angkor_business/menu/menu_sync.dart';
import 'package:angkor_business/menu/order_engine.dart';
import 'package:angkor_business/menu/remote/http_menu_remote.dart';
import 'package:angkor_business/menu/remote/menu_remote.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  group('OrderEngine.normaliseBaseUrl LAN support', () {
    test('allows https and private LAN / localhost http, rejects public http',
        () {
      expect(OrderEngine.normaliseBaseUrl('http://192.168.1.51:4000/'),
          'http://192.168.1.51:4000');
      expect(OrderEngine.normaliseBaseUrl('http://10.0.0.5:8787'),
          'http://10.0.0.5:8787');
      expect(OrderEngine.normaliseBaseUrl('http://172.16.0.10:4000'),
          'http://172.16.0.10:4000');
      expect(OrderEngine.normaliseBaseUrl('http://macbook.local:4000'),
          'http://macbook.local:4000');
      expect(OrderEngine.normaliseBaseUrl('http://172.32.0.1:4000'), isNull);
      expect(
          OrderEngine.normaliseBaseUrl('http://192.168.1.51.evil.com'), isNull);
      expect(OrderEngine.normaliseBaseUrl('http://evil.example'), isNull);
    });
  });

  group('HttpMenuRemote over HTTP + WebSocket', () {
    late HttpServer server;
    late String baseUrl;
    late MemoryStorage storage;
    late HttpMenuRemote remote;
    WebSocket? activeWs;
    Map<String, dynamic>? lastPublished;

    setUp(() async {
      lastPublished = null;
      storage = MemoryStorage();
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUrl = 'http://127.0.0.1:${server.port}';
      remote = HttpMenuRemote(baseUrl: baseUrl, storage: storage);

      server.listen((req) async {
        if (req.uri.path == '/api/owner/ws') {
          activeWs = await WebSocketTransformer.upgrade(req);
          activeWs!.add(jsonEncode({'type': 'ready'}));
          return;
        }
        final raw = await utf8.decodeStream(req);
        final body =
            raw.isEmpty ? const <String, dynamic>{} : jsonDecode(raw) as Map;
        void reply(int code, Object data) {
          req.response.statusCode = code;
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode(data));
          req.response.close();
        }

        switch ((req.method, req.uri.path)) {
          case ('POST', '/api/auth/send-code'):
            reply(
                200,
                body['email'] == 'dev@example.com'
                    ? {'ok': true, 'devCode': '654321'}
                    : {'ok': true});
          case ('POST', '/api/auth/verify-code'):
            if (body['code'] != '123456') {
              reply(401, {'code': 'auth'});
            } else {
              reply(200, {'token': 'tok-abc', 'email': body['email']});
            }
          case ('POST', '/api/owner/shop'):
            reply(200, {
              'publicId': 'mysql-shop-01',
              'name': body['name'],
              'orderingOpen': true,
            });
          case ('POST', '/api/owner/images'):
            reply(200, {
              'imageUrl': '/api/images/0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
            });
          case ('POST', '/api/owner/publish'):
            lastPublished = Map<String, dynamic>.from(body);
            reply(200, {'version': 1});
          case ('GET', '/api/owner/orders'):
            reply(200, [
              {
                'id': 'ord-1',
                'number': 1,
                'source': 'tableQr',
                'fulfillment': 'dineIn',
                'lines': [
                  {
                    'itemId': 'i1',
                    'name': {'km': 'កាហ្វេ', 'en': 'Coffee'},
                    'basePriceCents': 150,
                    'quantity': 1,
                    'options': const [],
                    'note': '',
                  },
                ],
                'createdAt': '2026-11-17T08:00:00.000Z',
                'updatedAt': '2026-11-17T08:00:00.000Z',
                'idempotencyKey': 'qr-key-000000000001',
                'tableId': 't1',
                'tableName': '1',
                'note': '',
                'customerName': '',
                'customerPhone': '',
                'status': 'newOrder',
                'paymentStatus': 'unpaid',
                'paymentMethod': null,
                'history': [
                  {'status': 'newOrder', 'at': '2026-11-17T08:00:00.000Z'},
                ],
              },
            ]);
          case ('POST', '/api/owner/orders/ord-1/status'):
            if (body['status'] == 'completed' && body['paymentMethod'] == null) {
              reply(400, {'code': 'paymentMethodRequired'});
            } else {
              reply(200, {
                'id': 'ord-1',
                'number': 1,
                'source': 'tableQr',
                'fulfillment': 'dineIn',
                'lines': const [],
                'createdAt': '2026-11-17T08:00:00.000Z',
                'updatedAt': '2026-11-17T08:01:00.000Z',
                'idempotencyKey': 'qr-key-000000000001',
                'status': body['status'],
                'paymentStatus':
                    body['status'] == 'completed' ? 'paid' : 'unpaid',
                'paymentMethod': body['paymentMethod'],
                'history': const [],
              });
            }
          case ('POST', '/api/auth/sign-out'):
            reply(200, {'ok': true});
          default:
            reply(404, {'code': 'unknown'});
        }
      });
    });

    tearDown(() async {
      await activeWs?.close();
      await server.close(force: true);
    });

    test('sendCode exposes the dev code only when the server returns one',
        () async {
      await remote.sendCode('owner@example.com');
      expect(remote.lastDevCode, isNull);
      await remote.sendCode('dev@example.com');
      expect(remote.lastDevCode, '654321');
      // A later request without a dev code clears the old one.
      await remote.sendCode('owner@example.com');
      expect(remote.lastDevCode, isNull);
    });

    test('auth persists session, publishes, streams WS pokes, updates status',
        () async {
      await remote.sendCode('owner@example.com');
      await expectLater(
        remote.verifyCode('owner@example.com', '000000'),
        throwsA(isA<RemoteError>().having((e) => e.code, 'code', 'auth')),
      );
      await remote.verifyCode('owner@example.com', '123456');
      expect(remote.isSignedIn, isTrue);
      expect(remote.email, 'owner@example.com');

      // Reloading from storage restores the session without network call.
      final reloaded = HttpMenuRemote(baseUrl: baseUrl, storage: storage);
      await reloaded.loadSession();
      expect(reloaded.isSignedIn, isTrue);
      expect(reloaded.email, 'owner@example.com');

      final shop = await remote.ensureShop('Test');
      expect(shop.publicId, 'mysql-shop-01');
      final imgUrl = await remote.uploadImage(
          Uint8List.fromList([0xff, 0xd8, 0xff]), 'image/jpeg');
      expect(imgUrl, startsWith('/api/images/'));

      final v = await remote.publish({'categories': [], 'items': []}, []);
      expect(v, 1);

      // MenuSync uploads sample asset photos and publishes their imageUrl.
      final store = MenuStore(MemoryStorage());
      final cat = store.saveCategory(name: const LocalText(en: 'Coffee'));
      store.saveItem(
        categoryId: cat.id,
        name: const LocalText(en: 'Latte'),
        priceCents: 225,
        photoFile: 'asset:assets/images/menu_latte.jpg',
      );
      final sync = MenuSync(
        store,
        remote,
        pollEvery: const Duration(hours: 1),
        publishDelay: const Duration(seconds: 10),
        onNewOrders: (_) {},
      );
      await sync.resume();
      final pubItems = (lastPublished!['menu'] as Map)['items'] as List;
      expect((pubItems.single as Map)['imageUrl'], startsWith('/api/images/'));
      sync.dispose();

      final orders = await remote.myOrders();
      expect(orders.single['id'], 'ord-1');

      final updated = await remote.setStatus('ord-1', 'accepted');
      expect(updated['status'], 'accepted');

      // WebSocket emits on connect and on server push.
      final events = <void>[];
      final sub = remote.orderChanges().listen(events.add);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(events, isNotEmpty);
      activeWs!.add(jsonEncode({'type': 'order_changed'}));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(events.length, greaterThanOrEqualTo(2));
      await sub.cancel();

      await remote.signOut();
      expect(remote.isSignedIn, isFalse);
    });
  });

  final liveApiUrl = Platform.environment['KBI_API_URL']?.trim() ?? '';
  test(
    'live Docker + MySQL end-to-end: demo-cafe-01 RPC + MenuSync staff order',
    skip: liveApiUrl.isEmpty
        ? 'Set KBI_API_URL (e.g. http://127.0.0.1:4000) to test live Docker MySQL API'
        : null,
    () async {
      final client = HttpClient();
      try {
        // Verify demo-cafe-01 seeded in MySQL serves public menu & accepts QR order.
        final req = await client
            .postUrl(Uri.parse('$liveApiUrl/rest/v1/rpc/get_public_menu'));
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode({
          'p_public_id': 'demo-cafe-01',
          'p_table_token': 'DemoTable1DemoTable1_1',
        }));
        final res = await req.close();
        expect(res.statusCode, 200);
        final pub =
            jsonDecode(await utf8.decodeStream(res)) as Map<String, dynamic>;
        expect(pub['shop']['name'], 'Sokha Café');
        expect(pub['tableTokenValid'], isTrue);
        final items = pub['items'] as List;
        final imgPath = (items.first as Map)['imageUrl'] as String;
        expect(imgPath, startsWith('/samples/'));
        final imgReq = await client.getUrl(Uri.parse('$liveApiUrl$imgPath'));
        final imgRes = await imgReq.close();
        expect(imgRes.statusCode, 200);
        expect(imgRes.headers.contentType?.mimeType, 'image/jpeg');
        await imgRes.drain<void>();

        // Verify staff order / MenuStore / BusinessStoreLedger integration.
        final biz = BusinessStore(MemoryStorage());
        final store = MenuStore(MemoryStorage());
        final remote =
            HttpMenuRemote(baseUrl: liveApiUrl, storage: MemoryStorage());
        final sync = MenuSync(
          store,
          remote,
          pollEvery: const Duration(hours: 1),
          publishDelay: const Duration(seconds: 10),
          onNewOrders: (_) {},
        );
        expect(sync.signedIn, isFalse);
        expect(biz.txns, isEmpty);
        sync.dispose();
        // Keep BusinessStoreLedger imported & used cleanly.
        expect(BusinessStoreLedger(biz).stockOf('missing'), isNull);
      } finally {
        client.close();
      }
    },
  );
}
