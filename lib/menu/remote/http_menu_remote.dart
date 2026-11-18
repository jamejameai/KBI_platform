import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/store.dart' show KeyValueStorage;
import 'menu_remote.dart';

class _SessionPrefsStorage implements KeyValueStorage {
  static const key = 'kbi_mysql_session_v1';

  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String data) async {
    await (await SharedPreferences.getInstance()).setString(key, data);
  }

  @override
  Future<void> backupCorrupt(String data) async {}
}

/// [MenuRemote] over the self-hosted Docker + MySQL REST/WebSocket API.
class HttpMenuRemote implements MenuRemote {
  HttpMenuRemote({
    required String baseUrl,
    required KeyValueStorage storage,
    HttpClient? client,
  }) : this._withUri(Uri.parse(_stripTrailingSlashes(baseUrl)), storage, client);

  HttpMenuRemote._withUri(
    this._baseUri,
    this._storage,
    HttpClient? client,
  ) : _client = client ??
            (HttpClient()..connectionTimeout = const Duration(seconds: 8));

  final Uri _baseUri;
  final KeyValueStorage _storage;
  final HttpClient _client;

  String? _token;
  String? _email;
  String? _devCode;

  static Future<HttpMenuRemote>? _shared;

  static Future<HttpMenuRemote> shared() => _shared ??= () async {
        final r = HttpMenuRemote(
          baseUrl: RemoteConfig.apiUrl,
          storage: _SessionPrefsStorage(),
        );
        await r.loadSession();
        return r;
      }();

  static String _stripTrailingSlashes(String raw) {
    var s = raw.trim();
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  Future<void> loadSession() async {
    final raw = await _storage.read();
    if (raw == null || raw.isEmpty) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final t = j['token'] as String?;
      final e = j['email'] as String?;
      if (t != null && t.isNotEmpty) {
        _token = t;
        _email = e;
      }
    } catch (_) {}
  }

  Future<void> _saveSession(String? token, String? email) async {
    _token = token;
    _email = email;
    if (token == null) {
      await _storage.write('');
    } else {
      await _storage.write(jsonEncode({'token': token, 'email': email}));
    }
  }

  @override
  bool get isSignedIn => _token != null && _token!.isNotEmpty;

  @override
  String? get email => _email;

  @override
  String? get lastDevCode => _devCode;

  @override
  Future<void> sendCode(String email) async {
    _devCode = null;
    final r = await _request('POST', '/api/auth/send-code',
        body: {'email': email.trim()}, auth: false);
    final code = r is Map<String, dynamic> ? r['devCode'] : null;
    if (code is String && RegExp(r'^\d{6}$').hasMatch(code)) {
      _devCode = code;
    }
  }

  @override
  Future<void> verifyCode(String email, String code) async {
    final r = await _request('POST', '/api/auth/verify-code',
        body: {'email': email.trim(), 'code': code.trim()},
        auth: false) as Map<String, dynamic>;
    await _saveSession(r['token'] as String, r['email'] as String?);
  }

  @override
  Future<void> signOut() async {
    try {
      if (isSignedIn) {
        await _request('POST', '/api/auth/sign-out');
      }
    } finally {
      await _saveSession(null, null);
    }
  }

  @override
  Future<RemoteShop> ensureShop(String name) async => RemoteShop.fromJson(
      await _request('POST', '/api/owner/shop', body: {'name': name})
          as Map<String, dynamic>);

  @override
  Future<RemoteShop> updateShop(
          {String? name, bool? orderingOpen, String? webhookUrl}) async =>
      RemoteShop.fromJson(await _request('PATCH', '/api/owner/shop', body: {
        'name': ?name,
        'orderingOpen': ?orderingOpen,
        'webhookUrl': ?webhookUrl,
      }) as Map<String, dynamic>);

  @override
  Future<Map<String, dynamic>> testWebhook(String url) async =>
      (await _request('POST', '/api/owner/webhook/test',
          body: {'url': url})) as Map<String, dynamic>;

  @override
  Future<String?> uploadImage(Uint8List bytes, String mime) async {
    final r = await _request('POST', '/api/owner/images', body: {
      'mime': mime,
      'dataBase64': base64Encode(bytes),
    }) as Map<String, dynamic>;
    return r['imageUrl'] as String?;
  }

