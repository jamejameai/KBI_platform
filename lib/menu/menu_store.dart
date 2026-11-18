import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/store.dart' show KeyValueStorage;
import 'menu_models.dart';
import 'menu_photos.dart';
import 'order_engine.dart';
import 'remote/menu_remote.dart' show RemoteConfig;

/// Where completed orders are written as sales. Implemented over the main
/// [BusinessStore] in `business_ledger.dart`; faked in tests.
abstract class SalesLedger {
  /// Units in stock for a product, or null if the product no longer exists.
  int? stockOf(String productId);

  /// Sells a stock product (lowers stock and records the sale).
  /// Returns the id of the sale record.
  String sellLinked(String productId, int qty, int totalCents);

  /// Records a sale that does not touch stock. Returns the record id.
  String recordSale(int totalCents, String note);

  /// Removes a sale record created above (and restores stock if any).
  void reverse(String txnId);
}

class MenuPrefsStorage implements KeyValueStorage {
  static const key = 'angkor_menu_v1';

  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String data) async {
    await (await SharedPreferences.getInstance()).setString(key, data);
  }

  @override
  Future<void> backupCorrupt(String data) async {
    await (await SharedPreferences.getInstance())
        .setString('${key}_corrupt', data);
  }
}

class SubmitResult {
  const SubmitResult(this.order, {this.duplicate = false});
  final MenuOrder order;

  /// True when the same checkout was sent twice; no new order was created.
  final bool duplicate;
}

/// Digital menu, tables and orders. Saved on the phone separately from the
/// main business data, under [MenuPrefsStorage.key].
class MenuStore extends ChangeNotifier implements MenuCatalog {
  MenuStore(this._storage, {DateTime Function()? clock, Random? random})
      : _clock = clock ?? DateTime.now,
        _random = random ?? Random.secure();

  final KeyValueStorage _storage;
  final DateTime Function() _clock;
  final Random _random;

  /// Keep at most this many finished orders (open orders are always kept).
  static const maxClosedOrders = 1000;

  late MenuSettings _settings = MenuSettings(shopId: _newShopId());
  final List<MenuCategory> _categories = [];
  final List<MenuItem> _items = [];
  final List<DiningTable> _tables = [];

  /// Newest first.
  final List<MenuOrder> _orders = [];

  Future<void> _writeChain = Future.value();
  int _idCounter = 0;
  bool saveFailed = false;

  static Future<MenuStore> load(
    KeyValueStorage storage, {
    DateTime Function()? clock,
    Random? random,
  }) async {
    final store = MenuStore(storage, clock: clock, random: random);
    final raw = await storage.read();
    if (raw != null && raw.isNotEmpty) {
      try {
        store._fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('ANGKOR Menu: saved data unreadable, backed up. $e');
        await storage.backupCorrupt(raw);
      }
    }
    return store;
  }

  static Future<MenuStore>? _shared;
  static MenuStore? _current;

  /// Already-loaded app-wide instance, if [shared] has completed.
  static MenuStore? get current => _current;

  /// App-wide instance, loaded once on first use.
  static Future<MenuStore> shared() => _shared ??= load(MenuPrefsStorage())
      .then((store) {
        _current = store;
        return store;
      })
      .catchError((Object e, StackTrace st) {
        _shared = null;
        Error.throwWithStackTrace(e, st);
      });

  /// Forgets the app-wide instance so the next [shared] loads afresh.
  /// Tests only: each test runs in its own fake-async zone.
  @visibleForTesting
  static void resetShared() {
    _shared = null;
    _current = null;
  }

  // ---------------------------------------------------------------- getters

  DateTime now() => _clock();
  MenuSettings get settings => _settings;
  List<MenuCategory> get categories => List.unmodifiable(_categories);
  List<MenuItem> get items => List.unmodifiable(_items);
  List<DiningTable> get tables => List.unmodifiable(_tables);
  List<MenuOrder> get orders => List.unmodifiable(_orders);

  @override
  MenuItem? itemById(String id) => _items.where((i) => i.id == id).firstOrNull;

  @override
  MenuCategory? categoryById(String id) =>
      _categories.where((c) => c.id == id).firstOrNull;

