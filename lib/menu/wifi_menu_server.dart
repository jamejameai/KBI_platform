/// The customer menu, served straight from this phone over the shop's Wi-Fi.
///
/// Owners never type a server address: the phone finds its own Wi-Fi
/// address, starts a tiny web server and puts that address in every table QR
/// code. A customer on the same Wi-Fi scans the code, the menu opens in their
/// browser, and the order lands in this phone's Digital Menu.
///
/// The page is the same customer web menu used by the hosted server
/// (`web_menu/`), so it speaks the same three calls: `get_public_menu`,
/// `place_order` and `get_order_status`. Every order is priced here by
/// [OrderEngine] from the current menu — the page never sends prices.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'menu_models.dart';
import 'menu_photos.dart';
import 'menu_store.dart';
import 'order_engine.dart';

/// Shop details the customer page shows, read fresh for every request.
typedef ShopInfo = ({String name, int khrPerUsd});

enum WifiMenuStatus {
  /// Not started yet.
  off,
  starting,

  /// Customers on the same Wi-Fi can scan and order.
  ready,

  /// The phone is not on Wi-Fi (or a hotspot).
  noWifi,

  /// The server could not start (e.g. every port is busy).
  failed,
}

/// An error answered to the customer page as `{"message": "kbi:<code>"}`.
class MenuApiError implements Exception {
  const MenuApiError(this.code, [this.status = 400]);
  final String code;
  final int status;

  @override
  String toString() => 'MenuApiError($code)';
}

/// The three calls the customer page makes, backed by the local [MenuStore].
/// Kept free of networking so it can be tested directly.
class WifiMenuApi {
  WifiMenuApi(this.store, this.shopInfo, {this.onNewOrder});

  final MenuStore store;
  final ShopInfo Function() shopInfo;
  final void Function(MenuOrder order)? onNewOrder;

  /// Pickup (no table) orders allowed per 10 minutes, across all customers.
  static const maxPickupOrdersPerWindow = 20;

  static final _keyPattern = RegExp(r'^[A-Za-z0-9_-]{16,64}$');

  Map<String, dynamic>? call(String fn, Map<String, dynamic> body) =>
      switch (fn) {
        'get_public_menu' => publicMenu(
            _str(body['p_public_id']), _str(body['p_table_token'])),
        'place_order' => placeOrder(body),
        'get_order_status' => orderStatus(_str(body['p_tracking_token'])),
        _ => throw const MenuApiError('unknown', 404),
      };

  Map<String, dynamic> publicMenu(String shopId, String tableToken) {
    _checkShop(shopId);
    if (!store.hasMenu) throw const MenuApiError('menuNotPublished');
    final table = tableToken.isEmpty ? null : store.tableByToken(tableToken);
    final cats = store.customerCategories;
    final catIds = {for (final c in cats) c.id};
    final info = shopInfo();
    return {
      'shop': {
        'publicId': store.settings.shopId,
        'name': info.name,
        'orderingOpen': store.settings.orderingOpen,
        'khrPerUsd': info.khrPerUsd,
      },
      'table':
          table == null ? null : {'name': table.name, 'active': table.active},
      'tableTokenValid': tableToken.isEmpty || table != null,
      'categories': [
        for (final c in cats) {'id': c.id, 'name': c.name.toJson()},
      ],
      'items': [
        for (final i in store.items)
          if (i.published && catIds.contains(i.categoryId))
            {
              'id': i.id,
              'categoryId': i.categoryId,
              'name': i.name.toJson(),
              'description': i.description.toJson(),
              if (i.photoFile != null && i.photoFile!.isNotEmpty)
                'imageUrl': '/img/${Uri.encodeComponent(i.id)}',
              'priceCents': i.priceCents,
              'available': i.available,
              'groups': [for (final g in i.groups) g.toJson()],
            },
      ],
    };
  }

