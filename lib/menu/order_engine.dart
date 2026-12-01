import 'dart:convert';
import 'dart:math';

import 'menu_models.dart';

/// What a customer or staff member asks to order. Deliberately contains NO
/// prices: the engine always prices orders from the current menu, so a
/// tampered client can never change what is charged.
class LineRequest {
  const LineRequest({
    required this.itemId,
    required this.quantity,
    this.choices = const {},
    this.note = '',
  });

  final String itemId;
  final int quantity;

  /// groupId → chosen choice ids.
  final Map<String, List<String>> choices;
  final String note;
}

class OrderRequest {
  const OrderRequest({
    required this.source,
    required this.fulfillment,
    required this.idempotencyKey,
    required this.lines,
    this.tableToken,
    this.tableId,
    this.note = '',
    this.customerName = '',
    this.customerPhone = '',
  });

  final OrderSource source;
  final Fulfillment fulfillment;

  /// Unique per checkout attempt. Re-sending the same key returns the
  /// original order instead of creating a duplicate.
  final String idempotencyKey;
  final List<LineRequest> lines;

  /// Required for [OrderSource.tableQr]: the secret token from the QR code.
  final String? tableToken;

  /// Staff orders may pick a table directly.
  final String? tableId;
  final String note;
  final String customerName;

  /// Optional, for pickup orders from the customer's phone.
  final String customerPhone;
}

enum OrderError {
  orderingClosed,
  emptyOrder,
  tooManyLines,
  invalidQuantity,
  itemNotFound,
  itemUnavailable,
  optionMissing,
  optionInvalid,
  optionUnavailable,
  tooManyOptions,
  tableRequired,
  tableInvalid,
  tableInactive,
  rateLimited,
  noteTooLong,
  invalidKey,
  invalidTransition,
  notEnoughStock,
}

class OrderException implements Exception {
  const OrderException(this.code, {this.itemId, this.groupId, this.detail});

  final OrderError code;
  final String? itemId;
  final String? groupId;
  final String? detail;

  @override
  String toString() =>
      'OrderException(${code.name}${itemId != null ? ', item $itemId' : ''}'
      '${groupId != null ? ', group $groupId' : ''}'
      '${detail != null ? ', $detail' : ''})';
}

/// Read-only view of the menu the engine validates against.
abstract class MenuCatalog {
  MenuItem? itemById(String id);
  MenuCategory? categoryById(String id);
  DiningTable? tableById(String id);
  DiningTable? tableByToken(String token);
}

/// Pure ordering rules shared by every channel (table QR, staff, online).
class OrderEngine {
  OrderEngine._();

  static const maxLines = 50;
  static const maxQuantity = 99;
  static const maxNoteLength = 200;
  static const rateWindow = Duration(minutes: 10);

  // ------------------------------------------------------------ validation

  /// Prices one line from the menu. Throws [OrderException] when the item
  /// cannot be ordered as requested.
  static OrderLine priceLine(MenuCatalog menu, LineRequest req) {
    if (req.quantity < 1 || req.quantity > maxQuantity) {
      throw OrderException(OrderError.invalidQuantity, itemId: req.itemId);
    }
    if (req.note.length > maxNoteLength) {
      throw OrderException(OrderError.noteTooLong, itemId: req.itemId);
    }
    final item = menu.itemById(req.itemId);
    if (item == null) {
      throw OrderException(OrderError.itemNotFound, itemId: req.itemId);
    }
    final category = menu.categoryById(item.categoryId);
    if (!item.published || category == null || !category.visible) {
      // Hidden items are treated as not existing for ordering.
      throw OrderException(OrderError.itemNotFound, itemId: item.id);
    }
    if (!item.available) {
      throw OrderException(OrderError.itemUnavailable, itemId: item.id);
    }

    // Every requested group must exist on the item.
    for (final gid in req.choices.keys) {
      if (item.groupById(gid) == null) {
        throw OrderException(OrderError.optionInvalid,
            itemId: item.id, groupId: gid);
      }
    }

    final selected = <SelectedOption>[];
    for (final group in item.groups) {
      final ids = req.choices[group.id] ?? const <String>[];
      if (ids.toSet().length != ids.length) {
        throw OrderException(OrderError.optionInvalid,
            itemId: item.id, groupId: group.id);
      }
      if (ids.length < group.minSelect) {
        throw OrderException(OrderError.optionMissing,
            itemId: item.id, groupId: group.id);
      }
      if (ids.length > group.maxSelect) {
        throw OrderException(OrderError.tooManyOptions,
            itemId: item.id, groupId: group.id);
      }
      for (final cid in ids) {
        final choice = group.choiceById(cid);
        if (choice == null) {
          throw OrderException(OrderError.optionInvalid,
              itemId: item.id, groupId: group.id);
        }
        if (!choice.available) {
          throw OrderException(OrderError.optionUnavailable,
              itemId: item.id, groupId: group.id);
        }
        selected.add(SelectedOption(
          groupId: group.id,
          choiceId: choice.id,
          groupName: group.name,
          choiceName: choice.name,
          priceDeltaCents: choice.priceDeltaCents,
        ));
      }
    }

    return OrderLine(
      itemId: item.id,
      name: item.name,
      basePriceCents: item.priceCents,
      quantity: req.quantity,
      options: selected,
      note: req.note.trim(),
      productId: item.productId,
    );
  }