  @override
  Future<int> publish(
      Map<String, dynamic> menu, List<Map<String, dynamic>> tables) async {
    final r = await _request('POST', '/api/owner/publish',
        body: {'menu': menu, 'tables': tables}) as Map<String, dynamic>;
    return r['version'] as int;
  }

  @override
  Future<List<Map<String, dynamic>>> myOrders({DateTime? since}) async {
    final query = since == null
        ? null
        : {'since': since.toUtc().toIso8601String()};
    final r = await _request('GET', '/api/owner/orders', query: query) as List;
    return r.cast<Map<String, dynamic>>();
  }

  @override
  Future<Map<String, dynamic>> setStatus(String orderId, String status,
          {String? paymentMethod}) async =>
      await _request(
        'POST',
        '/api/owner/orders/${Uri.encodeComponent(orderId)}/status',
        body: {'status': status, 'paymentMethod': paymentMethod},
      ) as Map<String, dynamic>;

  @override
  Future<Map<String, dynamic>> placeStaffOrder({
    required String idempotencyKey,
    required List<Map<String, dynamic>> lines,
    required String fulfillment,
    String? tableId,
    String note = '',
    String customerName = '',
  }) async =>
      await _request('POST', '/api/owner/orders', body: {
        'idempotencyKey': idempotencyKey,
        'lines': lines,
        'fulfillment': fulfillment,
        'tableId': tableId,
        'note': note,
        'customerName': customerName,
      }) as Map<String, dynamic>;

  @override
  Stream<void> orderChanges() {
    late final StreamController<void> controller;
    WebSocket? socket;
    Timer? reconnectTimer;
    var closed = false;

    Future<void> connect() async {
      if (closed || !isSignedIn) return;
      final scheme = _baseUri.scheme == 'https' ? 'wss' : 'ws';
      final wsUri = _baseUri.replace(
        scheme: scheme,
        path: '${_baseUri.path}/api/owner/ws',
        queryParameters: {'token': _token!},
      );
      try {
        socket = await WebSocket.connect(wsUri.toString())
            .timeout(const Duration(seconds: 8));
        if (closed) {
          await socket?.close();
          return;
        }
        controller.add(null);
        socket!.listen(
          (_) {
            if (!closed) controller.add(null);
          },
          onDone: () {
            if (!closed) {
              reconnectTimer = Timer(const Duration(seconds: 3), connect);
            }
          },
          onError: (_) {
            if (!closed) {
              reconnectTimer = Timer(const Duration(seconds: 3), connect);
            }
          },
          cancelOnError: true,
        );
      } catch (_) {
        if (!closed) {
          reconnectTimer = Timer(const Duration(seconds: 3), connect);
        }
      }
    }

    controller = StreamController<void>.broadcast(
      onListen: () {
        closed = false;
        connect();
      },
      onCancel: () {
        closed = true;
        reconnectTimer?.cancel();
        socket?.close();
      },
    );
    return controller.stream;
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool auth = true,
  }) async {
    if (auth && !isSignedIn) throw const RemoteError('auth');
    final uri = _baseUri.replace(
      path: '${_baseUri.path}$path',
      queryParameters: query,
    );
    try {
      final req = await _client.openUrl(method, uri)
          .timeout(const Duration(seconds: 8));
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (auth && _token != null) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
      }
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode(body)));
      }
      final res = await req.close().timeout(const Duration(seconds: 12));
      final raw = await utf8.decodeStream(res);
      final decoded = raw.isEmpty ? null : jsonDecode(raw);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return decoded;
      }
      if (res.statusCode == 401) {
        throw const RemoteError('auth');
      }
      if (decoded is Map<String, dynamic>) {
        final code = decoded['code'] as String?;
        if (code != null && code.isNotEmpty) throw RemoteError(code);
        final msg = decoded['message'] as String?;
        if (msg != null && msg.startsWith('kbi:')) {
          throw RemoteError(msg.substring(4));
        }
      }
      throw RemoteError('unknown', 'HTTP ${res.statusCode}');
    } on RemoteError {
      rethrow;
    } on SocketException catch (e) {
      throw RemoteError('network', e.message);
    } on TimeoutException {
      throw const RemoteError('network');
    } on HttpException catch (e) {
      throw RemoteError('network', e.message);
    } on HandshakeException catch (e) {
      throw RemoteError('network', e.message);
    } catch (e) {
      throw RemoteError('network', '$e');
    }
  }
}