  Map<String, dynamic> placeOrder(Map<String, dynamic> body) {
    _checkShop(_str(body['p_public_id']));
    final key = _str(body['p_idempotency_key']);
    if (!_keyPattern.hasMatch(key)) throw const MenuApiError('invalidKey');
    final token = _str(body['p_table_token']);
    final name = _str(body['p_customer_name']).trim();
    final phone = _str(body['p_customer_phone']).trim();
    final note = _str(body['p_note']);
    if (name.length > 60) throw const MenuApiError('noteTooLong');
    if (phone.isNotEmpty && !RegExp(r'^\+?[0-9 ()-]{6,20}$').hasMatch(phone)) {
      throw const MenuApiError('invalidPhone');
    }

    final existing =
        store.orders.where((o) => o.idempotencyKey == key).firstOrNull;
    if (existing != null) {
      // Same checkout sent twice (double tap / retry): same answer.
      if (existing.source == OrderSource.staff) {
        throw const MenuApiError('invalidKey');
      }
      return _receipt(existing, duplicate: true);
    }

    final pickup = token.isEmpty;
    if (pickup) {
      if (name.isEmpty) throw const MenuApiError('nameRequired');
      final since = store.now().subtract(OrderEngine.rateWindow);
      final recent = store.orders
          .where((o) =>
              o.source == OrderSource.online && o.createdAt.isAfter(since))
          .length;
      if (recent >= maxPickupOrdersPerWindow) {
        throw const MenuApiError('rateLimited');
      }
    }

    final request = OrderRequest(
      source: pickup ? OrderSource.online : OrderSource.tableQr,
      fulfillment: pickup ? Fulfillment.takeaway : Fulfillment.dineIn,
      idempotencyKey: key,
      lines: _lines(body['p_lines']),
      tableToken: pickup ? null : token,
      note: note,
      customerName: name,
      customerPhone: phone,
    );
    try {
      final result = store.submitOrder(request);
      if (!result.duplicate) onNewOrder?.call(result.order);
      return _receipt(result.order, duplicate: result.duplicate);
    } on OrderException catch (e) {
      throw MenuApiError(e.code.name);
    }
  }

  /// Order progress for the customer's tracking page. The tracking token is
  /// the customer's own checkout key: random, and only their browser has it.
  Map<String, dynamic>? orderStatus(String token) {
    if (!_keyPattern.hasMatch(token)) return null;
    final o = store.orders
        .where(
            (o) => o.idempotencyKey == token && o.source != OrderSource.staff)
        .firstOrNull;
    if (o == null) return null;
    final info = shopInfo();
    return {
      'shopName': info.name,
      'khrPerUsd': info.khrPerUsd,
      'number': o.number,
      'status': o.status.name,
      'fulfillment': o.fulfillment.name,
      'tableName': o.tableName,
      'totalCents': o.totalCents,
      'createdAt': o.createdAt.toUtc().toIso8601String(),
      'updatedAt': o.updatedAt.toUtc().toIso8601String(),
      'lines': [
        for (final l in o.lines)
          {
            'name': l.name.toJson(),
            'quantity': l.quantity,
            'options': [for (final op in l.options) op.choiceName.toJson()],
            'note': l.note,
            'totalCents': l.totalCents,
          },
      ],
    };
  }

  /// Item whose photo `/img/<itemId>` shows. Looked up by item id, never by
  /// file path, so a request can only ever reach published menu photos.
  MenuItem? photoItem(String itemId) {
    final item = store.itemById(itemId);
    if (item == null || !item.published) return null;
    final f = item.photoFile;
    return f == null || f.isEmpty ? null : item;
  }

  void _checkShop(String shopId) {
    if (shopId != store.settings.shopId) {
      throw const MenuApiError('shopNotFound');
    }
  }

  Map<String, dynamic> _receipt(MenuOrder o, {required bool duplicate}) => {
        'number': o.number,
        'trackingToken': o.idempotencyKey,
        'status': o.status.name,
        'totalCents': o.totalCents,
        'duplicate': duplicate,
      };

