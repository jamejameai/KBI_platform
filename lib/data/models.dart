/// Core data models for KBI.
///
/// Money rule: every amount is stored as an integer number of US cents
/// (`amountCents`). Riel amounts are converted once, at the moment they are
/// recorded, using the exchange rate in [BusinessSettings.khrPerUsd]. The
/// amount exactly as the owner entered it is kept in `originalMinor` +
/// `currency` so it can always be shown back to them.
library;

enum TxnType { sale, expense }

enum Currency { usd, khr }

enum SubscriptionPlan {
  basic,
  stockReports,
  aiAssistant,
  advanced;

  int get monthlyUsd => switch (this) {
        SubscriptionPlan.basic => 0,
        SubscriptionPlan.stockReports => 3,
        SubscriptionPlan.aiAssistant => 5,
        SubscriptionPlan.advanced => 10,
      };

  /// AI product image background removal / studio cleanup is available on
  /// AI Assistant ($5) and Advanced ($10) plans.
  bool get hasAiImageStudio =>
      this == SubscriptionPlan.aiAssistant || this == SubscriptionPlan.advanced;
}

/// One stock item sold inside a multi-item [Txn].
class TxnItem {
  const TxnItem({
    required this.productId,
    required this.name,
    required this.unit,
    required this.quantity,
    required this.unitPriceCents,
    required this.totalCents,
  });

  final String productId;
  final String name;
  final String unit;
  final int quantity;
  final int unitPriceCents;
  final int totalCents;

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'name': name,
        'unit': unit,
        'quantity': quantity,
        'unitPriceCents': unitPriceCents,
        'totalCents': totalCents,
      };

  factory TxnItem.fromJson(Map<String, dynamic> j) => TxnItem(
        productId: j['productId'] as String,
        name: (j['name'] as String?) ?? '',
        unit: (j['unit'] as String?) ?? '',
        quantity: j['quantity'] as int,
        unitPriceCents: j['unitPriceCents'] as int,
        totalCents: j['totalCents'] as int,
      );
}

/// One sale or one expense.
class Txn {
  const Txn({
    required this.id,
    required this.type,
    required this.amountCents,
    required this.currency,
    required this.originalMinor,
    required this.date,
    this.note = '',
    this.productId,
    this.quantity,
    this.items = const [],
    this.receiptFile,
  });

  final String id;
  final TxnType type;

  /// Normalised amount in US cents. Always > 0.
  final int amountCents;

  /// Currency the owner used when recording.
  final Currency currency;

  /// Amount as entered: US cents when [currency] is usd, riel when khr.
  final int originalMinor;

  final DateTime date;
  final String note;

  /// Set when this sale came from selling a single product in Stock.
  final String? productId;
  final int? quantity;

  /// Set when this sale came from selling one or more products from Stock.
  final List<TxnItem> items;

  /// File name (not full path) of a receipt photo in the app's receipts folder.
  final String? receiptFile;

  bool get isSale => type == TxnType.sale;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amountCents': amountCents,
        'currency': currency.name,
        'originalMinor': originalMinor,
        'date': date.toIso8601String(),
        'note': note,
        if (productId != null) 'productId': productId,
        if (quantity != null) 'quantity': quantity,
        if (items.isNotEmpty)
          'items': items.map((i) => i.toJson()).toList(),
        if (receiptFile != null) 'receiptFile': receiptFile,
      };

  factory Txn.fromJson(Map<String, dynamic> j) => Txn(
        id: j['id'] as String,
        type: TxnType.values.byName(j['type'] as String),
        amountCents: j['amountCents'] as int,
        currency: Currency.values.byName(j['currency'] as String),
        originalMinor: j['originalMinor'] as int,
        date: DateTime.parse(j['date'] as String),
        note: (j['note'] as String?) ?? '',
        productId: j['productId'] as String?,
        quantity: j['quantity'] as int?,
        items: ((j['items'] as List?) ?? const [])
            .map((e) => TxnItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        receiptFile: j['receiptFile'] as String?,
      );
}

