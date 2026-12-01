/// Data models for the Digital Menu, table QR codes and the order engine.
///
/// Money rule (same as the rest of the app): every price is an integer number
/// of US cents. Order lines keep a snapshot of names and prices taken when the
/// order was placed, so later menu edits never change past orders.
library;

/// A short text kept in both Khmer and English. Either side may be empty;
/// [of] falls back to the other language so customers never see a blank.
class LocalText {
  const LocalText({this.km = '', this.en = ''});

  final String km;
  final String en;

  String of(bool isKm) {
    final primary = isKm ? km : en;
    if (primary.trim().isNotEmpty) return primary;
    return isKm ? en : km;
  }

  bool get isEmpty => km.trim().isEmpty && en.trim().isEmpty;

  /// Both languages, lower-cased, for search.
  String get searchable => '${km.toLowerCase()} ${en.toLowerCase()}';

  LocalText trimmed() => LocalText(km: km.trim(), en: en.trim());

  Map<String, dynamic> toJson() => {'km': km, 'en': en};

  factory LocalText.fromJson(Object? j) {
    if (j is String) return LocalText(km: j, en: j);
    final m = (j as Map<String, dynamic>?) ?? const {};
    return LocalText(
      km: (m['km'] as String?) ?? '',
      en: (m['en'] as String?) ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LocalText && other.km == km && other.en == en;

  @override
  int get hashCode => Object.hash(km, en);
}

class MenuCategory {
  const MenuCategory({
    required this.id,
    required this.name,
    this.visible = true,
  });

  final String id;
  final LocalText name;

  /// Hidden categories (and their items) are not shown to customers.
  final bool visible;

  MenuCategory copyWith({LocalText? name, bool? visible}) => MenuCategory(
        id: id,
        name: name ?? this.name,
        visible: visible ?? this.visible,
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name.toJson(), 'visible': visible};

  factory MenuCategory.fromJson(Map<String, dynamic> j) => MenuCategory(
        id: j['id'] as String,
        name: LocalText.fromJson(j['name']),
        visible: (j['visible'] as bool?) ?? true,
      );
}

/// One choice inside an option group, e.g. "Large (+$0.50)".
class OptionChoice {
  const OptionChoice({
    required this.id,
    required this.name,
    this.priceDeltaCents = 0,
    this.available = true,
    this.isDefault = false,
  });

  final String id;
  final LocalText name;

  /// Extra cost added to the item price. Never negative.
  final int priceDeltaCents;
  final bool available;

  /// Pre-selected when the customer opens the item.
  final bool isDefault;

  OptionChoice copyWith({
    LocalText? name,
    int? priceDeltaCents,
    bool? available,
    bool? isDefault,
  }) =>
      OptionChoice(
        id: id,
        name: name ?? this.name,
        priceDeltaCents: priceDeltaCents ?? this.priceDeltaCents,
        available: available ?? this.available,
        isDefault: isDefault ?? this.isDefault,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name.toJson(),
        'priceDeltaCents': priceDeltaCents,
        'available': available,
        'isDefault': isDefault,
      };

  factory OptionChoice.fromJson(Map<String, dynamic> j) => OptionChoice(
        id: j['id'] as String,
        name: LocalText.fromJson(j['name']),
        priceDeltaCents: (j['priceDeltaCents'] as int?) ?? 0,
        available: (j['available'] as bool?) ?? true,
        isDefault: (j['isDefault'] as bool?) ?? false,
      );
}

/// A set of choices for an item, e.g. Size, Sugar level, Ice, Add-ons.
///
/// [minSelect] = 0 means optional. [maxSelect] = 1 means "pick one".
class OptionGroup {
  const OptionGroup({
    required this.id,
    required this.name,
    required this.choices,
    this.minSelect = 0,
    this.maxSelect = 1,
  });

  final String id;
  final LocalText name;
  final List<OptionChoice> choices;
  final int minSelect;
  final int maxSelect;

  bool get isRequired => minSelect > 0;
  bool get isSingle => maxSelect == 1;

  OptionChoice? choiceById(String id) =>
      choices.where((c) => c.id == id).firstOrNull;

  OptionGroup copyWith({
    LocalText? name,
    List<OptionChoice>? choices,
    int? minSelect,
    int? maxSelect,
  }) =>
      OptionGroup(
        id: id,
        name: name ?? this.name,
        choices: choices ?? this.choices,
        minSelect: minSelect ?? this.minSelect,
        maxSelect: maxSelect ?? this.maxSelect,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name.toJson(),
        'minSelect': minSelect,
        'maxSelect': maxSelect,
        'choices': choices.map((c) => c.toJson()).toList(),
      };

  factory OptionGroup.fromJson(Map<String, dynamic> j) => OptionGroup(
        id: j['id'] as String,
        name: LocalText.fromJson(j['name']),
        minSelect: (j['minSelect'] as int?) ?? 0,
        maxSelect: (j['maxSelect'] as int?) ?? 1,
        choices: ((j['choices'] as List?) ?? const [])
            .map((c) => OptionChoice.fromJson(c as Map<String, dynamic>))
            .toList(),
      );
}

class MenuItem {
  const MenuItem({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.priceCents,
    this.description = const LocalText(),
    this.available = true,
    this.published = true,
    this.photoFile,
    this.productId,
    this.groups = const [],
  });

  final String id;
  final String categoryId;
  final LocalText name;
  final LocalText description;

  /// Base price in US cents (before options).
  final int priceCents;

  /// false = "sold out" today: shown greyed out, cannot be ordered.
  final bool available;

  /// false = hidden from the menu completely (draft or archived).
  final bool published;

  /// File name of the photo in the app's menu photo folder.
  final String? photoFile;

  /// Linked Stock product. When set, completing an order lowers its stock.
  final String? productId;

  final List<OptionGroup> groups;

  OptionGroup? groupById(String id) =>
      groups.where((g) => g.id == id).firstOrNull;

  MenuItem copyWith({
    String? categoryId,
    LocalText? name,
    LocalText? description,
    int? priceCents,
    bool? available,
    bool? published,
    String? photoFile,
    bool clearPhoto = false,
    String? productId,
    bool clearProduct = false,
    List<OptionGroup>? groups,
  }) =>
      MenuItem(
        id: id,
        categoryId: categoryId ?? this.categoryId,
        name: name ?? this.name,
        description: description ?? this.description,
        priceCents: priceCents ?? this.priceCents,
        available: available ?? this.available,
        published: published ?? this.published,
        photoFile: clearPhoto ? null : (photoFile ?? this.photoFile),
        productId: clearProduct ? null : (productId ?? this.productId),
        groups: groups ?? this.groups,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'categoryId': categoryId,
        'name': name.toJson(),
        'description': description.toJson(),
        'priceCents': priceCents,
        'available': available,
        'published': published,
        if (photoFile != null) 'photoFile': photoFile,
        if (productId != null) 'productId': productId,
        'groups': groups.map((g) => g.toJson()).toList(),
      };

  factory MenuItem.fromJson(Map<String, dynamic> j) => MenuItem(
        id: j['id'] as String,
        categoryId: j['categoryId'] as String,
        name: LocalText.fromJson(j['name']),
        description: LocalText.fromJson(j['description']),
        priceCents: j['priceCents'] as int,
        available: (j['available'] as bool?) ?? true,
        published: (j['published'] as bool?) ?? true,
        photoFile: j['photoFile'] as String?,
        productId: j['productId'] as String?,
        groups: ((j['groups'] as List?) ?? const [])
            .map((g) => OptionGroup.fromJson(g as Map<String, dynamic>))
            .toList(),
      );
}

/// A table (or any fixed ordering spot) with its own QR code.
class DiningTable {
  const DiningTable({
    required this.id,
    required this.name,
    required this.qrToken,
    this.area = '',
    this.active = true,
  });

  final String id;
  final String name;

  /// e.g. "Inside", "Terrace". Free text, optional.
  final String area;

  /// Secret, unguessable id printed in the QR code. Regenerating it
  /// invalidates printed codes for this table.
  final String qrToken;

  /// Inactive tables cannot receive orders.
  final bool active;

  DiningTable copyWith({
    String? name,
    String? area,
    String? qrToken,
    bool? active,
  }) =>
      DiningTable(
        id: id,
        name: name ?? this.name,
        area: area ?? this.area,
        qrToken: qrToken ?? this.qrToken,
        active: active ?? this.active,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'area': area,
        'qrToken': qrToken,
        'active': active,
      };

  factory DiningTable.fromJson(Map<String, dynamic> j) => DiningTable(
        id: j['id'] as String,
        name: j['name'] as String,
        area: (j['area'] as String?) ?? '',
        qrToken: j['qrToken'] as String,
        active: (j['active'] as bool?) ?? true,
      );
}

/// Where an order came from. Every channel goes through the same engine.
enum OrderSource {
  /// Customer scanned a table QR code.
  tableQr,

  /// Staff took the order on this device (counter / waiter).
  staff,

  /// Public online storefront.
  online,

  /// Customer ordered inside the KBI Telegram Mini App.
  telegram,
}

enum Fulfillment { dineIn, takeaway }

enum OrderStatus {
  newOrder,
  accepted,
  rejected,
  preparing,
  ready,
  served,
  completed,
  cancelled,
}

enum PaymentStatus { unpaid, paid }

/// How the money was taken. Digital payments are confirmed by a staff member
/// looking at their banking app; the app never assumes a payment succeeded.
enum PaymentMethod { cash, khqrCheckedByStaff }

class SelectedOption {
  const SelectedOption({
    required this.groupId,
    required this.choiceId,
    required this.groupName,
    required this.choiceName,
    required this.priceDeltaCents,
  });

  final String groupId;
  final String choiceId;
  final LocalText groupName;
  final LocalText choiceName;
  final int priceDeltaCents;

  Map<String, dynamic> toJson() => {
        'groupId': groupId,
        'choiceId': choiceId,
        'groupName': groupName.toJson(),
        'choiceName': choiceName.toJson(),
        'priceDeltaCents': priceDeltaCents,
      };

  factory SelectedOption.fromJson(Map<String, dynamic> j) => SelectedOption(
        groupId: j['groupId'] as String,
        choiceId: j['choiceId'] as String,
        groupName: LocalText.fromJson(j['groupName']),
        choiceName: LocalText.fromJson(j['choiceName']),
        priceDeltaCents: j['priceDeltaCents'] as int,
      );
}

class OrderLine {
  const OrderLine({
    required this.itemId,
    required this.name,
    required this.basePriceCents,
    required this.quantity,
    this.options = const [],
    this.note = '',
    this.productId,
  });

  final String itemId;
  final LocalText name;
  final int basePriceCents;
  final int quantity;
  final List<SelectedOption> options;
  final String note;

  /// Stock product linked at the time of ordering.
  final String? productId;

  int get unitPriceCents =>
      basePriceCents + options.fold(0, (sum, o) => sum + o.priceDeltaCents);

  int get totalCents => unitPriceCents * quantity;

  Map<String, dynamic> toJson() => {
        'itemId': itemId,
        'name': name.toJson(),
        'basePriceCents': basePriceCents,
        'quantity': quantity,
        'options': options.map((o) => o.toJson()).toList(),
        'note': note,
        if (productId != null) 'productId': productId,
      };

  factory OrderLine.fromJson(Map<String, dynamic> j) => OrderLine(
        itemId: j['itemId'] as String,
        name: LocalText.fromJson(j['name']),
        basePriceCents: j['basePriceCents'] as int,
        quantity: j['quantity'] as int,
        options: ((j['options'] as List?) ?? const [])
            .map((o) => SelectedOption.fromJson(o as Map<String, dynamic>))
            .toList(),
        note: (j['note'] as String?) ?? '',
        productId: j['productId'] as String?,
      );
}

class StatusChange {
  const StatusChange(this.status, this.at);
  final OrderStatus status;
  final DateTime at;

  Map<String, dynamic> toJson() =>
      {'status': status.name, 'at': at.toIso8601String()};

  factory StatusChange.fromJson(Map<String, dynamic> j) => StatusChange(
        OrderStatus.values.byName(j['status'] as String),
        DateTime.parse(j['at'] as String),
      );
}

class MenuOrder {
  const MenuOrder({
    required this.id,
    required this.number,
    required this.source,
    required this.fulfillment,
    required this.lines,
    required this.createdAt,
    required this.history,
    required this.idempotencyKey,
    this.tableId,
    this.tableName,
    this.note = '',
    this.customerName = '',
    this.paymentStatus = PaymentStatus.unpaid,
    this.paymentMethod,
    this.saleTxnIds = const [],
    this.remoteId,
    this.customerPhone = '',
  });

  final String id;

  /// Server id when the order lives online (QR / web / synced staff order).
  /// Null for orders that exist only on this phone.
  final String? remoteId;
  final String customerPhone;

  bool get isRemote => remoteId != null;

  /// Daily ticket number shown to staff and customers (1, 2, 3 …).
  final int number;
  final OrderSource source;
  final Fulfillment fulfillment;
  final List<OrderLine> lines;
  final DateTime createdAt;
  final List<StatusChange> history;
  final String idempotencyKey;
  final String? tableId;

  /// Table name at the time of ordering.
  final String? tableName;
  final String note;
  final String customerName;
  final PaymentStatus paymentStatus;
  final PaymentMethod? paymentMethod;

  /// Sales records created in the main ledger when the order was completed.
  final List<String> saleTxnIds;

  OrderStatus get status => history.last.status;
  DateTime get updatedAt => history.last.at;

  int get totalCents => lines.fold(0, (sum, l) => sum + l.totalCents);
  int get itemCount => lines.fold(0, (sum, l) => sum + l.quantity);

  bool get isOpen =>
      status != OrderStatus.completed &&
      status != OrderStatus.rejected &&
      status != OrderStatus.cancelled;

  String get ticket => '#${number.toString().padLeft(3, '0')}';

  MenuOrder copyWith({
    List<StatusChange>? history,
    PaymentStatus? paymentStatus,
    PaymentMethod? paymentMethod,
    bool clearPayment = false,
    List<String>? saleTxnIds,
  }) =>
      MenuOrder(
        id: id,
        number: number,
        source: source,
        fulfillment: fulfillment,
        lines: lines,
        createdAt: createdAt,
        history: history ?? this.history,
        idempotencyKey: idempotencyKey,
        tableId: tableId,
        tableName: tableName,
        note: note,
        customerName: customerName,
        paymentStatus: paymentStatus ?? this.paymentStatus,
        paymentMethod: clearPayment ? null : (paymentMethod ?? this.paymentMethod),
        saleTxnIds: saleTxnIds ?? this.saleTxnIds,
        remoteId: remoteId,
        customerPhone: customerPhone,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'number': number,
        if (remoteId != null) 'remoteId': remoteId,
        if (customerPhone.isNotEmpty) 'customerPhone': customerPhone,
        'source': source.name,
        'fulfillment': fulfillment.name,
        'lines': lines.map((l) => l.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'history': history.map((h) => h.toJson()).toList(),
        'idempotencyKey': idempotencyKey,
        if (tableId != null) 'tableId': tableId,
        if (tableName != null) 'tableName': tableName,
        'note': note,
        'customerName': customerName,
        'paymentStatus': paymentStatus.name,
        if (paymentMethod != null) 'paymentMethod': paymentMethod!.name,
        'saleTxnIds': saleTxnIds,
      };

  factory MenuOrder.fromJson(Map<String, dynamic> j) => MenuOrder(
        id: j['id'] as String,
        number: j['number'] as int,
        source: OrderSource.values.byName(j['source'] as String),
        fulfillment: Fulfillment.values.byName(j['fulfillment'] as String),
        lines: ((j['lines'] as List?) ?? const [])
            .map((l) => OrderLine.fromJson(l as Map<String, dynamic>))
            .toList(),
        createdAt: DateTime.parse(j['createdAt'] as String),
        history: ((j['history'] as List?) ?? const [])
            .map((h) => StatusChange.fromJson(h as Map<String, dynamic>))
            .toList(),
        idempotencyKey: j['idempotencyKey'] as String,
        tableId: j['tableId'] as String?,
        tableName: j['tableName'] as String?,
        note: (j['note'] as String?) ?? '',
        customerName: (j['customerName'] as String?) ?? '',
        paymentStatus: PaymentStatus.values
            .byName((j['paymentStatus'] as String?) ?? 'unpaid'),
        paymentMethod: j['paymentMethod'] == null
            ? null
            : PaymentMethod.values.byName(j['paymentMethod'] as String),
        saleTxnIds:
            ((j['saleTxnIds'] as List?) ?? const []).cast<String>().toList(),
        remoteId: j['remoteId'] as String?,
        customerPhone: (j['customerPhone'] as String?) ?? '',
      );

  /// An order as returned by the backend (`kbi_order_json`). The server id
  /// is used as the local id too, so the same order is never stored twice.
  factory MenuOrder.fromRemote(Map<String, dynamic> j,
      {List<String> saleTxnIds = const []}) {
    final history = ((j['history'] as List?) ?? const [])
        .map((h) => StatusChange.fromJson(h as Map<String, dynamic>))
        .toList();
    final status = OrderStatus.values.byName(j['status'] as String);
    final updated = DateTime.parse(j['updatedAt'] as String).toLocal();
    return MenuOrder(
      id: j['id'] as String,
      remoteId: j['id'] as String,
      number: j['number'] as int,
      source: OrderSource.values
              .where((s) => s.name == j['source'])
              .firstOrNull ??
          OrderSource.online,
      fulfillment: Fulfillment.values.byName(j['fulfillment'] as String),
      lines: ((j['lines'] as List?) ?? const [])
          .map((l) => OrderLine.fromJson(l as Map<String, dynamic>))
          .toList(),
      createdAt: DateTime.parse(j['createdAt'] as String).toLocal(),
      history: [
        for (final h in history) StatusChange(h.status, h.at.toLocal()),
        // Always end on the server's current status.
        if (history.isEmpty || history.last.status != status)
          StatusChange(status, updated),
      ],
      idempotencyKey: j['idempotencyKey'] as String,
      tableId: j['tableId'] as String?,
      tableName: j['tableName'] as String?,
      note: (j['note'] as String?) ?? '',
      customerName: (j['customerName'] as String?) ?? '',
      customerPhone: (j['customerPhone'] as String?) ?? '',
      paymentStatus: PaymentStatus.values
          .byName((j['paymentStatus'] as String?) ?? 'unpaid'),
      paymentMethod: j['paymentMethod'] == null
          ? null
          : PaymentMethod.values.byName(j['paymentMethod'] as String),
      saleTxnIds: saleTxnIds,
    );
  }
}

/// Menu-wide settings.
class MenuSettings {
  const MenuSettings({
    required this.shopId,
    this.orderingOpen = true,
    this.publicBaseUrl = '',
    this.maxQrOrdersPerTableWindow = 5,
    this.webhookUrl = '',
  });

  /// Random public id for this shop's menu (used in QR links). Not secret.
  final String shopId;

  /// Owner can pause all new orders (e.g. kitchen closed).
  final bool orderingOpen;

  /// Web address of the hosted customer menu, e.g. https://kbi.app.
  /// Empty = online/QR self-ordering not set up yet.
  final String publicBaseUrl;

  /// Rate limit: max QR orders one table can place in 10 minutes.
  final int maxQrOrdersPerTableWindow;

  /// Optional outgoing webhook URL (e.g. Telegram bot, printer, external server).
  final String webhookUrl;

  bool get onlineConfigured => publicBaseUrl.trim().isNotEmpty;

  MenuSettings copyWith({
    String? shopId,
    bool? orderingOpen,
    String? publicBaseUrl,
    int? maxQrOrdersPerTableWindow,
    String? webhookUrl,
  }) =>
      MenuSettings(
        shopId: shopId ?? this.shopId,
        orderingOpen: orderingOpen ?? this.orderingOpen,
        publicBaseUrl: publicBaseUrl ?? this.publicBaseUrl,
        maxQrOrdersPerTableWindow:
            maxQrOrdersPerTableWindow ?? this.maxQrOrdersPerTableWindow,
        webhookUrl: webhookUrl ?? this.webhookUrl,
      );

  Map<String, dynamic> toJson() => {
        'shopId': shopId,
        'orderingOpen': orderingOpen,
        'publicBaseUrl': publicBaseUrl,
        'maxQrOrdersPerTableWindow': maxQrOrdersPerTableWindow,
        'webhookUrl': webhookUrl,
      };

  factory MenuSettings.fromJson(Map<String, dynamic> j) => MenuSettings(
        shopId: j['shopId'] as String,
        orderingOpen: (j['orderingOpen'] as bool?) ?? true,
        publicBaseUrl: (j['publicBaseUrl'] as String?) ?? '',
        maxQrOrdersPerTableWindow:
            (j['maxQrOrdersPerTableWindow'] as int?) ?? 5,
        webhookUrl: (j['webhookUrl'] as String?) ?? '',
      );
}