  /// Validates a whole request and returns the priced lines plus the table
  /// the order belongs to (if any).
  ///
  /// [recentQrOrdersForTable] returns when each recent QR order for a table
  /// was created; used for rate limiting.
  static ({List<OrderLine> lines, DiningTable? table}) validate({
    required MenuCatalog menu,
    required MenuSettings settings,
    required OrderRequest request,
    required DateTime now,
    required Iterable<DateTime> Function(String tableId) recentQrOrdersForTable,
  }) {
    if (!settings.orderingOpen) {
      throw const OrderException(OrderError.orderingClosed);
    }
    if (!isValidKey(request.idempotencyKey)) {
      throw const OrderException(OrderError.invalidKey);
    }
    if (request.lines.isEmpty) {
      throw const OrderException(OrderError.emptyOrder);
    }
    if (request.lines.length > maxLines) {
      throw const OrderException(OrderError.tooManyLines);
    }
    if (request.note.length > maxNoteLength ||
        request.customerName.length > maxNoteLength) {
      throw const OrderException(OrderError.noteTooLong);
    }

    DiningTable? table;
    switch (request.source) {
      case OrderSource.tableQr:
        // The table comes ONLY from the secret QR token, never from an id the
        // client chose, so customers cannot order "for" another table.
        final token = request.tableToken;
        if (token == null || token.isEmpty) {
          throw const OrderException(OrderError.tableRequired);
        }
        table = menu.tableByToken(token);
        if (table == null) throw const OrderException(OrderError.tableInvalid);
        if (!table.active) throw const OrderException(OrderError.tableInactive);
        final since = now.subtract(rateWindow);
        final recent = recentQrOrdersForTable(table.id)
            .where((t) => t.isAfter(since))
            .length;
        if (recent >= settings.maxQrOrdersPerTableWindow) {
          throw const OrderException(OrderError.rateLimited);
        }
      case OrderSource.staff:
        final id = request.tableId;
        if (id != null) {
          table = menu.tableById(id);
          if (table == null) {
            throw const OrderException(OrderError.tableInvalid);
          }
          if (!table.active) {
            throw const OrderException(OrderError.tableInactive);
          }
        }
      case OrderSource.online:
      case OrderSource.telegram:
        if (request.tableId != null || request.tableToken != null) {
          throw const OrderException(OrderError.tableInvalid);
        }
    }

    final lines = [for (final l in request.lines) priceLine(menu, l)];
    return (lines: lines, table: table);
  }

  // -------------------------------------------------------- status changes