  @override
  DiningTable? tableById(String id) =>
      _tables.where((t) => t.id == id).firstOrNull;

  @override
  DiningTable? tableByToken(String token) =>
      _tables.where((t) => t.qrToken == token).firstOrNull;

  MenuOrder? orderById(String id) =>
      _orders.where((o) => o.id == id).firstOrNull;

  List<MenuItem> itemsIn(String categoryId) =>
      _items.where((i) => i.categoryId == categoryId).toList();

  /// What a customer sees: visible categories that have published items.
  List<MenuCategory> get customerCategories => _categories
      .where((c) =>
          c.visible && _items.any((i) => i.categoryId == c.id && i.published))
      .toList();

  List<MenuItem> customerItemsIn(String categoryId) =>
      _items.where((i) => i.categoryId == categoryId && i.published).toList();

  /// Orders staff still need to act on, oldest first (first come, first served).
  List<MenuOrder> get openOrders =>
      _orders.where((o) => o.isOpen).toList().reversed.toList();

  int get newOrderCount =>
      _orders.where((o) => o.status == OrderStatus.newOrder).length;

  /// Finished orders, newest first.
  List<MenuOrder> get closedOrders => _orders.where((o) => !o.isOpen).toList();

  bool get hasMenu => _items.isNotEmpty;

  // --------------------------------------------------------------- settings

  void setOrderingOpen(bool open) {
    _settings = _settings.copyWith(orderingOpen: open);
    _changed();
  }

  /// Address of this phone's own Wi-Fi menu (see WifiMenuServer). Runtime
  /// only, never saved: the phone's Wi-Fi address can change.
  String _wifiBaseUrl = '';
  String get wifiBaseUrl => _wifiBaseUrl;

  void setWifiBaseUrl(String url) {
    if (url == _wifiBaseUrl) return;
    _wifiBaseUrl = url;
    notifyListeners();
  }

  /// Settings used to build the links in table QR codes: a hosted https://
  /// menu when one is connected, otherwise this phone's Wi-Fi menu. Old
  /// hand-typed `http://192.168…` addresses are ignored — they go stale.
  MenuSettings get linkSettings {
    final hosted = _settings.publicBaseUrl;
    if (hosted.startsWith('https://') ||
        (hosted.isNotEmpty && RemoteConfig.enabled)) {
      return _settings;
    }
    return _settings.copyWith(publicBaseUrl: _wifiBaseUrl);
  }

  /// True when table QR codes can be shown.
  bool get qrReady => linkSettings.publicBaseUrl.isNotEmpty;

  /// Saves the hosted menu address. Empty clears it.
  void setPublicBaseUrl(String url) {
    final t = url.trim();
    if (t.isNotEmpty && OrderEngine.normaliseBaseUrl(t) == null) {
      throw ArgumentError('Address must start with https://');
    }
    _settings = _settings.copyWith(
        publicBaseUrl: t.isEmpty ? '' : OrderEngine.normaliseBaseUrl(t));
    _changed();
  }

  /// Sets or clears the outgoing webhook URL.
  void setWebhookUrl(String url) {
    _settings = _settings.copyWith(webhookUrl: url.trim());
    _changed();
  }

  // ------------------------------------------------------------- categories

  MenuCategory saveCategory({String? id, required LocalText name}) {
    final n = name.trimmed();
    if (n.isEmpty) throw ArgumentError('Name required');
    if (id == null) {
      final c = MenuCategory(id: _newId('mc'), name: n);
      _categories.add(c);
      _changed();
      return c;
    }
    final i = _indexOf(_categories, id, (c) => c.id);
    final c = _categories[i].copyWith(name: n);
    _categories[i] = c;
    _changed();
    return c;
  }

  void setCategoryVisible(String id, bool visible) {
    final i = _indexOf(_categories, id, (c) => c.id);
    _categories[i] = _categories[i].copyWith(visible: visible);
    _changed();
  }

  /// Only empty categories can be deleted, so items are never lost by
  /// accident.
  void deleteCategory(String id) {
    if (_items.any((i) => i.categoryId == id)) {
      throw StateError('Category is not empty');
    }
    _categories.removeWhere((c) => c.id == id);
    _changed();
  }