  static String _str(Object? v) => v is String ? v : '';

  static List<LineRequest> _lines(Object? raw) {
    if (raw is! List) throw const MenuApiError('emptyOrder');
    if (raw.length > OrderEngine.maxLines) {
      throw const MenuApiError('tooManyLines');
    }
    return [
      for (final l in raw)
        if (l is Map && l['itemId'] is String && l['quantity'] is int)
          LineRequest(
            itemId: l['itemId'] as String,
            quantity: l['quantity'] as int,
            note: _str(l['note']),
            choices: _choices(l['choices']),
          )
        else
          throw const MenuApiError('itemNotFound'),
    ];
  }

  static Map<String, List<String>> _choices(Object? raw) {
    if (raw == null) return const {};
    if (raw is! Map) throw const MenuApiError('optionInvalid');
    final out = <String, List<String>>{};
    for (final e in raw.entries) {
      final ids = e.value;
      if (e.key is! String || ids is! List || ids.any((x) => x is! String)) {
        throw const MenuApiError('optionInvalid');
      }
      out[e.key as String] = ids.cast<String>();
    }
    return out;
  }
}

/// Runs [WifiMenuApi] as a small web server on the shop's Wi-Fi.
class WifiMenuServer extends ChangeNotifier {
  WifiMenuServer({
    Future<String?> Function()? findAddress,
    Future<Uint8List?> Function(String asset)? loadAsset,
    this.ports = const [8080, 8081, 8088, 8888, 0],
    this.bindAddress,
  })  : _findAddress = findAddress ?? findWifiAddress,
        _loadAsset = loadAsset ?? _bundleAsset;

  /// The app-wide server.
  static final shared = WifiMenuServer();

  /// Ports tried in order. A fixed first choice keeps printed QR codes
  /// working after the app restarts; 0 = any free port as a last resort.
  final List<int> ports;

  /// For tests (loopback). The app listens on every IPv4 interface.
  final InternetAddress? bindAddress;

  final Future<String?> Function() _findAddress;
  final Future<Uint8List?> Function(String asset) _loadAsset;

  HttpServer? _server;
  WifiMenuApi? _api;
  String? _ip;
  WifiMenuStatus _status = WifiMenuStatus.off;
  Future<void>? _starting;
  final _assets = <String, Uint8List>{};
  final _hits = <String, List<DateTime>>{};

  WifiMenuStatus get status => _status;
  bool get isReady => _status == WifiMenuStatus.ready;

  /// e.g. `http://192.168.1.23:8080`, or '' when not ready.
  String get baseUrl {
    final s = _server;
    return s == null || _ip == null ? '' : 'http://$_ip:${s.port}';
  }

  /// Starts serving [store]. Safe to call again: it re-checks the Wi-Fi
  /// address (it may have changed while the app was in the background).
  Future<void> start(
    MenuStore store,
    ShopInfo Function() shopInfo, {
    void Function(MenuOrder order)? onNewOrder,
  }) {
    // Keep the app's new-order alert when a screen just asks to retry.
    _api = WifiMenuApi(store, shopInfo,
        onNewOrder: onNewOrder ?? _api?.onNewOrder);
    return _starting ??= _start(store).whenComplete(() => _starting = null);
  }

  Future<void> _start(MenuStore store) async {
    if (_server == null) _setStatus(WifiMenuStatus.starting);
    String? ip;
    try {
      ip = await _findAddress();
    } catch (_) {
      ip = null;
    }
    _ip = ip;
    if (ip == null) {
      await _close();
      store.setWifiBaseUrl('');
      _setStatus(WifiMenuStatus.noWifi);
      return;
    }
    if (_server == null) {
      for (final port in ports) {
        try {
          _server = await HttpServer.bind(
              bindAddress ?? InternetAddress.anyIPv4, port);
          break;
        } on SocketException {
          continue;
        }
      }
      final server = _server;
      if (server == null) {
        store.setWifiBaseUrl('');
        _setStatus(WifiMenuStatus.failed);
        return;
      }
      server.idleTimeout = const Duration(seconds: 20);
      server.listen(_handle, onError: (_) {}, onDone: () {
        // The system closed the socket (e.g. long in the background).
        if (identical(_server, server)) {
          _server = null;
          store.setWifiBaseUrl('');
          _setStatus(WifiMenuStatus.off);
        }
      });
    }
    store.setWifiBaseUrl(baseUrl);
    _setStatus(WifiMenuStatus.ready);
  }

