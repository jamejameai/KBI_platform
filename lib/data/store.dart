import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/money.dart';
import 'models.dart';

/// Where the business data is saved. Swappable so tests can use memory.
abstract class KeyValueStorage {
  Future<String?> read();
  Future<void> write(String data);

  /// Keeps a copy of data that could not be read, so it is never lost.
  Future<void> backupCorrupt(String data);
}

class PrefsStorage implements KeyValueStorage {
  static const key = 'angkor_business_v1';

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

class MemoryStorage implements KeyValueStorage {
  MemoryStorage([this.data]);
  String? data;
  String? corrupt;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String d) async => data = d;

  @override
  Future<void> backupCorrupt(String d) async => corrupt = d;
}

/// One product + quantity line for [BusinessStore.sellCart].
class SaleCartLine {
  const SaleCartLine({required this.productId, required this.quantity});
  final String productId;
  final int quantity;
}

/// Single source of truth for the shop's data. Every change is saved on the
/// phone immediately (offline-first, no account or internet needed).
class BusinessStore extends ChangeNotifier {
  BusinessStore(this._storage, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final KeyValueStorage _storage;
  final DateTime Function() _clock;

  BusinessSettings _settings = const BusinessSettings();
  final List<Txn> _txns = [];
  final List<Product> _products = [];
  final List<Customer> _customers = [];
  final List<Supplier> _suppliers = [];

  Future<void> _writeChain = Future.value();
  int _idCounter = 0;

  /// True if the last save to the phone failed.
  bool saveFailed = false;

  static Future<BusinessStore> load(
    KeyValueStorage storage, {
    DateTime Function()? clock,
  }) async {
    final store = BusinessStore(storage, clock: clock);
    final raw = await storage.read();
    if (raw != null && raw.isNotEmpty) {
      try {
        store._fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('KBI: saved data unreadable, backed up. $e');
        await storage.backupCorrupt(raw);
        store._clearAll();
      }
    }
    return store;
  }

  // ---------------------------------------------------------------- getters

  DateTime now() => _clock();
  BusinessSettings get settings => _settings;

  /// Newest first.
  List<Txn> get txns => List.unmodifiable(_txns);
  List<Product> get products => List.unmodifiable(_products);
  List<Customer> get customers => List.unmodifiable(_customers);
  List<Supplier> get suppliers => List.unmodifiable(_suppliers);

  Product? productById(String? id) => id == null
      ? null
      : _products.where((p) => p.id == id).firstOrNull;
  Customer? customerById(String id) =>
      _customers.where((c) => c.id == id).firstOrNull;
  Supplier? supplierById(String? id) => id == null
      ? null
      : _suppliers.where((s) => s.id == id).firstOrNull;

  bool get isEmpty =>
      _txns.isEmpty &&
      _products.isEmpty &&
      _customers.isEmpty &&
      _suppliers.isEmpty;

  // --------------------------------------------------------------- settings

  void updateSettings({
    String? businessName,
    String? languageCode,
    int? khrPerUsd,
    SubscriptionPlan? plan,
    String? ownerName,
    String? businessType,
    String? shopPhone,
    String? shopAddress,
    String? shopHours,
    String? ownerNotes,
    String? shopLogoFile,
    bool clearShopLogo = false,
    String? shopBannerFile,
    bool clearShopBanner = false,
  }) {
    if (khrPerUsd != null && khrPerUsd <= 0) {
      throw ArgumentError('Exchange rate must be positive');
    }
    _settings = _settings.copyWith(
      businessName: businessName?.trim(),
      languageCode: languageCode,
      khrPerUsd: khrPerUsd,
      plan: plan,
      ownerName: ownerName?.trim(),
      businessType: businessType?.trim(),
      shopPhone: shopPhone?.trim(),
      shopAddress: shopAddress?.trim(),
      shopHours: shopHours?.trim(),
      ownerNotes: ownerNotes?.trim(),
      shopLogoFile: shopLogoFile,
      clearShopLogo: clearShopLogo,
      shopBannerFile: shopBannerFile,
      clearShopBanner: clearShopBanner,
    );
    _changed();
  }

  void completeOnboarding({
    required String businessName,
    required String languageCode,
    String? ownerName,
    String? businessType,
    String? shopPhone,
    String? shopAddress,
    String? shopHours,
    String? shopLogoFile,
    String? shopBannerFile,
  }) {
    _settings = _settings.copyWith(
      businessName: businessName.trim(),
      languageCode: languageCode,
      onboarded: true,
      ownerName: ownerName?.trim(),
      businessType: businessType?.trim(),
      shopPhone: shopPhone?.trim(),
      shopAddress: shopAddress?.trim(),
      shopHours: shopHours?.trim(),
      shopLogoFile: shopLogoFile,
      shopBannerFile: shopBannerFile,
    );
    _changed();
  }

  // ----------------------------------------------------------- transactions

  Txn addTxn({
    required TxnType type,
    required int originalMinor,
    required Currency currency,
    String note = '',
    DateTime? date,
    String? productId,
    int? quantity,
    String? receiptFile,
  }) {
    if (originalMinor <= 0) throw ArgumentError('Amount must be positive');
    final cents = Money.toCents(originalMinor, currency, _settings.khrPerUsd);
    if (cents <= 0) throw ArgumentError('Amount too small');
    final txn = Txn(
      id: _newId('t'),
      type: type,
      amountCents: cents,
      currency: currency,
      originalMinor: originalMinor,
      date: date ?? now(),
      note: note.trim(),
      productId: productId,
      quantity: quantity,
      receiptFile: receiptFile,
    );
    _insertTxn(txn);
    _changed();
    return txn;
  }

  /// Deletes a record. If it was a product sale or restock, the stock change
  /// is reversed so stock always matches the records.
  Txn? deleteTxn(String id) {
    final i = _txns.indexWhere((t) => t.id == id);
    if (i < 0) return null;
    final t = _txns.removeAt(i);
    if (t.items.isNotEmpty) {
      for (final item in t.items) {
        final p = productById(item.productId);
        if (p != null && item.quantity > 0) {
          final newStock = t.isSale
              ? p.stock + item.quantity
              : max(0, p.stock - item.quantity);
          _replaceProduct(p.copyWith(stock: newStock));
        }
      }
    } else {
      final p = productById(t.productId);
      final q = t.quantity;
      if (p != null && q != null && q > 0) {
        final newStock = t.isSale ? p.stock + q : max(0, p.stock - q);
        _replaceProduct(p.copyWith(stock: newStock));
      }
    }
    _changed();
    return t;
  }

  void _insertTxn(Txn txn) {
    // Keep newest first.
    final i = _txns.indexWhere((t) => t.date.isBefore(txn.date));
    if (i < 0) {
      _txns.add(txn);
    } else {
      _txns.insert(i, txn);
    }
  }

  // ---------------------------------------------------------------- products

  Product saveProduct({
    String? id,
    required String name,
    required String unit,
    required int stock,
    required int lowStockAt,
    required int priceCents,
    required int costCents,
    String? supplierId,
    String? photoFile,
    bool clearPhoto = false,
  }) {
    if (name.trim().isEmpty) throw ArgumentError('Name required');
    if (stock < 0 || lowStockAt < 0 || priceCents < 0 || costCents < 0) {
      throw ArgumentError('Values cannot be negative');
    }
    final existing = id == null ? null : productById(id);
    final resolvedPhoto =
        clearPhoto ? null : (photoFile ?? existing?.photoFile);
    final product = Product(
      id: id ?? _newId('p'),
      name: name.trim(),
      unit: unit.trim(),
      stock: stock,
      lowStockAt: lowStockAt,
      priceCents: priceCents,
      costCents: costCents,
      supplierId: supplierId,
      photoFile: resolvedPhoto,
    );
    if (id == null) {
      _products.add(product);
    } else {
      _replaceProduct(product);
    }
    _products.sort((a, b) => a.name.compareTo(b.name));
    _changed();
    return product;
  }

  void deleteProduct(String id) {
    _products.removeWhere((p) => p.id == id);
    _changed();
  }

  /// Sells one or more Stock products in a single sale transaction.
  /// Lowers stock for every item and records the total.
  /// Throws [StateError] when a product is missing or stock is insufficient.
  Txn sellCart(
    List<SaleCartLine> lines, {
    Currency currency = Currency.usd,
    String note = '',
    DateTime? date,
  }) {
    if (lines.isEmpty) {
      throw ArgumentError('At least one product is required');
    }
    final neededByProduct = <String, int>{};
    for (final line in lines) {
      if (line.quantity <= 0) throw ArgumentError('Quantity must be positive');
      neededByProduct[line.productId] =
          (neededByProduct[line.productId] ?? 0) + line.quantity;
    }
    final products = <String, Product>{};
    for (final entry in neededByProduct.entries) {
      final p = productById(entry.key);
      if (p == null) throw StateError('Product not found');
      if (entry.value > p.stock) throw StateError('Not enough stock');
      products[entry.key] = p;
    }

    final txnItems = <TxnItem>[];
    var totalCents = 0;
    for (final entry in neededByProduct.entries) {
      final p = products[entry.key]!;
      final lineTotal = p.priceCents * entry.value;
      totalCents += lineTotal;
      txnItems.add(TxnItem(
        productId: p.id,
        name: p.name,
        unit: p.unit,
        quantity: entry.value,
        unitPriceCents: p.priceCents,
        totalCents: lineTotal,
      ));
    }
    if (totalCents <= 0) throw ArgumentError('Total must be positive');

    for (final item in txnItems) {
      final p = productById(item.productId)!;
      _replaceProduct(p.copyWith(stock: p.stock - item.quantity));
    }

    final autoSummary =
        txnItems.map((i) => '${i.name} × ${i.quantity}').join(', ');
    final custom = note.trim();
    final fullNote = custom.isEmpty ? autoSummary : '$autoSummary · $custom';

    final int originalMinor;
    final int finalCents;
    if (currency == Currency.khr) {
      originalMinor = Money.centsToKhr(totalCents, _settings.khrPerUsd);
      finalCents = Money.khrToCents(originalMinor, _settings.khrPerUsd);
    } else {
      originalMinor = totalCents;
      finalCents = totalCents;
    }
    if (originalMinor <= 0 || finalCents <= 0) {
      throw ArgumentError('Total amount must be positive');
    }

    final txn = Txn(
      id: _newId('t'),
      type: TxnType.sale,
      amountCents: finalCents,
      currency: currency,
      originalMinor: originalMinor,
      date: date ?? now(),
      note: fullNote,
      productId: txnItems.length == 1 ? txnItems.first.productId : null,
      quantity: txnItems.length == 1 ? txnItems.first.quantity : null,
      items: txnItems,
    );
    _insertTxn(txn);
    _changed();
    return txn;
  }

  /// Sells [qty] units: lowers stock and records the sale.
  /// Throws [StateError] when there is not enough stock.
  Txn sellProduct(String productId, int qty, {int? totalCents}) {
    final p = productById(productId);
    if (p == null) throw StateError('Product not found');
    if (qty <= 0) throw ArgumentError('Quantity must be positive');
    if (qty > p.stock) throw StateError('Not enough stock');
    final amount = totalCents ?? p.priceCents * qty;
    if (amount <= 0) throw ArgumentError('Sale amount must be positive');
    _replaceProduct(p.copyWith(stock: p.stock - qty));
    final txn = Txn(
      id: _newId('t'),
      type: TxnType.sale,
      amountCents: amount,
      currency: Currency.usd,
      originalMinor: amount,
      date: now(),
      note: '${p.name} × $qty',
      productId: p.id,
      quantity: qty,
    );
    _insertTxn(txn);
    _changed();
    return txn;
  }

  /// Adds [qty] units to stock. When [totalCostCents] > 0 the purchase is
  /// also recorded as an expense.
  void restockProduct(String productId, int qty, {int totalCostCents = 0}) {
    final p = productById(productId);
    if (p == null) throw StateError('Product not found');
    if (qty <= 0) throw ArgumentError('Quantity must be positive');
    if (totalCostCents < 0) throw ArgumentError('Cost cannot be negative');
    _replaceProduct(p.copyWith(stock: p.stock + qty));
    if (totalCostCents > 0) {
      _insertTxn(Txn(
        id: _newId('t'),
        type: TxnType.expense,
        amountCents: totalCostCents,
        currency: Currency.usd,
        originalMinor: totalCostCents,
        date: now(),
        note: '${p.name} +$qty',
        productId: p.id,
        quantity: qty,
      ));
    }
    _changed();
  }

  void _replaceProduct(Product p) {
    final i = _products.indexWhere((x) => x.id == p.id);
    if (i >= 0) _products[i] = p;
  }

  // --------------------------------------------------------------- customers

  Customer addCustomer({
    required String name,
    String phone = '',
    int initialDebtCents = 0,
    String note = '',
  }) {
    if (name.trim().isEmpty) throw ArgumentError('Name required');
    if (initialDebtCents < 0) throw ArgumentError('Debt cannot be negative');
    final c = Customer(
      id: _newId('c'),
      name: name.trim(),
      phone: phone.trim(),
      entries: [
        if (initialDebtCents > 0)
          DebtEntry(
            id: _newId('d'),
            amountCents: initialDebtCents,
            isPayment: false,
            date: now(),
            note: note.trim(),
          ),
      ],
    );
    _customers.add(c);
    _changed();
    return c;
  }

  void updateCustomer(String id, {String? name, String? phone}) {
    final i = _customers.indexWhere((c) => c.id == id);
    if (i < 0) return;
    if (name != null && name.trim().isEmpty) {
      throw ArgumentError('Name required');
    }
    _customers[i] =
        _customers[i].copyWith(name: name?.trim(), phone: phone?.trim());
    _changed();
  }

  void deleteCustomer(String id) {
    _customers.removeWhere((c) => c.id == id);
    _changed();
  }

  /// Adds credit (customer owes more) or a payment (customer paid back).
  /// A payment can never be larger than what is owed.
  /// When [recordAsSale] is true a payment is also added to sales income
  /// (cash basis: money counts as a sale when it is received).
  void addDebtEntry(
    String customerId, {
    required int amountCents,
    required bool isPayment,
    String note = '',
    bool recordAsSale = false,
  }) {
    final i = _customers.indexWhere((c) => c.id == customerId);
    if (i < 0) throw StateError('Customer not found');
    if (amountCents <= 0) throw ArgumentError('Amount must be positive');
    final c = _customers[i];
    if (isPayment && amountCents > c.balanceCents) {
      throw StateError('Payment is more than the debt');
    }
    _customers[i] = c.copyWith(entries: [
      ...c.entries,
      DebtEntry(
        id: _newId('d'),
        amountCents: amountCents,
        isPayment: isPayment,
        date: now(),
        note: note.trim(),
      ),
    ]);
    if (isPayment && recordAsSale) {
      _insertTxn(Txn(
        id: _newId('t'),
        type: TxnType.sale,
        amountCents: amountCents,
        currency: Currency.usd,
        originalMinor: amountCents,
        date: now(),
        note: note.trim().isEmpty ? c.name : '${c.name} · ${note.trim()}',
      ));
    }
    _changed();
  }

  // --------------------------------------------------------------- suppliers

  Supplier saveSupplier({
    String? id,
    required String name,
    String phone = '',
    String supplies = '',
  }) {
    if (name.trim().isEmpty) throw ArgumentError('Name required');
    final s = Supplier(
      id: id ?? _newId('s'),
      name: name.trim(),
      phone: phone.trim(),
      supplies: supplies.trim(),
    );
    final i = id == null ? -1 : _suppliers.indexWhere((x) => x.id == id);
    if (i >= 0) {
      _suppliers[i] = s;
    } else {
      _suppliers.add(s);
    }
    _changed();
    return s;
  }

  void deleteSupplier(String id) {
    _suppliers.removeWhere((s) => s.id == id);
    for (var i = 0; i < _products.length; i++) {
      if (_products[i].supplierId == id) {
        _products[i] = _products[i].copyWith(clearSupplier: true);
      }
    }
    _changed();
  }

  // -------------------------------------------------------------------- data

  /// Removes all business data and returns to the welcome screen.
  void resetAll() {
    final lang = _settings.languageCode;
    _clearAll();
    _settings = BusinessSettings(languageCode: lang);
    _changed();
  }

  void _clearAll() {
    _settings = const BusinessSettings();
    _txns.clear();
    _products.clear();
    _customers.clear();
    _suppliers.clear();
  }

  /// Fills the app with a realistic month of grocery-shop data so the owner
  /// can see how everything works. Replaces existing data.
  void loadSampleData() {
    final km = _settings.isKhmer;
    final keep = _settings;
    _clearAll();
    _settings = keep.copyWith(
      onboarded: true,
      businessName: keep.businessName.isEmpty
          ? (km ? 'ហាងលក់ចាប់ហួយ សុខា' : 'Sokha Grocery')
          : keep.businessName,
      ownerName: keep.ownerName.isEmpty
          ? (km ? 'សុខា' : 'Sokha')
          : keep.ownerName,
      businessType: keep.businessType.isEmpty
          ? (km ? 'ហាងលក់ចាប់ហួយ និងភេសជ្ជៈ' : 'Grocery & Mini-mart')
          : keep.businessType,
      shopPhone: keep.shopPhone.isEmpty ? '012 345 678' : keep.shopPhone,
      shopAddress: keep.shopAddress.isEmpty
          ? (km ? 'ភ្នំពេញ' : 'Phnom Penh')
          : keep.shopAddress,
      shopHours: keep.shopHours.isEmpty ? '06:30 - 21:00' : keep.shopHours,
      ownerNotes: keep.ownerNotes.isEmpty
          ? (km
              ? 'បើកលក់រាល់ថ្ងៃ។ បញ្ចុះតម្លៃ ៥% សម្រាប់ការទិញដុំលើស \$50។ តាមដានស្តុកអង្ករ និងប្រេងឆាមុនចុងសប្តាហ៍។'
              : 'Open daily. 5% wholesale discount on orders over \$50. Watch rice and cooking oil stock before weekends.')
          : keep.ownerNotes,
    );
    final today = now();
    final rnd = Random(42);
    String n(String k, String e) => km ? k : e;

    final s1 = Supplier(
        id: _newId('s'),
        name: n('ឃ្លាំងលក់ដុំ ច័ន្ទ', 'Chan Wholesale'),
        phone: '012345678',
        supplies: n('ទឹក មី ស្ករ', 'Water, noodles, sugar'));
    final s2 = Supplier(
        id: _newId('s'),
        name: n('រោងម៉ាស៊ីនស្រូវ ដារ៉ា', 'Dara Rice Mill'),
        phone: '098765432',
        supplies: n('អង្ករ', 'Rice'));
    _suppliers.addAll([s1, s2]);

    Product p(String k, String e, String unitK, String unitE, int stock,
            int low, int price, int cost, Supplier s) =>
        Product(
            id: _newId('p'),
            name: n(k, e),
            unit: n(unitK, unitE),
            stock: stock,
            lowStockAt: low,
            priceCents: price,
            costCents: cost,
            supplierId: s.id);
    final products = [
      p('ទឹកសុទ្ធ', 'Drinking water', 'ដប', 'bottle', 48, 24, 50, 30, s1),
      p('មីកញ្ចប់', 'Instant noodles', 'កញ្ចប់', 'pack', 8, 20, 40, 25, s1),
      p('អង្ករ', 'Rice', 'គីឡូ', 'kg', 60, 20, 120, 95, s2),
      p('ប្រេងឆា', 'Cooking oil', 'ដប', 'bottle', 5, 6, 250, 200, s1),
      p('ស្ករស', 'Sugar', 'គីឡូ', 'kg', 30, 10, 110, 85, s1),
      p('កាហ្វេកំប៉ុង', 'Canned coffee', 'កំប៉ុង', 'can', 72, 24, 75, 50, s1),
      p('ស៊ុតមាន់', 'Eggs', 'គ្រាប់', 'egg', 90, 30, 15, 10, s2),
    ];
    _products
      ..addAll(products)
      ..sort((a, b) => a.name.compareTo(b.name));

    final weights = [9, 6, 5, 2, 3, 7, 8];
    for (var d = 29; d >= 0; d--) {
      final day = DateTime(today.year, today.month, today.day)
          .subtract(Duration(days: d));
      final isToday = d == 0;
      final sales = isToday ? 3 : 4 + rnd.nextInt(4);
      for (var k = 0; k < sales; k++) {
        final pi = _weightedPick(rnd, weights);
        final prod = products[pi];
        final qty = 2 + rnd.nextInt(10);
        final time = day.add(Duration(hours: 7 + k * 2, minutes: rnd.nextInt(50)));
        if (isToday && time.isAfter(today)) continue;
        _txns.add(Txn(
          id: _newId('t'),
          type: TxnType.sale,
          amountCents: prod.priceCents * qty,
          currency: Currency.usd,
          originalMinor: prod.priceCents * qty,
          date: time,
          note: '${prod.name} × $qty',
          productId: prod.id,
          quantity: qty,
        ));
      }
      // Walk-in cash sales recorded by voice, in riel.
      final riel = (60 + rnd.nextInt(140)) * 1000;
      final walkIn = day.add(const Duration(hours: 19));
      if (!isToday || walkIn.isBefore(today)) {
        _txns.add(Txn(
          id: _newId('t'),
          type: TxnType.sale,
          amountCents: Money.khrToCents(riel, _settings.khrPerUsd),
          currency: Currency.khr,
          originalMinor: riel,
          date: walkIn,
          note: n('លក់រាយ', 'Small cash sales'),
        ));
      }
      // Restock every 3 days, never today, so the demo opens on a normal day.
      if (d % 3 == 1) {
        final cost = 1500 + rnd.nextInt(2500);
        _txns.add(Txn(
          id: _newId('t'),
          type: TxnType.expense,
          amountCents: cost,
          currency: Currency.usd,
          originalMinor: cost,
          date: day.add(const Duration(hours: 6, minutes: 30)),
          note: n('ទិញទំនិញចូលស្តុក', 'Restock goods'),
        ));
      }
      if (d == 20) {
        _txns.add(Txn(
          id: _newId('t'),
          type: TxnType.expense,
          amountCents: 3500,
          currency: Currency.usd,
          originalMinor: 3500,
          date: day.add(const Duration(hours: 10)),
          note: n('ថ្លៃភ្លើង', 'Electricity bill'),
        ));
      }
      if (d == 25) {
        _txns.add(Txn(
          id: _newId('t'),
          type: TxnType.expense,
          amountCents: 15000,
          currency: Currency.usd,
          originalMinor: 15000,
          date: day.add(const Duration(hours: 9)),
          note: n('ថ្លៃជួលហាង', 'Shop rent'),
        ));
      }
    }
    _txns.sort((a, b) => b.date.compareTo(a.date));

    DebtEntry debt(int cents, int daysAgo, String note, {bool paid = false}) =>
        DebtEntry(
          id: _newId('d'),
          amountCents: cents,
          isPayment: paid,
          date: today.subtract(Duration(days: daysAgo)),
          note: note,
        );
    _customers.addAll([
      Customer(
        id: _newId('c'),
        name: n('បង សុភា', 'Sophea'),
        phone: '011222333',
        entries: [
          debt(1250, 9, n('អង្ករ ១០ គីឡូ', 'Rice 10 kg')),
          debt(500, 3, n('ប្រេងឆា ២ ដប', 'Oil 2 bottles')),
        ],
      ),
      Customer(
        id: _newId('c'),
        name: n('ពូ វណ្ណៈ', 'Uncle Vanna'),
        phone: '015444555',
        entries: [
          debt(2000, 14, n('ទំនិញប្រចាំខែ', 'Monthly goods')),
          debt(1200, 6, '', paid: true),
        ],
      ),
      Customer(
        id: _newId('c'),
        name: n('មីង ស្រីនាង', 'Aunt Sreyneang'),
        entries: [
          debt(600, 4, n('មីកញ្ចប់', 'Noodles')),
          debt(600, 1, '', paid: true),
        ],
      ),
    ]);
    _changed();
  }

  static int _weightedPick(Random rnd, List<int> weights) {
    final total = weights.reduce((a, b) => a + b);
    var r = rnd.nextInt(total);
    for (var i = 0; i < weights.length; i++) {
      r -= weights[i];
      if (r < 0) return i;
    }
    return weights.length - 1;
  }

  // ------------------------------------------------------------ persistence

  String _newId(String prefix) =>
      '$prefix${now().microsecondsSinceEpoch.toRadixString(36)}${(_idCounter++).toRadixString(36)}';

  void _changed() {
    notifyListeners();
    final snapshot = jsonEncode(_toJson());
    _writeChain = _writeChain.then((_) async {
      try {
        await _storage.write(snapshot);
        saveFailed = false;
      } catch (e) {
        saveFailed = true;
        debugPrint('KBI: save failed: $e');
      }
    });
  }

  /// Completes when every pending save has finished (used by tests).
  Future<void> flush() => _writeChain;

  Map<String, dynamic> _toJson() => {
        'version': 1,
        'settings': _settings.toJson(),
        'txns': _txns.map((t) => t.toJson()).toList(),
        'products': _products.map((p) => p.toJson()).toList(),
        'customers': _customers.map((c) => c.toJson()).toList(),
        'suppliers': _suppliers.map((s) => s.toJson()).toList(),
      };

  void _fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> list(String k) =>
        ((j[k] as List?) ?? const []).cast<Map<String, dynamic>>();
    final settings = BusinessSettings.fromJson(
        (j['settings'] as Map<String, dynamic>?) ?? const {});
    final txns = list('txns').map(Txn.fromJson).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final products = list('products').map(Product.fromJson).toList();
    final customers = list('customers').map(Customer.fromJson).toList();
    final suppliers = list('suppliers').map(Supplier.fromJson).toList();
    // Only assign once everything parsed, so a bad file can't half-load.
    _settings = settings;
    _txns
      ..clear()
      ..addAll(txns);
    _products
      ..clear()
      ..addAll(products);
    _customers
      ..clear()
      ..addAll(customers);
    _suppliers
      ..clear()
      ..addAll(suppliers);
  }
}