  /// Moves a category up (-1) or down (+1).
  void moveCategory(String id, int delta) {
    _move(_categories, _indexOf(_categories, id, (c) => c.id), delta);
    _changed();
  }

  // ------------------------------------------------------------------ items

  MenuItem saveItem({
    String? id,
    required String categoryId,
    required LocalText name,
    LocalText description = const LocalText(),
    required int priceCents,
    bool available = true,
    bool published = true,
    String? photoFile,
    String? productId,
    List<OptionGroup> groups = const [],
  }) {
    final n = name.trimmed();
    if (n.isEmpty) throw ArgumentError('Name required');
    if (priceCents < 0) throw ArgumentError('Price cannot be negative');
    if (categoryById(categoryId) == null) {
      throw ArgumentError('Unknown category');
    }
    validateGroups(groups);
    final item = MenuItem(
      id: id ?? _newId('mi'),
      categoryId: categoryId,
      name: n,
      description: description.trimmed(),
      priceCents: priceCents,
      available: available,
      published: published,
      photoFile: photoFile,
      productId: productId,
      groups: groups,
    );
    if (id == null) {
      _items.add(item);
    } else {
      final i = _indexOf(_items, id, (x) => x.id);
      _items[i] = item;
    }
    _changed();
    return item;
  }

  /// Throws [ArgumentError] when option groups are not consistent.
  static void validateGroups(List<OptionGroup> groups) {
    final groupIds = <String>{};
    for (final g in groups) {
      if (!groupIds.add(g.id)) throw ArgumentError('Duplicate option group');
      if (g.name.trimmed().isEmpty) throw ArgumentError('Option name required');
      if (g.choices.isEmpty) throw ArgumentError('Add at least one choice');
      if (g.minSelect < 0 || g.maxSelect < 1 || g.minSelect > g.maxSelect) {
        throw ArgumentError('Invalid min/max');
      }
      if (g.minSelect > g.choices.length) {
        throw ArgumentError('Not enough choices');
      }
      final choiceIds = <String>{};
      var defaults = 0;
      for (final c in g.choices) {
        if (!choiceIds.add(c.id)) throw ArgumentError('Duplicate choice');
        if (c.name.trimmed().isEmpty) throw ArgumentError('Choice name required');
        if (c.priceDeltaCents < 0) throw ArgumentError('Negative price');
        if (c.isDefault) defaults++;
      }
      if (defaults > g.maxSelect) throw ArgumentError('Too many defaults');
    }
  }

  /// Copies an item as a hidden draft so the owner can adjust it first.
  MenuItem duplicateItem(String id) {
    final src = itemById(id);
    if (src == null) throw StateError('Item not found');
    final copy = MenuItem(
      id: _newId('mi'),
      categoryId: src.categoryId,
      name: src.name,
      description: src.description,
      priceCents: src.priceCents,
      available: src.available,
      published: false,
      photoFile: src.photoFile,
      productId: src.productId,
      groups: [
        for (final g in src.groups)
          OptionGroup(
            id: _newId('og'),
            name: g.name,
            minSelect: g.minSelect,
            maxSelect: g.maxSelect,
            choices: [
              for (final c in g.choices)
                OptionChoice(
                  id: _newId('oc'),
                  name: c.name,
                  priceDeltaCents: c.priceDeltaCents,
                  available: c.available,
                  isDefault: c.isDefault,
                ),
            ],
          ),
      ],
    );
    _items.insert(_indexOf(_items, id, (x) => x.id) + 1, copy);
    _changed();
    return copy;
  }

  void setItemAvailable(String id, bool available) {
    final i = _indexOf(_items, id, (x) => x.id);
    _items[i] = _items[i].copyWith(available: available);
    _changed();
  }

  void setItemPublished(String id, bool published) {
    final i = _indexOf(_items, id, (x) => x.id);
    _items[i] = _items[i].copyWith(published: published);
    _changed();
  }

  /// Past orders keep their own copy of names and prices, so deleting an
  /// item never changes order history.
  MenuItem? deleteItem(String id) {
    final i = _items.indexWhere((x) => x.id == id);
    if (i < 0) return null;
    final removed = _items.removeAt(i);
    _changed();
    return removed;
  }

