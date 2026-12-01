import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/services/order_alert_service.dart';
import 'menu_models.dart';
import 'menu_photos.dart';
import 'menu_store.dart';
import 'order_engine.dart';
import 'remote/menu_remote.dart';

/// Connects the phone's [MenuStore] to the online ordering backend.
///
/// * The menu and tables are edited offline and published automatically a
///   few seconds after each change (and on demand).
/// * Online orders arrive through realtime events AND regular polling; the
///   server is the source of truth, so a missed event only delays an order.
/// * Status changes for online orders go to the server first; the phone only
///   updates after the server accepted them.
class MenuSync extends ChangeNotifier {
  MenuSync(
    this.store,
    this.remote, {
    this.pollEvery = const Duration(seconds: 20),
    this.publishDelay = const Duration(seconds: 3),
    void Function(int count)? onNewOrders,
  }) : _onNewOrders = onNewOrders ?? _defaultAlert {
    store.addListener(_onStoreChanged);
  }

  final MenuStore store;
  final MenuRemote remote;
  final Duration pollEvery;
  final Duration publishDelay;
  final void Function(int count) _onNewOrders;

  RemoteShop? shop;

  /// Last problem talking to the server (null when all is well).
  RemoteError? lastError;
  DateTime? lastSyncAt;
  DateTime? lastPublishedAt;
  bool publishing = false;

  /// Most recently arrived new unaccepted order for the real-time alert banner.
  MenuOrder? latestNewOrder;

  /// Returns the current active unaccepted new order to display in the alert banner,
  /// or null if already accepted, cancelled or dismissed.
  MenuOrder? get activeNewOrderAlert {
    if (latestNewOrder == null) return null;
    final live = store.orderById(latestNewOrder!.id);
    if (live == null || live.status != OrderStatus.newOrder) {
      latestNewOrder = null;
      return null;
    }
    return live;
  }

  /// Business name used when the shop is created online for the first time.
  String shopNameHint = '';

  final Map<String, String> _uploadedImageUrls = {};
  String? _publishedFingerprint;
  bool? _publishedOpen;
  Timer? _poll;
  Timer? _publishTimer;
  StreamSubscription<void>? _realtime;
  Future<void>? _refreshing;
  bool _disposed = false;

  static MenuSync? _instance;

  /// Currently active [MenuSync] instance, if online ordering has been
  /// initialised during this session.
  static MenuSync? get current => _instance;

  /// The app-wide instance, or null when online ordering is not configured
  /// in this build (then nothing is initialised and no request is made).
  static Future<MenuSync?> shared(
    MenuStore store,
    Future<MenuRemote> Function() connect, {
    bool awaitResume = true,
  }) async {
    if (!RemoteConfig.enabled) return null;
    if (_instance != null) return _instance;
    final s = MenuSync(store, await connect());
    _instance = s;
    Future<void> safeResume() async {
      try {
        await s.resume();
      } on RemoteError catch (e) {
        debugPrint('ANGKOR Menu: resume failed: $e');
      }
    }

    if (awaitResume) {
      await safeResume();
    } else {
      unawaited(safeResume());
    }
    return s;
  }

  bool get signedIn => remote.isSignedIn && shop != null;
  String? get email => remote.email;

  /// True when the server has exactly the menu on this phone.
  bool get menuPublished =>
      _publishedFingerprint != null && _publishedFingerprint == _fingerprint();

  static void _defaultAlert(int count) {
    HapticFeedback.heavyImpact();
    final ring = OrderAlertService.instance;
    if (ring.soundOn.value) {
      unawaited(ring.playChime());
    }
  }

  // ----------------------------------------------------------------- auth

  /// Restores a saved session (no network call when signed out).
  Future<void> resume() async {
    if (!remote.isSignedIn) return;
    await _connectShop();
  }

  /// Sign-in code returned by a local-development server, else null.
  String? devCode;

  Future<void> sendCode(String email) async {
    devCode = null;
    await _run(() => remote.sendCode(email));
    devCode = remote.lastDevCode;
  }

  Future<void> verifyCode(String email, String code) async {
    await _run(() => remote.verifyCode(email, code));
    await _connectShop();
  }

  Future<void> signOut() async {
    _stop();
    try {
      await remote.signOut();
    } on RemoteError catch (e) {
      debugPrint('ANGKOR Menu: sign out: $e');
    }
    shop = null;
    latestNewOrder = null;
    _uploadedImageUrls.clear();
    _publishedFingerprint = null;
    _publishedOpen = null;
    lastError = null;
    _notify();
  }

