import 'dart:convert';
import 'dart:math';

import 'package:angkor_business/data/models.dart';
import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/menu/business_ledger.dart';
import 'package:angkor_business/menu/menu_models.dart';
import 'package:angkor_business/menu/menu_store.dart';
import 'package:angkor_business/menu/order_engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fake ledger that records calls and can be told to fail.
class FakeLedger implements SalesLedger {
  final stock = <String, int>{};
  final sales =
      <String, ({String? productId, int qty, int cents, String note})>{};
  int _n = 0;
  bool failOnRecordSale = false;

  @override
  int? stockOf(String productId) => stock[productId];

  @override
  String sellLinked(String productId, int qty, int totalCents) {
    final s = stock[productId]!;
    if (qty > s) throw StateError('Not enough stock');
    stock[productId] = s - qty;
    final id = 'f${_n++}';
    sales[id] = (productId: productId, qty: qty, cents: totalCents, note: '');
    return id;
  }

  @override
  String recordSale(int totalCents, String note) {
    if (failOnRecordSale) throw StateError('disk full');
    final id = 'f${_n++}';
    sales[id] = (productId: null, qty: 0, cents: totalCents, note: note);
    return id;
  }

  @override
  void reverse(String txnId) {
    final s = sales.remove(txnId);
    if (s?.productId != null) {
      stock[s!.productId!] = stock[s.productId!]! + s.qty;
    }
  }
}

String key([int i = 0]) => 'checkout-key-000000$i';