  /// Moves an item up (-1) or down (+1) within its category.
  void moveItem(String id, int delta) {
    final item = itemById(id);
    if (item == null) return;
    final siblings = [
      for (var i = 0; i < _items.length; i++)
        if (_items[i].categoryId == item.categoryId) i,
    ];
    final pos = siblings.indexOf(_items.indexOf(item));
    final target = pos + delta;
    if (target < 0 || target >= siblings.length) return;
    final a = siblings[pos], b = siblings[target];
    final tmp = _items[a];
    _items[a] = _items[b];
    _items[b] = tmp;
    _changed();
  }

  /// Unlinks a deleted Stock product from every item.
  void unlinkProduct(String productId) {
    var changed = false;
    for (var i = 0; i < _items.length; i++) {
      if (_items[i].productId == productId) {
        _items[i] = _items[i].copyWith(clearProduct: true);
        changed = true;
      }
    }
    if (changed) _changed();
  }

  /// New ids for option groups/choices built in the editor.
  String newOptionId(String prefix) => _newId(prefix);

  // ----------------------------------------------------------------- tables

  DiningTable addTable({required String name, String area = ''}) {
    if (name.trim().isEmpty) throw ArgumentError('Name required');
    final t = DiningTable(
      id: _newId('tb'),
      name: name.trim(),
      area: area.trim(),
      qrToken: _uniqueToken(),
    );
    _tables.add(t);
    _changed();
    return t;
  }

  /// Adds [count] tables named "`prefix` N", continuing after the highest
  /// existing number with the same prefix.
  List<DiningTable> addTables(int count, {required String prefix}) {
    if (count < 1 || count > 100) throw ArgumentError('1–100 tables');
    final p = prefix.trim();
    var highest = 0;
    final re = RegExp(
        p.isEmpty ? r'^(\d+)$' : '^${RegExp.escape(p)} (\\d+)\$');
    for (final t in _tables) {
      final m = re.firstMatch(t.name);
      if (m != null) highest = max(highest, int.parse(m.group(1)!));
    }
    final added = <DiningTable>[
      for (var i = 1; i <= count; i++)
        DiningTable(
          id: _newId('tb'),
          name: p.isEmpty ? '${highest + i}' : '$p ${highest + i}',
          qrToken: _uniqueToken(),
        ),
    ];
    _tables.addAll(added);
    _changed();
    return added;
  }

  void updateTable(String id, {String? name, String? area, bool? active}) {
    if (name != null && name.trim().isEmpty) {
      throw ArgumentError('Name required');
    }
    final i = _indexOf(_tables, id, (t) => t.id);
    _tables[i] = _tables[i]
        .copyWith(name: name?.trim(), area: area?.trim(), active: active);
    _changed();
  }

  /// Issues a new QR token. Codes printed before stop working.
  DiningTable regenerateToken(String id) {
    final i = _indexOf(_tables, id, (t) => t.id);
    _tables[i] = _tables[i].copyWith(qrToken: _uniqueToken());
    _changed();
    return _tables[i];
  }

  void deleteTable(String id) {
    _tables.removeWhere((t) => t.id == id);
    _changed();
  }

  // ----------------------------------------------------------------- orders

  /// The single entry point for every order channel.
  ///
  /// Staff orders start as accepted (the staff member is the one taking it);
  /// customer orders start as new and wait for staff to accept.
  SubmitResult submitOrder(OrderRequest request) {
    final existing = _orders
        .where((o) => o.idempotencyKey == request.idempotencyKey)
        .firstOrNull;
    if (existing != null) return SubmitResult(existing, duplicate: true);

    final t = now();
    final v = OrderEngine.validate(
      menu: this,
      settings: _settings,
      request: request,
      now: t,
      recentQrOrdersForTable: (tableId) => _orders
          .where((o) => o.tableId == tableId && o.source == OrderSource.tableQr)
          .map((o) => o.createdAt),
    );

    final history = [
      StatusChange(OrderStatus.newOrder, t),
      if (request.source == OrderSource.staff)
        StatusChange(OrderStatus.accepted, t),
    ];
    final order = MenuOrder(
      id: _newId('mo'),
      number: _nextNumber(t),
      source: request.source,
      fulfillment: request.source == OrderSource.tableQr
          ? Fulfillment.dineIn
          : request.fulfillment,
      lines: v.lines,
      createdAt: t,
      history: history,
      idempotencyKey: request.idempotencyKey,
      tableId: v.table?.id,
      tableName: v.table?.name,
      note: request.note.trim(),
      customerName: request.customerName.trim(),
      customerPhone: request.customerPhone.trim(),
    );
    _orders.insert(0, order);
    _pruneOrders();
    _changed();
    return SubmitResult(order);
  }