/// A product the shop sells and keeps in stock.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.unit,
    required this.stock,
    required this.lowStockAt,
    required this.priceCents,
    required this.costCents,
    this.supplierId,
    this.photoFile,
  });

  final String id;
  final String name;

  /// e.g. "ដប", "កេស", "kg".
  final String unit;
  final int stock;

  /// Warn when [stock] is at or below this number.
  final int lowStockAt;

  /// Selling price per unit (US cents).
  final int priceCents;

  /// Buying cost per unit (US cents).
  final int costCents;
  final String? supplierId;

  /// File name (not full path) of the product image in product_photos.
  final String? photoFile;

  bool get isLow => stock <= lowStockAt;

  Product copyWith({
    String? name,
    String? unit,
    int? stock,
    int? lowStockAt,
    int? priceCents,
    int? costCents,
    String? supplierId,
    bool clearSupplier = false,
    String? photoFile,
    bool clearPhoto = false,
  }) =>
      Product(
        id: id,
        name: name ?? this.name,
        unit: unit ?? this.unit,
        stock: stock ?? this.stock,
        lowStockAt: lowStockAt ?? this.lowStockAt,
        priceCents: priceCents ?? this.priceCents,
        costCents: costCents ?? this.costCents,
        supplierId: clearSupplier ? null : (supplierId ?? this.supplierId),
        photoFile: clearPhoto ? null : (photoFile ?? this.photoFile),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'unit': unit,
        'stock': stock,
        'lowStockAt': lowStockAt,
        'priceCents': priceCents,
        'costCents': costCents,
        if (supplierId != null) 'supplierId': supplierId,
        if (photoFile != null) 'photoFile': photoFile,
      };

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: j['id'] as String,
        name: j['name'] as String,
        unit: (j['unit'] as String?) ?? '',
        stock: j['stock'] as int,
        lowStockAt: j['lowStockAt'] as int,
        priceCents: j['priceCents'] as int,
        costCents: j['costCents'] as int,
        supplierId: j['supplierId'] as String?,
        photoFile: j['photoFile'] as String?,
      );
}

/// One line in a customer's debt history.
class DebtEntry {
  const DebtEntry({
    required this.id,
    required this.amountCents,
    required this.isPayment,
    required this.date,
    this.note = '',
  });

  final String id;

  /// Always > 0. Direction is given by [isPayment].
  final int amountCents;

  /// true = customer paid back, false = customer took goods on credit.
  final bool isPayment;
  final DateTime date;
  final String note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'amountCents': amountCents,
        'isPayment': isPayment,
        'date': date.toIso8601String(),
        'note': note,
      };

  factory DebtEntry.fromJson(Map<String, dynamic> j) => DebtEntry(
        id: j['id'] as String,
        amountCents: j['amountCents'] as int,
        isPayment: j['isPayment'] as bool,
        date: DateTime.parse(j['date'] as String),
        note: (j['note'] as String?) ?? '',
      );
}

/// A customer who buys on credit.
class Customer {
  const Customer({
    required this.id,
    required this.name,
    this.phone = '',
    this.entries = const [],
  });

  final String id;
  final String name;
  final String phone;
  final List<DebtEntry> entries;

  /// What the customer still owes (US cents).
  int get balanceCents {
    var total = 0;
    for (final e in entries) {
      total += e.isPayment ? -e.amountCents : e.amountCents;
    }
    return total;
  }

  DateTime? get lastActivity => entries.isEmpty
      ? null
      : entries.map((e) => e.date).reduce((a, b) => a.isAfter(b) ? a : b);

  Customer copyWith({String? name, String? phone, List<DebtEntry>? entries}) =>
      Customer(
        id: id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        entries: entries ?? this.entries,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'entries': entries.map((e) => e.toJson()).toList(),
      };

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
        id: j['id'] as String,
        name: j['name'] as String,
        phone: (j['phone'] as String?) ?? '',
        entries: ((j['entries'] as List?) ?? const [])
            .map((e) => DebtEntry.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Someone the shop buys stock from.
class Supplier {
  const Supplier({
    required this.id,
    required this.name,
    this.phone = '',
    this.supplies = '',
  });

  final String id;
  final String name;
  final String phone;

  /// Free text: what they supply.
  final String supplies;

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'phone': phone, 'supplies': supplies};

  factory Supplier.fromJson(Map<String, dynamic> j) => Supplier(
        id: j['id'] as String,
        name: j['name'] as String,
        phone: (j['phone'] as String?) ?? '',
        supplies: (j['supplies'] as String?) ?? '',
      );
}

class BusinessSettings {
  const BusinessSettings({
    this.businessName = '',
    this.languageCode = 'km',
    this.khrPerUsd = 4000,
    this.onboarded = false,
    this.plan = SubscriptionPlan.basic,
    this.ownerName = '',
    this.businessType = '',
    this.shopPhone = '',
    this.shopAddress = '',
    this.shopHours = '',
    this.ownerNotes = '',
    this.shopLogoFile,
    this.shopBannerFile,
  });

