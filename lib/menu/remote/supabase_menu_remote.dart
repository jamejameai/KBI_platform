import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'menu_remote.dart';

/// [MenuRemote] over Supabase. Only calls the database functions defined in
/// supabase/migrations; never writes tables directly.
class SupabaseMenuRemote implements MenuRemote {
  SupabaseMenuRemote(this.client);
  final SupabaseClient client;

  static Future<SupabaseMenuRemote>? _shared;

  /// Initialises Supabase on first use. Only called when
  /// [RemoteConfig.enabled] is true.
  static Future<SupabaseMenuRemote> shared() => _shared ??= () async {
        await Supabase.initialize(
          url: RemoteConfig.url,
          publishableKey: RemoteConfig.anonKey,
        );
        return SupabaseMenuRemote(Supabase.instance.client);
      }();

  @override
  bool get isSignedIn => client.auth.currentSession != null;

  @override
  String? get email => client.auth.currentUser?.email;

  // Supabase emails the real code; it is never exposed to the app.
  @override
  String? get lastDevCode => null;

  @override
  Future<void> sendCode(String email) => _guard(() =>
      client.auth.signInWithOtp(email: email.trim(), shouldCreateUser: true));

  @override
  Future<void> verifyCode(String email, String code) => _guard(() async {
        await client.auth.verifyOTP(
            type: OtpType.email, email: email.trim(), token: code.trim());
      });

  @override
  Future<void> signOut() => _guard(() => client.auth.signOut());

  @override
  Future<RemoteShop> ensureShop(String name) async => RemoteShop.fromJson(
      await _rpc('create_my_shop', {'p_name': name}) as Map<String, dynamic>);

  @override
  Future<RemoteShop> updateShop(
          {String? name, bool? orderingOpen, String? webhookUrl}) async =>
      RemoteShop.fromJson(await _rpc('update_my_shop', {
        'p_name': name,
        'p_ordering_open': orderingOpen,
      }) as Map<String, dynamic>);

  @override
  Future<Map<String, dynamic>> testWebhook(String url) async => const {};

  @override
  Future<int> publish(
      Map<String, dynamic> menu, List<Map<String, dynamic>> tables) async {
    final r = await _rpc('publish_menu', {'p_menu': menu, 'p_tables': tables})
        as Map<String, dynamic>;
    return r['version'] as int;
  }

  @override
  Future<String?> uploadImage(Uint8List bytes, String mime) async => null;

  @override
  Future<List<Map<String, dynamic>>> myOrders({DateTime? since}) async {
    final r = await _rpc(
        'my_orders', {'p_since': since?.toUtc().toIso8601String()}) as List;
    return r.cast<Map<String, dynamic>>();
  }

  @override
  Future<Map<String, dynamic>> setStatus(String orderId, String status,
          {String? paymentMethod}) async =>
      await _rpc('set_order_status', {
        'p_order_id': orderId,
        'p_status': status,
        'p_payment_method': paymentMethod,
      }) as Map<String, dynamic>;

  @override
  Future<Map<String, dynamic>> placeStaffOrder({
    required String idempotencyKey,
    required List<Map<String, dynamic>> lines,
    required String fulfillment,
    String? tableId,
    String note = '',
    String customerName = '',
  }) async =>
      await _rpc('place_staff_order', {
        'p_idempotency_key': idempotencyKey,
        'p_lines': lines,
        'p_fulfillment': fulfillment,
        'p_table_id': tableId,
        'p_note': note,
        'p_customer_name': customerName,
      }) as Map<String, dynamic>;

  @override
  Stream<void> orderChanges() {
    late final RealtimeChannel channel;
    final controller = StreamController<void>.broadcast(onCancel: () {
      client.removeChannel(channel);
    });
    // RLS limits these events to the signed-in owner's shop.
    channel = client
        .channel('kbi-orders-${DateTime.now().microsecondsSinceEpoch}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          callback: (_) => controller.add(null),
        )
        .subscribe((status, [error]) {
      // A (re)connect may have missed events: ask for a refresh.
      if (status == RealtimeSubscribeStatus.subscribed) controller.add(null);
    });
    return controller.stream;
  }

  Future<dynamic> _rpc(String fn, Map<String, dynamic> params) =>
      _guard(() => client.rpc(fn, params: params));

  static Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on PostgrestException catch (e) {
      final m = e.message;
      if (m.startsWith('kbi:')) throw RemoteError(m.substring(4));
      if (e.code == 'PGRST301' || e.code == '401' || e.code == '42501') {
        throw RemoteError('auth', m);
      }
      throw RemoteError('unknown', m);
    } on AuthException catch (e) {
      throw RemoteError('auth', e.message);
    } on SocketException catch (e) {
      throw RemoteError('network', e.message);
    } on TimeoutException {
      throw const RemoteError('network');
    } on HttpException catch (e) {
      throw RemoteError('network', e.message);
    } on RemoteError {
      rethrow;
    } catch (e) {
      // The HTTP client's own exceptions (connection reset, DNS, ...).
      throw RemoteError('network', '$e');
    }
  }
}
