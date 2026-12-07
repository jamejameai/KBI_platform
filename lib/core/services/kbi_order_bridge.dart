import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../menu/menu_models.dart';
import '../../menu/menu_store.dart';

/// The business behind a KBI account, as the server describes it.
class KbiAccount {
  const KbiAccount({
    required this.businessName,
    this.businessNameKm = '',
    this.businessType = '',
    this.phone = '',
    this.logoUrl,
  });

  /// Empty when the account has no business yet.
  final String businessName;
  final String businessNameKm;

  /// A `BusinessType.key`.
  final String businessType;
  final String phone;
  final String? logoUrl;
}

/// Connects the KBI Flutter mobile app to the KBI Laravel server so new orders
/// placed in the Telegram Mini App, QR Digital Menu, or Online Store stream
/// straight into the mobile app with sound and modern notifications.
class KbiOrderBridge extends ChangeNotifier {
  KbiOrderBridge({
    HttpClient? client,
    this.pollEvery = const Duration(seconds: 5),
  }) : _client = client ??
            (HttpClient()..connectionTimeout = const Duration(seconds: 8));

  static final KbiOrderBridge instance = KbiOrderBridge();

  static const _prefsKey = 'kbi_mobile_bridge_v1';
  static const defaultServerUrl = String.fromEnvironment('KBI_SERVER_URL');

  /// Server address chosen on this phone, kept when logged out.
  static const _urlKey = 'kbi_server_url_v1';

  final HttpClient _client;
  final Duration pollEvery;

  String _serverUrl = _normaliseUrl(defaultServerUrl);
  String? _token;
  String? _email;
  int? _businessId;
  String _businessName = '';
  String? _lastError;
  DateTime? _lastSyncAt;
  bool _loaded = false;
  bool _initialPollDone = false;
  bool _polling = false;

  MenuStore? _menu;
  void Function(MenuOrder order)? _onNewOrder;
  Timer? _timer;

  bool get isConnected =>
      _token != null && _token!.isNotEmpty && _serverUrl.isNotEmpty;
  String get serverUrl => _serverUrl;
  String? get email => _email;
  int? get businessId => _businessId;
  String get businessName => _businessName;
  String? get lastError => _lastError;
  DateTime? get lastSyncAt => _lastSyncAt;

  /// True for orders synced from the KBI Laravel server (`kbi_<id>`).
  static bool isKbiOrder(MenuOrder order) =>
      order.remoteId != null && order.remoteId!.startsWith('kbi_');

  static int? parseKbiOrderId(MenuOrder order) {
    final rid = order.remoteId;
    if (rid == null || !rid.startsWith('kbi_')) return null;
    return int.tryParse(rid.substring(4));
  }