  /// Moves an order to [to]. Use [completeOrder] to finish an order.
  MenuOrder setStatus(String orderId, OrderStatus to) {
    if (to == OrderStatus.completed) {
      throw ArgumentError('Use completeOrder');
    }
    final i = _indexOf(_orders, orderId, (o) => o.id);
    final o = _orders[i];
    if (!OrderEngine.canTransition(o.status, to, fulfillment: o.fulfillment)) {
      throw OrderException(OrderError.invalidTransition,
          detail: '${o.status.name} → ${to.name}');
    }
    _orders[i] =
        o.copyWith(history: [...o.history, StatusChange(to, now())]);
    _changed();
    return _orders[i];
  }

  /// Linked stock products this order would take more of than is in stock.
  List<String> stockShortfalls(MenuOrder order, SalesLedger ledger) {
    final need = <String, int>{};
    for (final l in order.lines) {
      final pid = l.productId;
      if (pid != null) need[pid] = (need[pid] ?? 0) + l.quantity;
    }
    return [
      for (final e in need.entries)
        if ((ledger.stockOf(e.key) ?? e.value) < e.value) e.key,
    ];
  }

  /// Takes payment, records the sale in the main ledger and finishes the
  /// order. Lines linked to a Stock product lower its stock.
  ///
  /// When stock is too low this throws [OrderError.notEnoughStock] unless
  /// [allowStockShortfall] is true; then those lines are recorded as sales
  /// without changing stock (stock never goes below zero).
  MenuOrder completeOrder(
    String orderId, {
    required SalesLedger ledger,
    required PaymentMethod method,
    required String saleNote,
    bool allowStockShortfall = false,
  }) {
    final i = _indexOf(_orders, orderId, (o) => o.id);
    final o = _orders[i];
    if (!OrderEngine.canTransition(o.status, OrderStatus.completed,
        fulfillment: o.fulfillment)) {
      throw OrderException(OrderError.invalidTransition,
          detail: '${o.status.name} → completed');
    }
    final short = stockShortfalls(o, ledger).toSet();
    if (short.isNotEmpty && !allowStockShortfall) {
      throw OrderException(OrderError.notEnoughStock, detail: short.join(','));
    }

    // Group linked lines per product so each product is one stock movement.
    final linkedQty = <String, int>{};
    final linkedTotal = <String, int>{};
    var unlinkedTotal = 0;
    for (final l in o.lines) {
      final pid = l.productId;
      if (pid != null && ledger.stockOf(pid) != null && !short.contains(pid)) {
        linkedQty[pid] = (linkedQty[pid] ?? 0) + l.quantity;
        linkedTotal[pid] = (linkedTotal[pid] ?? 0) + l.totalCents;
      } else {
        unlinkedTotal += l.totalCents;
      }
    }

    final created = <String>[];
    try {
      for (final pid in linkedQty.keys) {
        created.add(ledger.sellLinked(pid, linkedQty[pid]!, linkedTotal[pid]!));
      }
      if (unlinkedTotal > 0) {
        created.add(ledger.recordSale(unlinkedTotal, saleNote));
      }
    } catch (_) {
      // Undo what was already written so the ledger never half-records.
      for (final id in created.reversed) {
        try {
          ledger.reverse(id);
        } catch (e) {
          debugPrint('ANGKOR Menu: could not reverse $id: $e');
        }
      }
      rethrow;
    }

    _orders[i] = o.copyWith(
      history: [...o.history, StatusChange(OrderStatus.completed, now())],
      paymentStatus: PaymentStatus.paid,
      paymentMethod: method,
      saleTxnIds: created,
    );
    _changed();
    return _orders[i];
  }