  final String businessName;

  /// 'km' or 'en'.
  final String languageCode;

  /// Riel per 1 US dollar, used to convert riel records.
  final int khrPerUsd;
  final bool onboarded;
  final SubscriptionPlan plan;

  /// Owner & shop profile used by Angkor Intelligence for tailored analysis.
  final String ownerName;
  final String businessType;
  final String shopPhone;
  final String shopAddress;
  final String shopHours;

  /// Free-form shop notes, rules, promotions, or reminders.
  final String ownerNotes;

  /// Custom shop brand logo and cover banner filenames in `shop_photos/`.
  final String? shopLogoFile;
  final String? shopBannerFile;

  bool get isKhmer => languageCode == 'km';

  BusinessSettings copyWith({
    String? businessName,
    String? languageCode,
    int? khrPerUsd,
    bool? onboarded,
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
  }) =>
      BusinessSettings(
        businessName: businessName ?? this.businessName,
        languageCode: languageCode ?? this.languageCode,
        khrPerUsd: khrPerUsd ?? this.khrPerUsd,
        onboarded: onboarded ?? this.onboarded,
        plan: plan ?? this.plan,
        ownerName: ownerName ?? this.ownerName,
        businessType: businessType ?? this.businessType,
        shopPhone: shopPhone ?? this.shopPhone,
        shopAddress: shopAddress ?? this.shopAddress,
        shopHours: shopHours ?? this.shopHours,
        ownerNotes: ownerNotes ?? this.ownerNotes,
        shopLogoFile:
            clearShopLogo ? null : (shopLogoFile ?? this.shopLogoFile),
        shopBannerFile:
            clearShopBanner ? null : (shopBannerFile ?? this.shopBannerFile),
      );

  Map<String, dynamic> toJson() => {
        'businessName': businessName,
        'languageCode': languageCode,
        'khrPerUsd': khrPerUsd,
        'onboarded': onboarded,
        'plan': plan.name,
        if (ownerName.isNotEmpty) 'ownerName': ownerName,
        if (businessType.isNotEmpty) 'businessType': businessType,
        if (shopPhone.isNotEmpty) 'shopPhone': shopPhone,
        if (shopAddress.isNotEmpty) 'shopAddress': shopAddress,
        if (shopHours.isNotEmpty) 'shopHours': shopHours,
        if (ownerNotes.isNotEmpty) 'ownerNotes': ownerNotes,
        if (shopLogoFile != null) 'shopLogoFile': shopLogoFile,
        if (shopBannerFile != null) 'shopBannerFile': shopBannerFile,
      };

  factory BusinessSettings.fromJson(Map<String, dynamic> j) {
    final planName = j['plan'] as String?;
    final plan = SubscriptionPlan.values
            .where((p) => p.name == planName)
            .firstOrNull ??
        SubscriptionPlan.basic;
    return BusinessSettings(
      businessName: (j['businessName'] as String?) ?? '',
      languageCode: (j['languageCode'] as String?) ?? 'km',
      khrPerUsd: (j['khrPerUsd'] as int?) ?? 4000,
      onboarded: (j['onboarded'] as bool?) ?? false,
      plan: plan,
      ownerName: (j['ownerName'] as String?) ?? '',
      businessType: (j['businessType'] as String?) ?? '',
      shopPhone: (j['shopPhone'] as String?) ?? '',
      shopAddress: (j['shopAddress'] as String?) ?? '',
      shopHours: (j['shopHours'] as String?) ?? '',
      ownerNotes: (j['ownerNotes'] as String?) ?? '',
      shopLogoFile: j['shopLogoFile'] as String?,
      shopBannerFile: j['shopBannerFile'] as String?,
    );
  }
}