void main() {
  late DateTime clock;
  late MenuStore store;
  late MemoryStorage storage;
  late MenuCategory drinks;
  late MenuItem coffee;
  late OptionGroup size;

  setUp(() {
    clock = DateTime(2026, 11, 17, 9, 0);
    storage = MemoryStorage();
    store = MenuStore(storage, clock: () => clock, random: Random(7));
    drinks =
        store.saveCategory(name: const LocalText(km: 'ភេសជ្ជៈ', en: 'Drinks'));
    size = store.sizeGroup();
    coffee = store.saveItem(
      categoryId: drinks.id,
      name: const LocalText(km: 'កាហ្វេ', en: 'Coffee'),
      priceCents: 150,
      groups: [size],
    );
  });

  LineRequest coffeeLine({int qty = 1, int sizeIndex = 2}) => LineRequest(
        itemId: coffee.id,
        quantity: qty,
        choices: {
          size.id: [size.choices[sizeIndex].id]
        },
      );

  group('menu management', () {
    test('category and item validation', () {
      expect(() => store.saveCategory(name: const LocalText()),
          throwsArgumentError);
      expect(
          () => store.saveItem(
              categoryId: 'nope',
              name: const LocalText(en: 'X'),
              priceCents: 100),
          throwsArgumentError);
      expect(
          () => store.saveItem(
              categoryId: drinks.id,
              name: const LocalText(en: 'X'),
              priceCents: -1),
          throwsArgumentError);
    });

    test('option groups are validated', () {
      OptionGroup g({int min = 0, int maxS = 1, int delta = 0}) => OptionGroup(
            id: 'g',
            name: const LocalText(en: 'G'),
            minSelect: min,
            maxSelect: maxS,
            choices: [
              OptionChoice(
                  id: 'c',
                  name: const LocalText(en: 'C'),
                  priceDeltaCents: delta)
            ],
          );
      expect(() => MenuStore.validateGroups([g(min: 2, maxS: 1)]),
          throwsArgumentError);
      expect(() => MenuStore.validateGroups([g(min: 2, maxS: 2)]),
          throwsArgumentError); // only 1 choice
      expect(() => MenuStore.validateGroups([g(delta: -5)]),
          throwsArgumentError);
      expect(() => MenuStore.validateGroups([g(), g()]), throwsArgumentError);
      MenuStore.validateGroups([g()]);
    });

    test('non-empty category cannot be deleted', () {
      expect(() => store.deleteCategory(drinks.id), throwsStateError);
      store.deleteItem(coffee.id);
      store.deleteCategory(drinks.id);
      expect(store.categories, isEmpty);
    });

    test('duplicate is an unpublished draft with fresh option ids', () {
      final copy = store.duplicateItem(coffee.id);
      expect(copy.id, isNot(coffee.id));
      expect(copy.published, isFalse);
      expect(copy.groups.single.id, isNot(size.id));
      expect(copy.groups.single.choices.map((c) => c.id),
          isNot(contains(size.choices.first.id)));
      expect(store.items.length, 2);
    });

    test('customer view hides unpublished items and hidden categories', () {
      store.saveItem(
          categoryId: drinks.id,
          name: const LocalText(en: 'Secret'),
          priceCents: 100,
          published: false);
      expect(store.customerItemsIn(drinks.id).length, 1);
      store.setCategoryVisible(drinks.id, false);
      expect(store.customerCategories, isEmpty);
    });

    test('bulk tables continue numbering and get unique tokens', () {
      store.addTables(3, prefix: 'Table');
      store.addTables(2, prefix: 'Table');
      expect(store.tables.map((t) => t.name),
          ['Table 1', 'Table 2', 'Table 3', 'Table 4', 'Table 5']);
      expect(store.tables.map((t) => t.qrToken).toSet().length, 5);
    });

    test('bulk tables without a prefix are plain numbers that continue', () {
      store.addTables(2, prefix: '');
      store.addTables(2, prefix: ' ');
      expect(store.tables.map((t) => t.name), ['1', '2', '3', '4']);
    });

    test('public base url must be https', () {
      expect(() => store.setPublicBaseUrl('http://evil.example'),
          throwsArgumentError);
      store.setPublicBaseUrl('https://kbi.app/');
      expect(store.settings.publicBaseUrl, 'https://kbi.app');
      store.setPublicBaseUrl('');
      expect(store.settings.onlineConfigured, isFalse);
    });
  });

  group('ordering', () {
    test('staff order is priced from the menu and starts accepted', () {
      final r = store.submitOrder(OrderRequest(
        source: OrderSource.staff,
        fulfillment: Fulfillment.takeaway,
        idempotencyKey: key(),
        lines: [coffeeLine(qty: 2)], // Large = +50
      ));
      expect(r.duplicate, isFalse);
      expect(r.order.totalCents, 400);
      expect(r.order.status, OrderStatus.accepted);
      expect(r.order.number, 1);
      expect(r.order.ticket, '#001');
    });

    test('same idempotency key never creates a second order', () {
      OrderRequest req() => OrderRequest(
            source: OrderSource.staff,
            fulfillment: Fulfillment.takeaway,
            idempotencyKey: key(),
            lines: [coffeeLine()],
          );
      final a = store.submitOrder(req());
      final b = store.submitOrder(req());
      expect(b.duplicate, isTrue);
      expect(b.order.id, a.order.id);
      expect(store.orders.length, 1);
    });

    test('ticket numbers restart each day', () {
      for (var i = 0; i < 2; i++) {
        store.submitOrder(OrderRequest(
            source: OrderSource.staff,
            fulfillment: Fulfillment.takeaway,
            idempotencyKey: key(i),
            lines: [coffeeLine()]));
      }
      clock = clock.add(const Duration(days: 1));
      final r = store.submitOrder(OrderRequest(
          source: OrderSource.staff,
          fulfillment: Fulfillment.takeaway,
          idempotencyKey: key(9),
          lines: [coffeeLine()]));
      expect(r.order.number, 1);
    });

    test('QR orders: table comes from the token, rate-limited per table', () {
      final table = store.addTable(name: '5');
      OrderRequest qr(int i, {String? token}) => OrderRequest(
            source: OrderSource.tableQr,
            fulfillment: Fulfillment.takeaway, // ignored: QR is dine-in
            idempotencyKey: key(i),
            tableToken: token ?? table.qrToken,
            lines: [coffeeLine()],
          );
      final first = store.submitOrder(qr(0)).order;
      expect(first.tableId, table.id);
      expect(first.tableName, '5');
      expect(first.fulfillment, Fulfillment.dineIn);
      expect(first.status, OrderStatus.newOrder);

      expect(
          () => store.submitOrder(qr(1, token: 'forged-token')),
          throwsA(isA<OrderException>()
              .having((e) => e.code, 'code', OrderError.tableInvalid)));

      for (var i = 1; i < store.settings.maxQrOrdersPerTableWindow; i++) {
        store.submitOrder(qr(i));
      }
      expect(
          () => store.submitOrder(qr(50)),
          throwsA(isA<OrderException>()
              .having((e) => e.code, 'code', OrderError.rateLimited)));
      clock = clock.add(const Duration(minutes: 11));
      store.submitOrder(qr(51));
    });

    test('regenerated token invalidates the old QR code', () {
      final table = store.addTable(name: '1');
      final old = table.qrToken;
      store.regenerateToken(table.id);
      expect(
          () => store.submitOrder(OrderRequest(
              source: OrderSource.tableQr,
              fulfillment: Fulfillment.dineIn,
              idempotencyKey: key(),
              tableToken: old,
              lines: [coffeeLine()])),
          throwsA(isA<OrderException>()));
    });

    test('inactive table and paused ordering are refused', () {
      final table = store.addTable(name: '1');
      store.updateTable(table.id, active: false);
      expect(
          () => store.submitOrder(OrderRequest(
              source: OrderSource.tableQr,
              fulfillment: Fulfillment.dineIn,
              idempotencyKey: key(),
              tableToken: table.qrToken,
              lines: [coffeeLine()])),
          throwsA(isA<OrderException>()
              .having((e) => e.code, 'code', OrderError.tableInactive)));
      store.setOrderingOpen(false);
      expect(
          () => store.submitOrder(OrderRequest(
              source: OrderSource.staff,
              fulfillment: Fulfillment.takeaway,
              idempotencyKey: key(1),
              lines: [coffeeLine()])),
          throwsA(isA<OrderException>()
              .having((e) => e.code, 'code', OrderError.orderingClosed)));
    });

    test('later price changes do not change existing orders', () {
      final o = store
          .submitOrder(OrderRequest(
              source: OrderSource.staff,
              fulfillment: Fulfillment.takeaway,
              idempotencyKey: key(),
              lines: [coffeeLine(sizeIndex: 0)]))
          .order;
      store.saveItem(
          id: coffee.id,
          categoryId: drinks.id,
          name: coffee.name,
          priceCents: 999,
          groups: [size]);
      expect(store.orderById(o.id)!.totalCents, 150);
    });

    test('status changes follow the allowed flow only', () {
      final table = store.addTable(name: '2');
      final o = store
          .submitOrder(OrderRequest(
              source: OrderSource.tableQr,
              fulfillment: Fulfillment.dineIn,
              idempotencyKey: key(),
              tableToken: table.qrToken,
              lines: [coffeeLine()]))
          .order;
      expect(() => store.setStatus(o.id, OrderStatus.ready),
          throwsA(isA<OrderException>()));
      expect(() => store.setStatus(o.id, OrderStatus.completed),
          throwsArgumentError);
      store.setStatus(o.id, OrderStatus.accepted);
      store.setStatus(o.id, OrderStatus.preparing);
      store.setStatus(o.id, OrderStatus.ready);
      store.setStatus(o.id, OrderStatus.served);
      expect(() => store.setStatus(o.id, OrderStatus.cancelled),
          throwsA(isA<OrderException>()));
      expect(store.orderById(o.id)!.history.map((h) => h.status), [
        OrderStatus.newOrder,
        OrderStatus.accepted,
        OrderStatus.preparing,
        OrderStatus.ready,
        OrderStatus.served,
      ]);
    });

    test('rejected orders are closed and cannot be reopened', () {
      final table = store.addTable(name: '2');
      final o = store
          .submitOrder(OrderRequest(
              source: OrderSource.tableQr,
              fulfillment: Fulfillment.dineIn,
              idempotencyKey: key(),
              tableToken: table.qrToken,
              lines: [coffeeLine()]))
          .order;
      store.setStatus(o.id, OrderStatus.rejected);
      expect(store.openOrders, isEmpty);
      expect(() => store.setStatus(o.id, OrderStatus.accepted),
          throwsA(isA<OrderException>()));
    });
  });

  group('completing orders', () {
    late FakeLedger ledger;
    late MenuItem water;

    setUp(() {
      ledger = FakeLedger()..stock['p-water'] = 3;
      water = store.saveItem(
          categoryId: drinks.id,
          name: const LocalText(en: 'Water'),
          priceCents: 50,
          productId: 'p-water');
    });

    MenuOrder takeaway(List<LineRequest> lines) => store
        .submitOrder(OrderRequest(
            source: OrderSource.staff,
            fulfillment: Fulfillment.takeaway,
            idempotencyKey: key(),
            lines: lines))
        .order;

    MenuOrder readyOrder(List<LineRequest> lines) {
      final o = takeaway(lines);
      store.setStatus(o.id, OrderStatus.ready);
      return o;
    }

    test('records linked stock sales and one sale for the rest', () {
      final o = readyOrder([
        LineRequest(itemId: water.id, quantity: 2),
        coffeeLine(qty: 1), // 200
      ]);
      final done = store.completeOrder(o.id,
          ledger: ledger, method: PaymentMethod.cash, saleNote: 'Order #001');
      expect(done.status, OrderStatus.completed);
      expect(done.paymentStatus, PaymentStatus.paid);
      expect(done.saleTxnIds.length, 2);
      expect(ledger.stock['p-water'], 1);
      final cents = ledger.sales.values.map((s) => s.cents).toList()..sort();
      expect(cents, [100, 200]);
      expect(ledger.sales.values.map((s) => s.cents).reduce((a, b) => a + b),
          done.totalCents);
    });

    test('cannot complete twice or before the order is ready', () {
      final o = takeaway([coffeeLine()]);
      expect(
          () => store.completeOrder(o.id,
              ledger: ledger, method: PaymentMethod.cash, saleNote: ''),
          throwsA(isA<OrderException>()));
      store.setStatus(o.id, OrderStatus.ready);
      store.completeOrder(o.id,
          ledger: ledger, method: PaymentMethod.cash, saleNote: '');
      expect(
          () => store.completeOrder(o.id,
              ledger: ledger, method: PaymentMethod.cash, saleNote: ''),
          throwsA(isA<OrderException>()));
      expect(ledger.sales.length, 1);
    });

    test('stock shortfall needs confirmation and never goes negative', () {
      final o = readyOrder([LineRequest(itemId: water.id, quantity: 5)]);
      expect(
          store.stockShortfalls(store.orderById(o.id)!, ledger), ['p-water']);
      expect(
          () => store.completeOrder(o.id,
              ledger: ledger, method: PaymentMethod.cash, saleNote: 'x'),
          throwsA(isA<OrderException>()
              .having((e) => e.code, 'code', OrderError.notEnoughStock)));
      expect(store.orderById(o.id)!.status, OrderStatus.ready);

      store.completeOrder(o.id,
          ledger: ledger,
          method: PaymentMethod.cash,
          saleNote: 'x',
          allowStockShortfall: true);
      expect(ledger.stock['p-water'], 3); // unchanged
      expect(ledger.sales.values.single.cents, 250);
    });

    test('a failure half-way rolls back the ledger and keeps the order open',
        () {
      ledger.failOnRecordSale = true;
      final o = readyOrder([
        LineRequest(itemId: water.id, quantity: 1),
        coffeeLine(),
      ]);
      expect(
          () => store.completeOrder(o.id,
              ledger: ledger, method: PaymentMethod.cash, saleNote: 'x'),
          throwsStateError);
      expect(ledger.sales, isEmpty);
      expect(ledger.stock['p-water'], 3);
      expect(store.orderById(o.id)!.status, OrderStatus.ready);
    });
  });

  group('persistence', () {
    test('everything survives a reload', () async {
      final table = store.addTable(name: '7', area: 'Terrace');
      store.submitOrder(OrderRequest(
          source: OrderSource.tableQr,
          fulfillment: Fulfillment.dineIn,
          idempotencyKey: key(),
          tableToken: table.qrToken,
          note: 'No straw',
          lines: [coffeeLine(qty: 3)]));
      await store.flush();

      final again = await MenuStore.load(storage, clock: () => clock);
      expect(again.settings.shopId, store.settings.shopId);
      expect(again.categories.single.name.km, 'ភេសជ្ជៈ');
      expect(again.items.single.groups.single.choices.length, 3);
      expect(again.tables.single.area, 'Terrace');
      final o = again.orders.single;
      expect(o.totalCents, 600);
      expect(o.note, 'No straw');
      expect(o.lines.single.options.single.choiceName.en, 'Large');
      // Idempotency still works after reload.
      expect(
          again
              .submitOrder(OrderRequest(
                  source: OrderSource.tableQr,
                  fulfillment: Fulfillment.dineIn,
                  idempotencyKey: key(),
                  tableToken: table.qrToken,
                  lines: [coffeeLine()]))
              .duplicate,
          isTrue);
    });

    test('corrupt data is backed up, not lost', () async {
      final bad = MemoryStorage('{not json');
      final s = await MenuStore.load(bad);
      expect(bad.corrupt, '{not json');
      expect(s.items, isEmpty);
    });

    test('sample menu is a valid, orderable menu', () async {
      final s = MenuStore(MemoryStorage(), random: Random(1));
      s.loadSampleMenu();
      expect(s.customerCategories.length, 3);
      for (final item in s.items) {
        MenuStore.validateGroups(item.groups);
      }
      final latte = s.items.firstWhere((i) => i.name.en == 'Latte');
      final defaults = {
        for (final g in latte.groups)
          g.id: g.choices.where((c) => c.isDefault).map((c) => c.id).toList()
      };
      final r = s.submitOrder(OrderRequest(
          source: OrderSource.tableQr,
          fulfillment: Fulfillment.dineIn,
          idempotencyKey: key(),
          tableToken: s.tables.first.qrToken,
          lines: [
            LineRequest(itemId: latte.id, quantity: 1, choices: defaults)
          ]));
      expect(r.order.totalCents, 225);
      expect(() => s.loadSampleMenu(), throwsStateError);
      jsonEncode(r.order.toJson()); // serialisable
    });
  });

  group('with the real BusinessStore', () {
    test('completed order shows up as sales and lowers stock', () async {
      final biz = BusinessStore(MemoryStorage(), clock: () => clock);
      final p = biz.saveProduct(
          name: 'Water',
          unit: 'bottle',
          stock: 10,
          lowStockAt: 2,
          priceCents: 50,
          costCents: 30);
      final water = store.saveItem(
          categoryId: drinks.id,
          name: const LocalText(en: 'Water'),
          priceCents: 60, // menu price may differ from shelf price
          productId: p.id);
      final o = store
          .submitOrder(OrderRequest(
              source: OrderSource.staff,
              fulfillment: Fulfillment.takeaway,
              idempotencyKey: key(),
              lines: [
                LineRequest(itemId: water.id, quantity: 4),
                coffeeLine(),
              ]))
          .order;
      store.setStatus(o.id, OrderStatus.ready);
      store.completeOrder(o.id,
          ledger: BusinessStoreLedger(biz),
          method: PaymentMethod.cash,
          saleNote: 'Order #001');

      expect(biz.productById(p.id)!.stock, 6);
      final sales = biz.txns.where((t) => t.type == TxnType.sale).toList();
      expect(sales.fold<int>(0, (a, t) => a + t.amountCents), 240 + 200);
      expect(sales.any((t) => t.note == 'Order #001'), isTrue);
    });

    test('BusinessStoreLedger rejects non-positive sale amount', () async {
      final biz = BusinessStore(MemoryStorage(), clock: () => clock);
      final p = biz.saveProduct(
          name: 'Water',
          unit: 'bottle',
          stock: 10,
          lowStockAt: 2,
          priceCents: 50,
          costCents: 30);
      final ledger = BusinessStoreLedger(biz);
      expect(() => ledger.sellLinked(p.id, 1, 0), throwsArgumentError);
      expect(() => ledger.sellLinked(p.id, 1, -100), throwsArgumentError);
      expect(biz.productById(p.id)!.stock, 10);
    });
  });
}