  /// Undoes [completeOrder] when the server refused the completion: removes
  /// the sales it recorded (restoring stock) and reopens the order.
  void revertCompletion(String orderId, SalesLedger ledger) {
    final i = _indexOf(_orders, orderId, (o) => o.id);
    final o = _orders[i];
    if (o.status != OrderStatus.completed) return;
    for (final id in o.saleTxnIds.reversed) {
      try {
        ledger.reverse(id);
      } catch (e) {
        debugPrint('ANGKOR Menu: could not reverse $id: $e');
      }
    }
    _orders[i] = o.copyWith(
      history: o.history.sublist(0, o.history.length - 1),
      paymentStatus: PaymentStatus.unpaid,
      clearPayment: true,
      saleTxnIds: const [],
    );
    _changed();
  }

  // ------------------------------------------------------------ online sync

  MenuOrder? orderByRemoteId(String remoteId) =>
      _orders.where((o) => o.remoteId == remoteId).firstOrNull;

  /// Uses the server's public shop id so QR links match the online menu.
  void adoptShopId(String publicId) {
    if (_settings.shopId == publicId) return;
    _settings = _settings.copyWith(shopId: publicId);
    _changed();
  }

  /// The menu as published online. Local photo file names are omitted unless
  /// resolved to a hosted URL in [imageUrls].
  Map<String, dynamic> publishMenuJson({
    Map<String, String> imageUrls = const {},
  }) =>
      {
        'categories': _categories.map((c) => c.toJson()).toList(),
        'items': [
          for (final i in _items)
            i.toJson()
              ..remove('photoFile')
              ..addAll({
                if (i.photoFile != null && imageUrls[i.photoFile!] != null)
                  'imageUrl': imageUrls[i.photoFile!]!,
              }),
        ],
      };

  List<Map<String, dynamic>> publishTablesJson() => [
        for (final t in _tables)
          {'id': t.id, 'name': t.name, 'active': t.active, 'qrToken': t.qrToken},
      ];

  /// Merges orders from the server (the server is the source of truth for
  /// their status). Returns how many NEW orders are waiting to be accepted.
  int upsertRemoteOrders(List<Map<String, dynamic>> list) {
    var arrivals = 0;
    var changed = false;
    for (final j in list) {
      final id = j['id'] as String;
      final existing = orderByRemoteId(id);
      final order = MenuOrder.fromRemote(j,
          saleTxnIds: existing?.saleTxnIds ?? const []);
      if (existing == null) {
        _orders.add(order);
        if (order.status == OrderStatus.newOrder) arrivals++;
        changed = true;
      } else if (existing.updatedAt != order.updatedAt ||
          existing.status != order.status ||
          existing.history.length != order.history.length) {
        _orders[_orders.indexOf(existing)] = order;
        changed = true;
      }
    }
    if (changed) {
      _orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _pruneOrders();
      _changed();
    }
    return arrivals;
  }

  int _nextNumber(DateTime t) {
    var highest = 0;
    for (final o in _orders) {
      final c = o.createdAt;
      if (c.year == t.year && c.month == t.month && c.day == t.day) {
        highest = max(highest, o.number);
      }
    }
    return highest + 1;
  }

  void _pruneOrders() {
    var closed = 0;
    _orders.removeWhere((o) => !o.isOpen && ++closed > maxClosedOrders);
  }

  // ------------------------------------------------------------ sample data