  /// Restores any saved KBI mobile bridge credentials from the phone.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_urlKey);
      if (saved != null) {
        final j = jsonDecode(saved) as Map<String, dynamic>;
        _useSavedUrl(j['url'] as String?, j['builtWith'] as String?);
      }
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      _useSavedUrl(j['serverUrl'] as String?, j['builtWith'] as String?);
      _token = j['token'] as String?;
      _email = j['email'] as String?;
      _businessId = j['businessId'] as int?;
      _businessName = (j['businessName'] as String?) ?? '';
      notifyListeners();
    } catch (e) {
      debugPrint('KBI mobile bridge load: $e');
    }
  }

  /// A saved address wins, unless this build carries a newer one: the server's
  /// address can change, and updating the app must be enough to follow it.
  void _useSavedUrl(String? url, String? builtWith) {
    final clean = _normaliseUrl(url ?? '');
    if (clean.isEmpty) return;
    if (defaultServerUrl.isNotEmpty && builtWith != defaultServerUrl) return;
    _serverUrl = clean;
  }

  /// Points the app at another KBI server. Returns false if [url] is not valid.
  Future<bool> setServerUrl(String url) async {
    final clean = _normaliseUrl(url);
    if (clean.isEmpty) return false;
    _serverUrl = clean;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _urlKey,
        jsonEncode({'url': clean, 'builtWith': defaultServerUrl}),
      );
    } catch (e) {
      debugPrint('KBI server address save: $e');
    }
    return true;
  }

  /// Attaches [menu] and begins polling automatically if already signed in.
  Future<void> attach(
    MenuStore menu, {
    void Function(MenuOrder order)? onNewOrder,
  }) async {
    _menu = menu;
    if (onNewOrder != null) _onNewOrder = onNewOrder;
    await load();
    if (isConnected) {
      _startPolling();
    }
  }

  /// Signs in to the KBI Laravel server with the owner's KBI account and starts
  /// live order polling immediately.
  Future<KbiAccount> connect({
    required String serverUrl,
    required String email,
    required String password,
    String deviceName = 'KBI Mobile',
  }) async {
    final cleanUrl = _requireUrl(serverUrl);
    final data = await _request(
      'POST',
      cleanUrl,
      '/api/mobile/login',
      body: {
        'email': email.trim(),
        'password': password,
        'device_name': deviceName,
      },
    );
    return _startSession(cleanUrl, data, email);
  }

  /// Creates a KBI account with its business — the same one the website would
  /// create — and signs this phone in.
  Future<KbiAccount> register({
    required String serverUrl,
    required String businessName,
    required String businessType,
    required String ownerName,
    required String phone,
    required String email,
    required String password,
    required String languageCode,
    File? logo,
    String deviceName = 'KBI Mobile',
  }) async {
    final cleanUrl = _requireUrl(serverUrl);
    final data = await _request(
      'POST',
      cleanUrl,
      '/api/mobile/register',
      form: {
        'business_name': businessName.trim(),
        'business_type': businessType,
        'name': ownerName.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'password': password,
        'locale': languageCode,
        'device_name': deviceName,
      },
      image: await _uploadable(logo),
    );
    return _startSession(cleanUrl, data, email);
  }

  /// The logo bytes when the server accepts them (JPEG, PNG or WebP, 2 MB).
  /// Any other photo stays on the phone instead of failing the sign-up.
  static Future<Uint8List?> _uploadable(File? logo) async {
    if (logo == null) return null;
    try {
      final bytes = await logo.readAsBytes();
      if (bytes.length < 12 || bytes.length > 2048 * 1024) return null;
      final jpeg = bytes[0] == 0xFF && bytes[1] == 0xD8;
      final png = bytes[0] == 0x89 && bytes[1] == 0x50;
      final webp = latin1.decode(bytes.sublist(8, 12)) == 'WEBP';
      return jpeg || png || webp ? bytes : null;
    } catch (e) {
      debugPrint('KBI logo not readable: $e');
      return null;
    }
  }

  /// Downloads a business logo; null when it cannot be fetched.
  Future<Uint8List?> downloadImage(String url) async {
    try {
      final req = await _client
          .getUrl(Uri.parse(url))
          .timeout(const Duration(seconds: 6));
      final res = await req.close().timeout(const Duration(seconds: 6));
      final bytes = await consolidateHttpClientResponseBytes(res)
          .timeout(const Duration(seconds: 8));
      return res.statusCode == 200 && bytes.isNotEmpty ? bytes : null;
    } catch (e) {
      debugPrint('KBI logo download: $e');
      return null;
    }
  }

  static String _requireUrl(String serverUrl) {
    final clean = _normaliseUrl(serverUrl);
    if (clean.isEmpty) {
      throw const KbiBridgeException('Enter a valid KBI server URL.');
    }
    return clean;
  }

  Future<KbiAccount> _startSession(
    String cleanUrl,
    Map<String, dynamic> data,
    String email,
  ) async {
    final token = (data['token'] as String?) ?? '';
    if (token.isEmpty) {
      throw const KbiBridgeException('Server did not return an access token.');
    }

    final businesses = (data['businesses'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .toList() ??
        const [];
    final activeId = data['active_business_id'] as int?;
    final activeBiz = businesses
            .where((b) => b['id'] == activeId)
            .firstOrNull ??
        businesses.firstOrNull;

    _serverUrl = cleanUrl;
    _token = token;
    _email = ((data['user'] as Map?)?['email'] as String?) ?? email.trim();
    _businessId = (activeBiz?['id'] as int?) ?? activeId;
    _businessName = (activeBiz?['name'] as String?) ?? '';
    _lastError = null;
    _lastSyncAt = null;
    _initialPollDone = false;

    await _save();
    notifyListeners();
    _startPolling();

    return KbiAccount(
      businessName: _businessName,
      businessNameKm: (activeBiz?['name_km'] as String?) ?? '',
      businessType: (activeBiz?['type'] as String?) ?? '',
      phone: (activeBiz?['phone'] as String?) ?? '',
      logoUrl: activeBiz?['logo_url'] as String?,
    );
  }

  /// Signs out of the KBI Laravel server and stops polling.
  Future<void> disconnect() async {
    _stopPolling();
    final url = _serverUrl;
    final tok = _token;
    _token = null;
    _email = null;
    _businessId = null;
    _businessName = '';
    _lastError = null;
    _lastSyncAt = null;
    _initialPollDone = false;
    await _save();
    notifyListeners();

    if (url.isNotEmpty && tok != null && tok.isNotEmpty) {
      try {
        await _request('POST', url, '/api/mobile/logout', tokenOverride: tok);
      } catch (_) {}
    }
  }

  void _startPolling() {
    _stopPolling();
    if (!isConnected) return;
    _timer = Timer.periodic(pollEvery, (_) => pollNow());
    unawaited(pollNow());
  }

  void _stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  /// Fetches the latest Telegram Mini App, Digital Menu, and Online orders
  /// from the KBI server and merges them into [MenuStore].
  Future<int> pollNow() async {
    final menu = _menu;
    if (!isConnected || menu == null || _polling) return 0;
    _polling = true;
    try {
      final query = <String, String>{
        if (_businessId != null) 'business_id': '$_businessId',
        if (_lastSyncAt != null)
          'since': _lastSyncAt!
              .subtract(const Duration(minutes: 2))
              .toUtc()
              .toIso8601String(),
      };
      final data = await _request(
        'GET',
        _serverUrl,
        '/api/mobile/orders',
        query: query,
      );

      final biz = data['business'];
      if (biz is Map<String, dynamic>) {
        final name = (biz['name'] as String?) ?? '';
        final id = biz['id'] as int?;
        if (name.isNotEmpty && name != _businessName) {
          _businessName = name;
          if (id != null) _businessId = id;
          unawaited(_save());
        }
      }

      final rawList = (data['orders'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .toList() ??
          const [];

      final knownIds = {for (final o in menu.orders) o.id};
      final arrivals = menu.upsertRemoteOrders(rawList);
      _lastSyncAt = DateTime.now();
      _lastError = null;

      final wasInitialized = _initialPollDone;
      _initialPollDone = true;

      if (wasInitialized && arrivals > 0 && _onNewOrder != null) {
        final fresh = menu.orders
            .where((o) =>
                !knownIds.contains(o.id) && o.status == OrderStatus.newOrder)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        if (fresh.isNotEmpty) {
          _onNewOrder!(fresh.first);
        }
      }
      notifyListeners();
      return arrivals;
    } on KbiBridgeException catch (e) {
      _lastError = e.message;
      if (e.statusCode == 401) {
        _stopPolling();
      }
      notifyListeners();
      return 0;
    } catch (e) {
      _lastError = 'Cannot reach KBI server';
      debugPrint('KBI mobile bridge poll error: $e');
      notifyListeners();
      return 0;
    } finally {
      _polling = false;
    }
  }

  /// Sends a status update (e.g. Accept, Preparing, Ready, Completed, Reject)
  /// back to the KBI Laravel server so the customer's Telegram Mini App & web
  /// portal stay instantly in sync.
  Future<MenuOrder?> updateOrderStatus(MenuOrder order, OrderStatus to) async {
    final kbiId = parseKbiOrderId(order);
    if (kbiId == null || !isConnected) return null;

    final statusStr = to == OrderStatus.newOrder ? 'new' : to.name;
    final data = await _request(
      'POST',
      _serverUrl,
      '/api/mobile/orders/$kbiId/status',
      body: {'status': statusStr},
    );

    final updated = data['order'];
    if (updated is Map<String, dynamic> && _menu != null) {
      _menu!.upsertRemoteOrders([updated]);
      return _menu!.orderById(order.id);
    }
    return null;
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!isConnected) {
        await prefs.remove(_prefsKey);
        return;
      }
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'serverUrl': _serverUrl,
          'builtWith': defaultServerUrl,
          'token': _token,
          'email': _email,
          'businessId': _businessId,
          'businessName': _businessName,
        }),
      );
    } catch (e) {
      debugPrint('KBI mobile bridge save: $e');
    }
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String baseUrl,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    Map<String, String>? form,
    Uint8List? image,
    String? tokenOverride,
  }) async {
    final base = Uri.parse(baseUrl);
    final uri = base.replace(
      path: '${base.path.replaceAll(RegExp(r'/+$'), '')}$path',
      queryParameters: (query != null && query.isNotEmpty) ? query : null,
    );

    try {
      final req = await _client
          .openUrl(method, uri)
          .timeout(const Duration(seconds: 10));
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final tok = tokenOverride ?? _token;
      if (tok != null && tok.isNotEmpty) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $tok');
      }
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode(body));
      }
      if (form != null) _writeForm(req, form, image);

      // Uploading a logo on a slow connection takes longer than a JSON call.
      final res = await req
          .close()
          .timeout(Duration(seconds: form != null ? 40 : 12));
      final text = await res.transform(utf8.decoder).join();
      Map<String, dynamic> decoded = const {};
      if (text.trim().isNotEmpty) {
        final parsed = jsonDecode(text);
        if (parsed is Map<String, dynamic>) decoded = parsed;
      }

      if (res.statusCode < 200 || res.statusCode >= 300) {
        final msg = (decoded['message'] as String?) ??
            'Request failed (${res.statusCode})';
        throw KbiBridgeException(
          msg,
          statusCode: res.statusCode,
          code: decoded['code'] as String?,
          fields: {...?(decoded['errors'] as Map?)?.keys.whereType<String>()},
        );
      }
      return decoded;
    } on KbiBridgeException {
      rethrow;
    } catch (e) {
      throw KbiBridgeException('Network error: $e');
    }
  }

  /// Writes [form] and the optional logo as multipart/form-data.
  static void _writeForm(
    HttpClientRequest req,
    Map<String, String> form,
    Uint8List? image,
  ) {
    final random = Random.secure();
    final boundary =
        'kbi-${List.generate(24, (_) => random.nextInt(16).toRadixString(16)).join()}';
    final out = BytesBuilder(copy: false);
    form.forEach((name, value) {
      out.add(utf8.encode('--$boundary\r\n'
          'Content-Disposition: form-data; name="$name"\r\n\r\n$value\r\n'));
    });
    if (image != null) {
      out
        ..add(utf8.encode('--$boundary\r\n'
            'Content-Disposition: form-data; name="logo"; filename="logo.jpg"\r\n'
            'Content-Type: image/jpeg\r\n\r\n'))
        ..add(image)
        ..add(utf8.encode('\r\n'));
    }
    out.add(utf8.encode('--$boundary--\r\n'));
    req.headers.set(
      HttpHeaders.contentTypeHeader,
      'multipart/form-data; boundary=$boundary',
    );
    req.contentLength = out.length;
    req.add(out.takeBytes());
  }

  static String _normaliseUrl(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return '';
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'https://$s';
    }
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    final uri = Uri.tryParse(s);
    if (uri == null || !uri.hasAuthority) return '';
    return s;
  }

  @override
  void dispose() {
    _stopPolling();
    super.dispose();
  }
}

class KbiBridgeException implements Exception {
  const KbiBridgeException(
    this.message, {
    this.statusCode,
    this.code,
    this.fields = const {},
  });
  final String message;

  /// Null when the server could not be reached at all.
  final int? statusCode;

  /// Machine-readable reason, e.g. `email_taken`.
  final String? code;

  /// Names of the fields the server rejected.
  final Set<String> fields;

  @override
  String toString() => message;
}
