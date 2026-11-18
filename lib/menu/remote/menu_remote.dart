/// Online ordering backend (Supabase or MySQL API), behind a small interface so
/// the rest of the menu module can be tested without a network.
library;

import 'dart:typed_data';

/// Build-time settings. Pass them with --dart-define. When they are missing
/// the app stays fully offline: nothing is initialised and no request is
/// ever made.
///
/// Supabase backend:
///   flutter run \
///     --dart-define=SUPABASE_URL=https://xyz.supabase.co \
///     --dart-define=SUPABASE_ANON_KEY=... \
///     --dart-define=KBI_MENU_WEB_URL=https://menu.example.com
///
/// Docker + MySQL API backend:
///   flutter run \
///     --dart-define=KBI_API_URL=http://192.168.1.51:4000 \
///     --dart-define=KBI_MENU_WEB_URL=http://192.168.1.51:4000
class RemoteConfig {
  RemoteConfig._();

  static const url = String.fromEnvironment('SUPABASE_URL');
  static const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const apiUrl = String.fromEnvironment('KBI_API_URL');

  /// Where the customer web menu is hosted (used for table QR links).
  static const webMenuUrl = String.fromEnvironment('KBI_MENU_WEB_URL');

  static bool get mysqlEnabled => apiUrl.isNotEmpty;
  static bool get supabaseEnabled => url.isNotEmpty && anonKey.isNotEmpty;
  static bool get enabled => mysqlEnabled || supabaseEnabled;
}

/// An error from the backend. [code] is one of the `kbi:` codes raised by the
/// database functions (e.g. `invalidTransition`), or `network` / `auth` /
/// `unknown`.
class RemoteError implements Exception {
  const RemoteError(this.code, [this.detail]);
  final String code;
  final String? detail;

  bool get isNetwork => code == 'network';

  @override
  String toString() =>
      'RemoteError($code${detail == null ? '' : ': $detail'})';
}

class RemoteShop {
  const RemoteShop({
    required this.publicId,
    required this.name,
    required this.orderingOpen,
    this.webhookUrl,
  });

  final String publicId;
  final String name;
  final bool orderingOpen;
  final String? webhookUrl;

  factory RemoteShop.fromJson(Map<String, dynamic> j) => RemoteShop(
        publicId: j['publicId'] as String,
        name: (j['name'] as String?) ?? '',
        orderingOpen: (j['orderingOpen'] as bool?) ?? true,
        webhookUrl: j['webhookUrl'] as String?,
      );
}

abstract class MenuRemote {
  bool get isSignedIn;
  String? get email;

  /// Emails a 6-digit sign-in code.
  Future<void> sendCode(String email);

  /// Local-development servers can return the sign-in code in the send-code
  /// response. Set by the last [sendCode] call; null on every real server.
  String? get lastDevCode => null;
  Future<void> verifyCode(String email, String code);
  Future<void> signOut();

  /// The owner's shop, created on first use.
  Future<RemoteShop> ensureShop(String name);
  Future<RemoteShop> updateShop(
      {String? name, bool? orderingOpen, String? webhookUrl});

  /// Tests an outgoing webhook URL by sending a ping event.
  Future<Map<String, dynamic>> testWebhook(String url) async => const {};

  /// Uploads a menu item photo and returns its public/relative URL, or null
  /// when image hosting is not supported by this backend.
  Future<String?> uploadImage(Uint8List bytes, String mime) async => null;

  /// Replaces the public menu and tables. Returns the new version.
  Future<int> publish(
      Map<String, dynamic> menu, List<Map<String, dynamic>> tables);

  /// Open orders plus orders changed since [since].
  Future<List<Map<String, dynamic>>> myOrders({DateTime? since});

  Future<Map<String, dynamic>> setStatus(String orderId, String status,
      {String? paymentMethod});

  Future<Map<String, dynamic>> placeStaffOrder({
    required String idempotencyKey,
    required List<Map<String, dynamic>> lines,
    required String fulfillment,
    String? tableId,
    String note = '',
    String customerName = '',
  });

  /// Fires whenever an order of this shop changes (best effort; polling is
  /// the fallback, the database is the source of truth).
  Stream<void> orderChanges();
}