  Future<void> _connectShop() async {
    shop = await _run(() => remote.ensureShop(shopNameHint));
    store.adoptShopId(shop!.publicId);
    if (shop!.webhookUrl != null &&
        shop!.webhookUrl!.isNotEmpty &&
        store.settings.webhookUrl.isEmpty) {
      store.setWebhookUrl(shop!.webhookUrl!);
    } else if (store.settings.webhookUrl.isNotEmpty &&
        store.settings.webhookUrl != shop!.webhookUrl) {
      shop = await remote.updateShop(webhookUrl: store.settings.webhookUrl);
    }
    final webUrl = RemoteConfig.webMenuUrl.isNotEmpty
        ? RemoteConfig.webMenuUrl
        : (RemoteConfig.mysqlEnabled ? RemoteConfig.apiUrl : '');
    if (store.settings.publicBaseUrl.isEmpty &&
        OrderEngine.normaliseBaseUrl(webUrl) != null) {
      store.setPublicBaseUrl(webUrl);
    }
    _notify();
    await publishNow();
    _start();
  }

  // -------------------------------------------------------------- publish

  String _fingerprint() => jsonEncode([
        store.publishMenuJson(),
        store.publishTablesJson(),
        [for (final i in store.items) i.photoFile],
      ]);

  Future<void> _uploadMissingImages() async {
    final needed = <String>{
      for (final item in store.items)
        if (item.photoFile != null && item.photoFile!.isNotEmpty)
          item.photoFile!,
    };
    for (final file in needed) {
      if (_uploadedImageUrls.containsKey(file)) continue;
      final data = await MenuPhotos.readBytes(file);
      if (data == null) continue;
      final url = await remote.uploadImage(data.bytes, data.mime);
      if (url != null && url.isNotEmpty) {
        _uploadedImageUrls[file] = url;
      }
    }
  }

  void _onStoreChanged() {
    if (!signedIn) return;
    if (_publishedFingerprint != _fingerprint() ||
        _publishedOpen != store.settings.orderingOpen) {
      _publishTimer?.cancel();
      _publishTimer = Timer(publishDelay, publishNow);
      _notify();
    }
  }

  /// Sends the current menu, tables and open/paused state to the server.
  Future<void> publishNow() async {
    if (!remote.isSignedIn || shop == null) return;
    _publishTimer?.cancel();
    final fp = _fingerprint();
    final open = store.settings.orderingOpen;
    publishing = true;
    _notify();
    try {
      if (_publishedFingerprint != fp) {
        await _uploadMissingImages();
        await remote.publish(
          store.publishMenuJson(imageUrls: _uploadedImageUrls),
          store.publishTablesJson(),
        );
        _publishedFingerprint = fp;
      }
      if (_publishedOpen != open) {
        shop = await remote.updateShop(orderingOpen: open);
        _publishedOpen = open;
      }
      lastPublishedAt = store.now();
      lastError = null;
    } on RemoteError catch (e) {
      lastError = e;
      // Try again later; editing keeps working offline meanwhile.
      if (!_disposed) {
        _publishTimer = Timer(const Duration(seconds: 30), publishNow);
      }
    } finally {
      publishing = false;
      _notify();
    }
  }

  // --------------------------------------------------------------- orders

  void _start() {
    _stop();
    _poll = Timer.periodic(pollEvery, (_) => refresh());
    _realtime = remote.orderChanges().listen((_) => refresh());
    refresh();
  }

  void _stop() {
    _poll?.cancel();
    _poll = null;
    _publishTimer?.cancel();
    _realtime?.cancel();
    _realtime = null;
  }

  /// Fetches orders from the server. Calls made while one is running share
  /// it, so a burst of realtime events causes a single request.
  Future<void> refresh() {
    if (!remote.isSignedIn || shop == null) return Future.value();
    return _refreshing ??= () async {
      try {
        final since = lastSyncAt?.subtract(const Duration(minutes: 2));
        final list = await remote.myOrders(since: since);
        final arrivals = store.upsertRemoteOrders(list);
        lastSyncAt = store.now();
        lastError = null;
        if (arrivals > 0) {
          final unaccepted = store.orders
              .where((o) => o.status == OrderStatus.newOrder)
              .toList();
          if (unaccepted.isNotEmpty) {
            unaccepted.sort((a, b) => b.createdAt.compareTo(a.createdAt));
            latestNewOrder = unaccepted.first;
          }
          _onNewOrders(arrivals);
        }
      } on RemoteError catch (e) {
        lastError = e;
      } finally {
        _refreshing = null;
        _notify();
      }
    }();
  }

