import 'dart:math';

import 'package:angkor_business/menu/menu_models.dart';
import 'package:angkor_business/menu/order_engine.dart';
import 'package:flutter_test/flutter_test.dart';

class _Catalog implements MenuCatalog {
  _Catalog(this.items, this.categories, [this.tables = const []]);
  final List<MenuItem> items;
  final List<MenuCategory> categories;
  final List<DiningTable> tables;

  @override
  MenuItem? itemById(String id) => items.where((i) => i.id == id).firstOrNull;
  @override
  MenuCategory? categoryById(String id) =>
      categories.where((c) => c.id == id).firstOrNull;
  @override
  DiningTable? tableById(String id) =>
      tables.where((t) => t.id == id).firstOrNull;
  @override
  DiningTable? tableByToken(String token) =>
      tables.where((t) => t.qrToken == token).firstOrNull;
}

Matcher throwsCode(OrderError code) =>
    throwsA(isA<OrderException>().having((e) => e.code, 'code', code));

void main() {
  const cat = MenuCategory(id: 'c1', name: LocalText(en: 'Drinks'));
  const sugar = OptionGroup(
    id: 'sugar',
    name: LocalText(en: 'Sugar'),
    minSelect: 1,
    choices: [
      OptionChoice(id: 's0', name: LocalText(en: '0%')),
      OptionChoice(id: 's100', name: LocalText(en: '100%')),
    ],
  );
  const extras = OptionGroup(
    id: 'extras',
    name: LocalText(en: 'Extras'),
    maxSelect: 2,
    choices: [
      OptionChoice(id: 'shot', name: LocalText(en: 'Shot'), priceDeltaCents: 50),
      OptionChoice(id: 'milk', name: LocalText(en: 'Milk'), priceDeltaCents: 25),
      OptionChoice(
          id: 'cream',
          name: LocalText(en: 'Cream'),
          priceDeltaCents: 75,
          available: false),
    ],
  );
  const latte = MenuItem(
    id: 'latte',
    categoryId: 'c1',
    name: LocalText(km: 'ឡាតេ', en: 'Latte'),
    priceCents: 225,
    groups: [sugar, extras],
  );
  final menu = _Catalog([
    latte,
    const MenuItem(
        id: 'soldout',
        categoryId: 'c1',
        name: LocalText(en: 'Mocha'),
        priceCents: 250,
        available: false),
    const MenuItem(
        id: 'draft',
        categoryId: 'c1',
        name: LocalText(en: 'Draft'),
        priceCents: 100,
        published: false),
  ], [
    cat
  ]);

  LineRequest req(Map<String, List<String>> choices, {int qty = 1}) =>
      LineRequest(itemId: 'latte', quantity: qty, choices: choices);

  group('priceLine', () {
    test('adds option prices to the menu price', () {
      final line = OrderEngine.priceLine(
          menu,
          req({
            'sugar': ['s0'],
            'extras': ['shot', 'milk'],
          }, qty: 2));
      expect(line.unitPriceCents, 300);
      expect(line.totalCents, 600);
      expect(line.options.map((o) => o.choiceName.en), ['0%', 'Shot', 'Milk']);
      expect(line.name.km, 'ឡាតេ');
    });

    test('required group must be chosen', () {
      expect(() => OrderEngine.priceLine(menu, req({})),
          throwsCode(OrderError.optionMissing));
    });

    test('too many choices, unknown, duplicate or unavailable choices', () {
      expect(
          () => OrderEngine.priceLine(
              menu,
              req({
                'sugar': ['s0', 's100']
              })),
          throwsCode(OrderError.tooManyOptions));
      expect(
          () => OrderEngine.priceLine(
              menu,
              req({
                'sugar': ['s50']
              })),
          throwsCode(OrderError.optionInvalid));
      expect(
          () => OrderEngine.priceLine(
              menu,
              req({
                'sugar': ['s0'],
                'extras': ['shot', 'shot'],
              })),
          throwsCode(OrderError.optionInvalid));
      expect(
          () => OrderEngine.priceLine(
              menu,
              req({
                'sugar': ['s0'],
                'extras': ['cream'],
              })),
          throwsCode(OrderError.optionUnavailable));
      expect(
          () => OrderEngine.priceLine(
              menu,
              req({
                'sugar': ['s0'],
                'hack': ['x'],
              })),
          throwsCode(OrderError.optionInvalid));
    });

    test('quantity limits', () {
      final ok = {
        'sugar': ['s0']
      };
      expect(() => OrderEngine.priceLine(menu, req(ok, qty: 0)),
          throwsCode(OrderError.invalidQuantity));
      expect(() => OrderEngine.priceLine(menu, req(ok, qty: -3)),
          throwsCode(OrderError.invalidQuantity));
      expect(() => OrderEngine.priceLine(menu, req(ok, qty: 100)),
          throwsCode(OrderError.invalidQuantity));
    });

    test('sold out, hidden and unknown items cannot be ordered', () {
      expect(
          () => OrderEngine.priceLine(
              menu, const LineRequest(itemId: 'soldout', quantity: 1)),
          throwsCode(OrderError.itemUnavailable));
      expect(
          () => OrderEngine.priceLine(
              menu, const LineRequest(itemId: 'draft', quantity: 1)),
          throwsCode(OrderError.itemNotFound));
      expect(
          () => OrderEngine.priceLine(
              menu, const LineRequest(itemId: 'ghost', quantity: 1)),
          throwsCode(OrderError.itemNotFound));
    });

    test('items in a hidden category cannot be ordered', () {
      final hidden = _Catalog([latte], [cat.copyWith(visible: false)]);
      expect(
          () => OrderEngine.priceLine(
              hidden,
              req({
                'sugar': ['s0']
              })),
          throwsCode(OrderError.itemNotFound));
    });
  });

  group('validate', () {
    const settings = MenuSettings(shopId: 'shop');
    final t = DateTime(2026, 11, 17, 12);
    const table = DiningTable(id: 't1', name: '1', qrToken: 'secret-token-1');
    final withTable = _Catalog(menu.items, menu.categories, [table]);
    final line = req({
      'sugar': ['s0']
    });

    ({List<OrderLine> lines, DiningTable? table}) run(OrderRequest r,
            {MenuSettings s = settings, List<DateTime> recent = const []}) =>
        OrderEngine.validate(
            menu: withTable,
            settings: s,
            request: r,
            now: t,
            recentQrOrdersForTable: (_) => recent);

    test('online orders may not claim a table', () {
      expect(
          () => run(OrderRequest(
              source: OrderSource.online,
              fulfillment: Fulfillment.takeaway,
              idempotencyKey: 'aaaaaaaaaaaaaaaa',
              tableId: 't1',
              lines: [line])),
          throwsCode(OrderError.tableInvalid));
    });

    test('QR orders ignore a client-chosen table id', () {
      final v = run(OrderRequest(
          source: OrderSource.tableQr,
          fulfillment: Fulfillment.dineIn,
          idempotencyKey: 'aaaaaaaaaaaaaaaa',
          tableToken: 'secret-token-1',
          tableId: 'some-other-table',
          lines: [line]));
      expect(v.table!.id, 't1');
      expect(
          () => run(OrderRequest(
              source: OrderSource.tableQr,
              fulfillment: Fulfillment.dineIn,
              idempotencyKey: 'aaaaaaaaaaaaaaaa',
              tableId: 't1',
              lines: [line])),
          throwsCode(OrderError.tableRequired));
    });

    test('rate limit counts only orders inside the window', () {
      OrderRequest r() => OrderRequest(
          source: OrderSource.tableQr,
          fulfillment: Fulfillment.dineIn,
          idempotencyKey: 'aaaaaaaaaaaaaaaa',
          tableToken: 'secret-token-1',
          lines: [line]);
      final old = List.filled(10, t.subtract(const Duration(minutes: 30)));
      run(r(), recent: old);
      final fresh = List.filled(5, t.subtract(const Duration(minutes: 2)));
      expect(() => run(r(), recent: fresh), throwsCode(OrderError.rateLimited));
    });

    test('rejects empty orders, bad keys and long notes', () {
      expect(
          () => run(const OrderRequest(
              source: OrderSource.staff,
              fulfillment: Fulfillment.takeaway,
              idempotencyKey: 'aaaaaaaaaaaaaaaa',
              lines: [])),
          throwsCode(OrderError.emptyOrder));
      expect(
          () => run(OrderRequest(
              source: OrderSource.staff,
              fulfillment: Fulfillment.takeaway,
              idempotencyKey: 'short',
              lines: [line])),
          throwsCode(OrderError.invalidKey));
      expect(
          () => run(OrderRequest(
              source: OrderSource.staff,
              fulfillment: Fulfillment.takeaway,
              idempotencyKey: 'aaaaaaaaaaaaaaaa',
              note: 'x' * 201,
              lines: [line])),
          throwsCode(OrderError.noteTooLong));
      expect(
          () => run(OrderRequest(
              source: OrderSource.staff,
              fulfillment: Fulfillment.takeaway,
              idempotencyKey: 'aaaaaaaaaaaaaaaa',
              lines: List.filled(51, line))),
          throwsCode(OrderError.tooManyLines));
    });
  });

  group('status rules', () {
    test('allowed and forbidden transitions', () {
      bool can(OrderStatus a, OrderStatus b, [Fulfillment f = Fulfillment.dineIn]) =>
          OrderEngine.canTransition(a, b, fulfillment: f);
      expect(can(OrderStatus.newOrder, OrderStatus.accepted), isTrue);
      expect(can(OrderStatus.newOrder, OrderStatus.completed), isFalse);
      expect(can(OrderStatus.accepted, OrderStatus.ready), isTrue);
      expect(can(OrderStatus.ready, OrderStatus.served), isTrue);
      expect(can(OrderStatus.ready, OrderStatus.served, Fulfillment.takeaway),
          isFalse);
      expect(can(OrderStatus.served, OrderStatus.cancelled), isFalse);
      for (final end in [
        OrderStatus.completed,
        OrderStatus.rejected,
        OrderStatus.cancelled
      ]) {
        for (final to in OrderStatus.values) {
          expect(can(end, to), isFalse, reason: '$end → $to');
        }
      }
    });

    test('primary next step', () {
      expect(OrderEngine.primaryNext(OrderStatus.ready, Fulfillment.dineIn),
          OrderStatus.served);
      expect(OrderEngine.primaryNext(OrderStatus.ready, Fulfillment.takeaway),
          OrderStatus.completed);
      expect(
          OrderEngine.primaryNext(OrderStatus.completed, Fulfillment.dineIn),
          isNull);
    });
  });

  group('QR links', () {
    test('tokens are 128-bit, url-safe and unique', () {
      final tokens = {for (var i = 0; i < 500; i++) OrderEngine.newToken()};
      expect(tokens.length, 500);
      for (final t in tokens) {
        expect(t, matches(RegExp(r'^[A-Za-z0-9_-]{22}$')));
      }
      expect(OrderEngine.newToken(Random(1)), OrderEngine.newToken(Random(1)));
    });

    test('url only when an https address is set', () {
      const table = DiningTable(id: 't', name: '1', qrToken: 'abc_DEF-123');
      expect(OrderEngine.tableUrl(const MenuSettings(shopId: 's1'), table),
          isNull);
      expect(
          OrderEngine.tableUrl(
              const MenuSettings(shopId: 's1', publicBaseUrl: 'https://kbi.app/'),
              table),
          'https://kbi.app/m/s1?t=abc_DEF-123');
      expect(OrderEngine.normaliseBaseUrl('http://kbi.app'), isNull);
      expect(OrderEngine.normaliseBaseUrl('http://localhost:8080'),
          'http://localhost:8080');
      expect(OrderEngine.normaliseBaseUrl('https://kbi.app?x=1'), isNull);
      expect(OrderEngine.normaliseBaseUrl('javascript:alert(1)'), isNull);
    });

    test('address typed without http(s):// still works', () {
      expect(OrderEngine.normaliseBaseUrl('192.168.1.51:4000'),
          'http://192.168.1.51:4000');
      expect(OrderEngine.normaliseBaseUrl(' 192.168.1.51:4000/ '),
          'http://192.168.1.51:4000');
      expect(OrderEngine.normaliseBaseUrl('localhost:4000'),
          'http://localhost:4000');
      expect(OrderEngine.normaliseBaseUrl('macbook.local:4000'),
          'http://macbook.local:4000');
      expect(OrderEngine.normaliseBaseUrl('menu.kbi.app'),
          'https://menu.kbi.app');
      // Still rejected: unsafe schemes, queries, junk.
      expect(OrderEngine.normaliseBaseUrl('javascript:alert(1)'), isNull);
      expect(OrderEngine.normaliseBaseUrl('192.168.1.51:4000?x=1'), isNull);
      expect(OrderEngine.normaliseBaseUrl('not a url'), isNull);
      expect(OrderEngine.normaliseBaseUrl('ftp://192.168.1.51'), isNull);
    });
  });
}