  static const _transitions = <OrderStatus, Set<OrderStatus>>{
    OrderStatus.newOrder: {
      OrderStatus.accepted,
      OrderStatus.rejected,
      OrderStatus.cancelled,
    },
    OrderStatus.accepted: {
      OrderStatus.preparing,
      OrderStatus.ready,
      OrderStatus.cancelled,
    },
    OrderStatus.preparing: {OrderStatus.ready, OrderStatus.cancelled},
    OrderStatus.ready: {
      OrderStatus.served,
      OrderStatus.completed,
      OrderStatus.cancelled,
    },
    OrderStatus.served: {OrderStatus.completed},
    OrderStatus.completed: {},
    OrderStatus.rejected: {},
    OrderStatus.cancelled: {},
  };

  static bool canTransition(
    OrderStatus from,
    OrderStatus to, {
    Fulfillment fulfillment = Fulfillment.dineIn,
  }) {
    if (to == OrderStatus.served && fulfillment != Fulfillment.dineIn) {
      return false;
    }
    return _transitions[from]!.contains(to);
  }

  /// The forward step staff normally take next (null when finished).
  static OrderStatus? primaryNext(OrderStatus from, Fulfillment f) =>
      switch (from) {
        OrderStatus.newOrder => OrderStatus.accepted,
        OrderStatus.accepted => OrderStatus.preparing,
        OrderStatus.preparing => OrderStatus.ready,
        OrderStatus.ready =>
          f == Fulfillment.dineIn ? OrderStatus.served : OrderStatus.completed,
        OrderStatus.served => OrderStatus.completed,
        _ => null,
      };

  // ------------------------------------------------------------- QR tokens

  /// 128 random bits, URL-safe. Unguessable, so a QR code cannot be forged
  /// by counting table numbers.
  static String newToken([Random? random]) {
    final r = random ?? Random.secure();
    final bytes = List<int>.generate(16, (_) => r.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  /// Idempotency keys: 16–64 URL-safe characters.
  static bool isValidKey(String key) =>
      RegExp(r'^[A-Za-z0-9_-]{16,64}$').hasMatch(key);

  /// Link printed in a table QR code, or null while no web menu address is
  /// set up. Format: {base}/m/{shopId}?t={token}
  static String? tableUrl(MenuSettings settings, DiningTable table) {
    final base = normaliseBaseUrl(settings.publicBaseUrl);
    if (base == null) return null;
    return '$base/m/${Uri.encodeComponent(settings.shopId)}'
        '?t=${Uri.encodeQueryComponent(table.qrToken)}';
  }

  /// Link to the shop's public menu (no table), or null if not set up.
  static String? shopUrl(MenuSettings settings) {
    final base = normaliseBaseUrl(settings.publicBaseUrl);
    if (base == null) return null;
    return '$base/m/${Uri.encodeComponent(settings.shopId)}';
  }

  /// Accepts https:// addresses, plus http:// for localhost or private LAN
  /// addresses (e.g. local Docker testing from a phone). Returns the address
  /// without a trailing slash, or null.
  static String? normaliseBaseUrl(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return null;
    // A bare "host[:port][/path]" typed without a scheme: assume http:// for
    // localhost / LAN hosts and https:// for anything else. Strings that
    // already carry a scheme (https://, javascript:, ftp://) are left alone.
    if (!s.contains('://') &&
        RegExp(r'^[A-Za-z0-9.-]+(:\d{1,5})?(/.*)?$').hasMatch(s)) {
      final host = s.split(RegExp(r'[:/]')).first;
      s = '${_isLocalHost(host) ? 'http' : 'https'}://$s';
    }
    final uri = Uri.tryParse(s);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme != 'https' &&
        !(uri.scheme == 'http' && _isLocalHost(uri.host))) {
      return null;
    }
    if (uri.hasQuery || uri.hasFragment) return null;
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  static bool _isLocalHost(String host) {
    if (host == 'localhost' || host == '127.0.0.1' || host.endsWith('.local')) {
      return true;
    }
    final m = RegExp(r'^(\d+)\.(\d+)\.(\d+)\.(\d+)$').firstMatch(host);
    if (m == null) return false;
    final a = int.parse(m.group(1)!);
    final b = int.parse(m.group(2)!);
    return a == 10 ||
        (a == 192 && b == 168) ||
        (a == 172 && b >= 16 && b <= 31);
  }
}