  /// Changes the status of an online order on the server, then locally.
  /// Local-only orders are changed locally as before.
  Future<MenuOrder> setStatus(MenuOrder order, OrderStatus to) async {
    if (!order.isRemote) return store.setStatus(order.id, to);
    final j = await _run(() => remote.setStatus(order.remoteId!, to.name));
    store.upsertRemoteOrders([j]);
    return store.orderById(order.id)!;
  }

  /// Records the sale on this phone, then confirms on the server. If the
  /// server refuses (or can't be reached) the sale is removed again, so the
  /// books never show a sale for an order the server still has open.
  Future<MenuOrder> complete(
    MenuOrder order, {
    required SalesLedger ledger,
    required PaymentMethod method,
    required String saleNote,
    bool allowStockShortfall = false,
  }) async {
    final done = store.completeOrder(order.id,
        ledger: ledger,
        method: method,
        saleNote: saleNote,
        allowStockShortfall: allowStockShortfall);
    if (!order.isRemote) return done;
    try {
      final j = await _run(() => remote.setStatus(order.remoteId!, 'completed',
          paymentMethod: method.name));
      store.upsertRemoteOrders([j]);
    } catch (_) {
      store.revertCompletion(order.id, ledger);
      rethrow;
    }
    return store.orderById(order.id)!;
  }

  /// Staff order. Signed in: placed on the server so every channel shares
  /// one ticket sequence. Otherwise: kept on this phone.
  Future<SubmitResult> placeStaffOrder(OrderRequest r) async {
    if (!signedIn) return store.submitOrder(r);
    final existing = store.orders
        .where((o) => o.idempotencyKey == r.idempotencyKey)
        .firstOrNull;
    if (existing != null) return SubmitResult(existing, duplicate: true);
    // Validate locally first for instant, translated errors.
    OrderEngine.validate(
      menu: store,
      settings: store.settings,
      request: r,
      now: store.now(),
      recentQrOrdersForTable: (_) => const [],
    );
    if (_publishTimer?.isActive ?? false) {
      await publishNow();
    }
    final j = await _run(() => remote.placeStaffOrder(
          idempotencyKey: r.idempotencyKey,
          lines: [
            for (final l in r.lines)
              {
                'itemId': l.itemId,
                'quantity': l.quantity,
                'choices': l.choices,
                'note': l.note,
              },
          ],
          fulfillment: r.fulfillment.name,
          tableId: r.tableId,
          note: r.note,
          customerName: r.customerName,
        ));
    store.upsertRemoteOrders([j]);
    return SubmitResult(store.orderByRemoteId(j['id'] as String)!,
        duplicate: j['duplicate'] == true);
  }

  /// Dismisses the incoming order alert banner without accepting the order.
  void dismissNewOrderBanner() {
    latestNewOrder = null;
    _notify();
  }

  /// Quickly accepts a newly arrived order (e.g. from the incoming banner)
  /// and moves it to the kitchen queue.
  Future<void> acceptOrder(String orderId) async {
    final order = store.orderById(orderId);
    if (order != null && order.status == OrderStatus.newOrder) {
      await setStatus(order, OrderStatus.accepted);
    }
    if (latestNewOrder?.id == orderId) {
      latestNewOrder = null;
    }
    _notify();
  }

  /// Updates the shop's outgoing webhook URL locally and on the server.
  Future<void> setWebhookUrl(String url) async {
    store.setWebhookUrl(url);
    if (signedIn) {
      shop = await _run(() => remote.updateShop(webhookUrl: url.trim()));
      _notify();
    }
  }

  /// Pings an outgoing webhook URL to verify connectivity.
  Future<Map<String, dynamic>> testWebhook(String url) async {
    return _run(() => remote.testWebhook(url.trim()));
  }

  // -------------------------------------------------------------- helpers

  Future<T> _run<T>(Future<T> Function() f) async {
    try {
      final r = await f();
      if (lastError != null) {
        lastError = null;
        _notify();
      }
      return r;
    } on RemoteError catch (e) {
      lastError = e;
      _notify();
      rethrow;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _stop();
    store.removeListener(_onStoreChanged);
    if (identical(_instance, this)) _instance = null;
    super.dispose();
  }
}