  /// Adds an example café menu so the owner can see how it works.
  /// Only runs when the menu is empty.
  void loadSampleMenu() {
    if (_items.isNotEmpty || _categories.isNotEmpty) {
      throw StateError('Menu is not empty');
    }
    LocalText t(String km, String en) => LocalText(km: km, en: en);
    final coffee = MenuCategory(id: _newId('mc'), name: t('កាហ្វេ', 'Coffee'));
    final tea = MenuCategory(id: _newId('mc'), name: t('តែ', 'Tea'));
    final food = MenuCategory(id: _newId('mc'), name: t('អាហារ', 'Food'));
    _categories.addAll([coffee, tea, food]);

    List<OptionGroup> drink({bool espresso = true}) => [
          sizeGroup(),
          sugarGroup(),
          iceGroup(),
          if (espresso) extrasGroup(),
        ];

    _items.addAll([
      MenuItem(
          id: _newId('mi'),
          categoryId: coffee.id,
          name: t('កាហ្វេទឹកដោះគោទឹកកក', 'Iced milk coffee'),
          description: t('កាហ្វេខ្មែរ ជាមួយទឹកដោះគោខាប់',
              'Khmer coffee with condensed milk'),
          priceCents: 150,
          photoFile: MenuPhotos.samples[0].file,
          groups: drink()),
      MenuItem(
          id: _newId('mi'),
          categoryId: coffee.id,
          name: t('កាហ្វេខ្មៅ', 'Black coffee'),
          priceCents: 125,
          photoFile: MenuPhotos.samples[1].file,
          groups: drink()),
      MenuItem(
          id: _newId('mi'),
          categoryId: coffee.id,
          name: t('ឡាតេ', 'Latte'),
          priceCents: 225,
          photoFile: MenuPhotos.samples[2].file,
          groups: drink()),
      MenuItem(
          id: _newId('mi'),
          categoryId: tea.id,
          name: t('តែបៃតងទឹកដោះគោ', 'Green milk tea'),
          priceCents: 175,
          photoFile: MenuPhotos.samples[3].file,
          groups: drink(espresso: false)),
      MenuItem(
          id: _newId('mi'),
          categoryId: tea.id,
          name: t('តែក្រូចឆ្មា', 'Lemon tea'),
          priceCents: 125,
          photoFile: MenuPhotos.samples[4].file,
          groups: drink(espresso: false)),
      MenuItem(
          id: _newId('mi'),
          categoryId: food.id,
          name: t('នំបុ័ងសាច់', 'Num pang sandwich'),
          description: t('នំបុ័ងបារាំង សាច់ ត្រសក់ជ្រក់',
              'Baguette with pork and pickles'),
          priceCents: 200,
          photoFile: MenuPhotos.samples[5].file,
          groups: [
            OptionGroup(
              id: _newId('og'),
              name: t('បន្ថែម', 'Add-ons'),
              maxSelect: 2,
              choices: [
                OptionChoice(
                    id: _newId('oc'),
                    name: t('ពងមាន់', 'Fried egg'),
                    priceDeltaCents: 50),
                OptionChoice(
                    id: _newId('oc'),
                    name: t('ឈីស', 'Cheese'),
                    priceDeltaCents: 50),
              ],
            ),
          ]),
      MenuItem(
          id: _newId('mi'),
          categoryId: food.id,
          name: t('បាយសាច់ជ្រូក', 'Bai sach chrouk'),
          description: t('បាយ សាច់ជ្រូកអាំង', 'Grilled pork with rice'),
          priceCents: 250,
          photoFile: MenuPhotos.samples[6].file),
    ]);
    if (_tables.isEmpty) {
      for (var i = 1; i <= 6; i++) {
        _tables.add(DiningTable(
            id: _newId('tb'), name: '$i', qrToken: _uniqueToken()));
      }
    }
    _changed();
  }

  // ------------------------------------------------------ option presets

  OptionGroup sizeGroup() => OptionGroup(
        id: _newId('og'),
        name: const LocalText(km: 'ទំហំ', en: 'Size'),
        minSelect: 1,
        choices: [
          OptionChoice(
              id: _newId('oc'),
              name: const LocalText(km: 'តូច', en: 'Small'),
              isDefault: true),
          OptionChoice(
              id: _newId('oc'),
              name: const LocalText(km: 'មធ្យម', en: 'Medium'),
              priceDeltaCents: 25),
          OptionChoice(
              id: _newId('oc'),
              name: const LocalText(km: 'ធំ', en: 'Large'),
              priceDeltaCents: 50),
        ],
      );