  Future<void> stop() async {
    await _close();
    _api?.store.setWifiBaseUrl('');
    _setStatus(WifiMenuStatus.off);
  }

  Future<void> _close() async {
    final s = _server;
    _server = null;
    await s?.close(force: true);
  }

  void _setStatus(WifiMenuStatus s) {
    if (_status == s) return;
    _status = s;
    notifyListeners();
  }

  // ------------------------------------------------------------- requests

  static const _maxBody = 64 * 1024;

  static const _files = {
    '/index.html': ('web_menu/index.html', 'text/html; charset=utf-8'),
    '/app.js': ('web_menu/app.js', 'text/javascript; charset=utf-8'),
    '/styles.css': ('web_menu/styles.css', 'text/css; charset=utf-8'),
  };

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    res.headers
      ..set('X-Content-Type-Options', 'nosniff')
      ..set('Referrer-Policy', 'no-referrer')
      ..set('X-Frame-Options', 'DENY');
    try {
      final path = req.uri.path;
      final api = _api;
      if (api == null) {
        res.statusCode = HttpStatus.serviceUnavailable;
      } else if (req.method == 'POST' && path.startsWith('/rest/v1/rpc/')) {
        await _rpc(req, api, path.substring('/rest/v1/rpc/'.length));
      } else if (req.method != 'GET' && req.method != 'HEAD') {
        res.statusCode = HttpStatus.methodNotAllowed;
      } else if (path == '/config.js') {
        res.headers
          ..contentType = ContentType('text', 'javascript', charset: 'utf-8')
          ..set('Cache-Control', 'no-store');
        res.write("window.KBI_CONFIG = { supabaseUrl: window.location.origin, "
            "anonKey: 'kbi-wifi' };\n");
      } else if (path.startsWith('/img/')) {
        await _image(res, api, path.substring('/img/'.length));
      } else if (path == '/health') {
        res.headers.contentType = ContentType.json;
        res.write('{"ok":true}');
      } else {
        final p =
            path == '/' || path.startsWith('/m/') || path.startsWith('/o/')
                ? '/index.html'
                : path;
        await _static(res, p);
      }
    } catch (_) {
      try {
        res.statusCode = HttpStatus.internalServerError;
      } catch (_) {/* headers already sent */}
    }
    await res.close().catchError((_) {});
  }

  Future<void> _static(HttpResponse res, String path) async {
    final f = _files[path];
    if (f == null) {
      res.statusCode = HttpStatus.notFound;
      return;
    }
    final bytes = _assets[f.$1] ??= await _loadAsset(f.$1) ?? Uint8List(0);
    if (bytes.isEmpty) {
      res.statusCode = HttpStatus.notFound;
      return;
    }
    res.headers
      ..set(HttpHeaders.contentTypeHeader, f.$2)
      ..set('Cache-Control', 'no-cache');
    res.add(bytes);
  }

  Future<void> _image(HttpResponse res, WifiMenuApi api, String rawId) async {
    final item = api.photoItem(Uri.decodeComponent(rawId));
    final data =
        item == null ? null : await MenuPhotos.readBytes(item.photoFile);
    if (data == null) {
      res.statusCode = HttpStatus.notFound;
      return;
    }
    res.headers
      ..set(HttpHeaders.contentTypeHeader, data.mime)
      ..set('Cache-Control', 'public, max-age=300');
    res.add(data.bytes);
  }

  Future<void> _rpc(HttpRequest req, WifiMenuApi api, String fn) async {
    final res = req.response;
    res.headers
      ..contentType = ContentType.json
      ..set('Cache-Control', 'no-store');
    void fail(MenuApiError e) {
      res.statusCode = e.status;
      res.write(jsonEncode({'message': 'kbi:${e.code}'}));
    }

    if (!_allow(req.connectionInfo?.remoteAddress.address ?? '?')) {
      return fail(const MenuApiError('rateLimited', 429));
    }
    final Map<String, dynamic> body;
    try {
      final chunks = BytesBuilder(copy: false);
      await for (final c in req.timeout(const Duration(seconds: 10))) {
        chunks.add(c);
        if (chunks.length > _maxBody) {
          return fail(const MenuApiError('tooManyLines', 413));
        }
      }
      final text = utf8.decode(chunks.takeBytes());
      final decoded = text.isEmpty ? <String, dynamic>{} : jsonDecode(text);
      if (decoded is! Map<String, dynamic>) throw const FormatException();
      body = decoded;
    } catch (_) {
      return fail(const MenuApiError('unknown'));
    }
    try {
      res.write(jsonEncode(api.call(fn, body)));
    } on MenuApiError catch (e) {
      fail(e);
    }
  }

  /// At most 90 calls a minute from one customer phone. The tracking page
  /// polls every few seconds, so normal use stays far below this.
  bool _allow(String ip) {
    final now = DateTime.now();
    final since = now.subtract(const Duration(minutes: 1));
    final list = _hits.putIfAbsent(ip, () => [])
      ..removeWhere((t) => t.isBefore(since))
      ..add(now);
    if (_hits.length > 500) _hits.removeWhere((_, v) => v.isEmpty);
    return list.length <= 90;
  }

  static Future<Uint8List?> _bundleAsset(String asset) async {
    try {
      final d = await rootBundle.load(asset);
      return d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
    } catch (_) {
      return null;
    }
  }

  /// This phone's address on the shop Wi-Fi (or its own hotspot), or null.
  /// Mobile-data and VPN interfaces are skipped: customers can't reach them.
  static Future<String?> findWifiAddress() async {
    final list = await NetworkInterface.list(
        type: InternetAddressType.IPv4, includeLoopback: false);
    String? best;
    var bestRank = 99;
    for (final nic in list) {
      final rank = interfaceRank(nic.name);
      if (rank == null) continue;
      for (final a in nic.addresses) {
        if (!isPrivateIPv4(a.address)) continue;
        if (rank < bestRank) {
          best = a.address;
          bestRank = rank;
        }
      }
    }
    return best;
  }

  /// Lower is better; null = never use (mobile data, VPN, peer-to-peer).
  @visibleForTesting
  static int? interfaceRank(String name) {
    final n = name.toLowerCase();
    const skip = [
      'pdp_ip', 'rmnet', 'ccmni', 'v4-', 'utun', 'tun', 'ipsec', 'ppp', //
      'awdl', 'llw', 'p2p', 'dummy', 'docker', 'veth', 'anpi',
    ];
    if (skip.any(n.startsWith)) return null;
    if (n == 'en0' || n.startsWith('wlan')) return 0; // Wi-Fi
    if (n.startsWith('bridge') || // iPhone Personal Hotspot
        n.startsWith('ap') ||
        n.startsWith('swlan') ||
        n.startsWith('softap')) {
      return 1; // this phone's own hotspot
    }
    if (n.startsWith('en') || n.startsWith('eth')) return 2;
    return 3;
  }

  @visibleForTesting
  static bool isPrivateIPv4(String ip) {
    final p = ip.split('.').map(int.tryParse).toList();
    if (p.length != 4 || p.any((x) => x == null)) return false;
    final a = p[0]!, b = p[1]!;
    return a == 10 ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168);
  }
}
