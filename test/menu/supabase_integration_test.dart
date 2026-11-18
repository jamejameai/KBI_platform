import 'dart:io';
import 'dart:math';

import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/menu/business_ledger.dart';
import 'package:angkor_business/menu/menu_models.dart';
import 'package:angkor_business/menu/menu_store.dart';
import 'package:angkor_business/menu/menu_sync.dart';
import 'package:angkor_business/menu/remote/menu_remote.dart';
import 'package:angkor_business/menu/remote/supabase_menu_remote.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String _env(String name, String fallback) {
  final v = Platform.environment[name]?.trim() ?? '';
  return v.isNotEmpty ? v : fallback;
}

void main() {
  final url = _env('SUPABASE_URL', RemoteConfig.url);
  final anonKey = _env('SUPABASE_ANON_KEY', RemoteConfig.anonKey);
  final skipReason = (url.isEmpty || anonKey.isEmpty)
      ? 'Set SUPABASE_URL and SUPABASE_ANON_KEY to run against local Supabase'
      : null;

  test(
    'owner publishes menu, anon places QR order, owner imports and completes it',
    skip: skipReason,
    () async {
      final ownerClient = SupabaseClient(
        url,
        anonKey,
        authOptions: const AuthClientOptions(
          autoRefreshToken: false,
          authFlowType: AuthFlowType.implicit,
        ),
      );
      final anonClient = SupabaseClient(
        url,
        anonKey,
        authOptions: const AuthClientOptions(
          autoRefreshToken: false,
          authFlowType: AuthFlowType.implicit,
        ),
      );
      final biz = BusinessStore(MemoryStorage());
      final stockWater = biz.saveProduct(
        name: 'Bottled water',
        unit: 'bottle',
        stock: 10,
        lowStockAt: 2,
        priceCents: 50,
        costCents: 25,
      );
      final store = MenuStore(MemoryStorage(), random: Random(42));
      final drinks =
          store.saveCategory(name: const LocalText(km: 'ភេសជ្ជៈ', en: 'Drinks'));
      final water = store.saveItem(
        categoryId: drinks.id,
        name: const LocalText(km: 'ទឹកសុទ្ធ', en: 'Water'),
        priceCents: 75,
        photoFile: 'local-photo.jpg',
        productId: stockWater.id,
      );
      final table = store.addTable(name: '1');

      final alerts = <int>[];
      final remote = SupabaseMenuRemote(ownerClient);
      final sync = MenuSync(
        store,
        remote,
        pollEvery: const Duration(hours: 1),
        publishDelay: const Duration(seconds: 10),
        onNewOrders: alerts.add,
      )..shopNameHint = 'Integration Test Café';

      try {
        final email =
            'kbi-integ-${DateTime.now().microsecondsSinceEpoch}@example.com';
        final auth = await ownerClient.auth.signUp(
          email: email,
          password: 'TestPassword123!',
        );
        expect(auth.session, isNotNull);

        await sync.resume();
        expect(sync.signedIn, isTrue);
        expect(sync.menuPublished, isTrue);
        final publicId = store.settings.shopId;
        expect(publicId, sync.shop!.publicId);

        // Anon fetches the public menu (local photoFile & productId stripped).
        final pub = await anonClient.rpc('get_public_menu', params: {
          'p_public_id': publicId,
          'p_table_token': table.qrToken,
        }) as Map<String, dynamic>;
        expect(pub['tableTokenValid'], isTrue);
        expect((pub['table'] as Map)['name'], '1');
        final pubItem = (pub['items'] as List).single as Map;
        expect(pubItem.containsKey('photoFile'), isFalse);
        expect(pubItem.containsKey('productId'), isFalse);

        // Anon places a QR order; tampered price fields must be ignored.
        final receipt = await anonClient.rpc('place_order', params: {
          'p_public_id': publicId,
          'p_idempotency_key':
              'integ-qr-${DateTime.now().microsecondsSinceEpoch}',
          'p_lines': [
            {
              'itemId': water.id,
              'quantity': 2,
              'choices': const <String, List<String>>{},
              'note': 'cold',
              'priceCents': 1,
              'totalCents': 1,
            },
          ],
          'p_table_token': table.qrToken,
        }) as Map<String, dynamic>;
        expect(receipt['totalCents'], 150);
        expect(receipt['duplicate'], isFalse);
        final trackingToken = receipt['trackingToken'] as String;

        // Owner pulls the order through my_orders.
        await sync.refresh();
        expect(alerts, [1]);
        expect(store.orders, hasLength(1));
        final imported = store.orders.single;
        expect(imported.isRemote, isTrue);
        expect(imported.source, OrderSource.tableQr);
        expect(imported.tableName, '1');
        expect(imported.totalCents, 150);

        // Owner advances and completes the order with real BusinessStoreLedger.
        var cur = await sync.setStatus(imported, OrderStatus.accepted);
        cur = await sync.setStatus(cur, OrderStatus.preparing);
        cur = await sync.setStatus(cur, OrderStatus.ready);
        cur = await sync.setStatus(cur, OrderStatus.served);
        cur = await sync.complete(
          cur,
          ledger: BusinessStoreLedger(biz),
          method: PaymentMethod.cash,
          saleNote: 'Menu order ${cur.ticket}',
        );
        expect(cur.status, OrderStatus.completed);
        expect(biz.productById(stockWater.id)!.stock, 8);
        expect(biz.txns.single.amountCents, 150);

        // Customer tracking endpoint reflects completion.
        final status = await anonClient.rpc('get_order_status', params: {
          'p_tracking_token': trackingToken,
        }) as Map<String, dynamic>;
        expect(status['status'], 'completed');
      } finally {
        sync.dispose();
        await ownerClient.dispose();
        await anonClient.dispose();
      }
    },
  );
}