  OptionGroup sugarGroup() => OptionGroup(
        id: _newId('og'),
        name: const LocalText(km: 'ស្ករ', en: 'Sugar'),
        minSelect: 1,
        choices: [
          for (final p in const [0, 25, 50, 75, 100])
            OptionChoice(
              id: _newId('oc'),
              name: LocalText(km: '$p%', en: '$p%'),
              isDefault: p == 100,
            ),
        ],
      );

  OptionGroup iceGroup() => OptionGroup(
        id: _newId('og'),
        name: const LocalText(km: 'ទឹកកក', en: 'Ice'),
        minSelect: 1,
        choices: [
          OptionChoice(
              id: _newId('oc'),
              name: const LocalText(km: 'គ្មាន', en: 'None')),
          OptionChoice(
              id: _newId('oc'),
              name: const LocalText(km: 'តិច', en: 'Less')),
          OptionChoice(
              id: _newId('oc'),
              name: const LocalText(km: 'ធម្មតា', en: 'Normal'),
              isDefault: true),
        ],
      );

  OptionGroup extrasGroup() => OptionGroup(
        id: _newId('og'),
        name: const LocalText(km: 'បន្ថែម', en: 'Extras'),
        maxSelect: 2,
        choices: [
          OptionChoice(
              id: _newId('oc'),
              name: const LocalText(km: 'កាហ្វេបន្ថែម', en: 'Extra espresso'),
              priceDeltaCents: 50),
          OptionChoice(
              id: _newId('oc'),
              name: const LocalText(km: 'ទឹកដោះគោបន្ថែម', en: 'Extra milk'),
              priceDeltaCents: 25),
        ],
      );

  // ------------------------------------------------------------ persistence

  String _newShopId() => OrderEngine.newToken(_random).substring(0, 12);

  String _uniqueToken() {
    while (true) {
      final t = OrderEngine.newToken(_random);
      if (tableByToken(t) == null) return t;
    }
  }

  String _newId(String prefix) =>
      '$prefix${now().microsecondsSinceEpoch.toRadixString(36)}'
      '${(_idCounter++).toRadixString(36)}${_random.nextInt(1 << 20).toRadixString(36)}';

  static int _indexOf<T>(List<T> list, String id, String Function(T) idOf) {
    final i = list.indexWhere((x) => idOf(x) == id);
    if (i < 0) throw StateError('Not found: $id');
    return i;
  }

  static void _move<T>(List<T> list, int i, int delta) {
    final j = i + delta;
    if (j < 0 || j >= list.length) return;
    final tmp = list[i];
    list[i] = list[j];
    list[j] = tmp;
  }

  void _changed() {
    notifyListeners();
    final snapshot = jsonEncode(_toJson());
    _writeChain = _writeChain.then((_) async {
      try {
        await _storage.write(snapshot);
        saveFailed = false;
      } catch (e) {
        saveFailed = true;
        debugPrint('ANGKOR Menu: save failed: $e');
      }
    });
  }

  /// Completes when every pending save has finished (used by tests).
  Future<void> flush() => _writeChain;

  Map<String, dynamic> _toJson() => {
        'version': 1,
        'settings': _settings.toJson(),
        'categories': _categories.map((c) => c.toJson()).toList(),
        'items': _items.map((i) => i.toJson()).toList(),
        'tables': _tables.map((t) => t.toJson()).toList(),
        'orders': _orders.map((o) => o.toJson()).toList(),
      };

  void _fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> list(String k) =>
        ((j[k] as List?) ?? const []).cast<Map<String, dynamic>>();
    final s = j['settings'] as Map<String, dynamic>?;
    final settings = s == null ? _settings : MenuSettings.fromJson(s);
    final categories = list('categories').map(MenuCategory.fromJson).toList();
    final items = list('items').map(MenuItem.fromJson).toList();
    final tables = list('tables').map(DiningTable.fromJson).toList();
    final orders = list('orders').map(MenuOrder.fromJson).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    // Only assign once everything parsed, so a bad file can't half-load.
    _settings = settings;
    _categories
      ..clear()
      ..addAll(categories);
    _items
      ..clear()
      ..addAll(items);
    _tables
      ..clear()
      ..addAll(tables);
    _orders
      ..clear()
      ..addAll(orders);
  }
}
