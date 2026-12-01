import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../i18n/strings.dart';
import '../theme/angkor_theme.dart';

/// Rings and notifies when a customer orders from the digital menu — like a
/// real ordering app.
///
/// * App open: a short chime plus a light vibration (the in-app banner is
///   shown by the caller).
/// * App in the background or the screen off: a system notification with
///   sound, on the lock screen and in Notification Center. Tapping it opens
///   the app's Notifications page.
///
/// The owner can turn the sound off; the setting is kept on the phone.
class OrderAlertService {
  OrderAlertService._();

  static final instance = OrderAlertService._();

  static const _soundKey = 'kbi_order_sound_on_v1';
  static const _channelId = 'kbi_new_orders';
  static const chimeAsset = 'sounds/new_order.wav';

  final _plugin = FlutterLocalNotificationsPlugin();
  AudioPlayer? _player;
  bool _ready = false;
  int _nextId = 1;

  /// Whether new orders make a sound. Listen to update switches.
  final soundOn = ValueNotifier<bool>(true);

  /// Called when the owner taps a system notification.
  VoidCallback? onOpen;

  /// Sets up the notification plugin once. Safe to call again.
  Future<void> init({VoidCallback? onOpen}) async {
    if (onOpen != null) this.onOpen = onOpen;
    if (_ready) return;
    _ready = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      soundOn.value = prefs.getBool(_soundKey) ?? true;
    } catch (_) {/* keep the default */}
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (_) => this.onOpen?.call(),
      );
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(const AndroidNotificationChannel(
            _channelId,
            'New orders',
            description: 'Live alerts for Telegram Mini App & Digital Menu orders',
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
          ));
      // Opened by tapping a notification while the app was closed.
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        WidgetsBinding.instance
            .addPostFrameCallback((_) => this.onOpen?.call());
      }
    } catch (e) {
      debugPrint('KBI notifications unavailable: $e');
    }
  }

  /// Asks once for permission to show notifications with sound.
  Future<void> requestPermission() async {
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, sound: true, badge: false);
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('KBI notification permission: $e');
    }
  }

  Future<void> setSoundOn(bool on) async {
    soundOn.value = on;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_soundKey, on);
    } catch (_) {/* still applies for this session */}
  }

  /// A new customer order. [foreground] = the app is on screen.
  Future<void> announce({
    required String title,
    required String body,
    required bool foreground,
    String? channelLabel,
    String? amount,
  }) async {
    if (foreground) {
      HapticFeedback.heavyImpact();
      Future<void>.delayed(
        const Duration(milliseconds: 140),
        HapticFeedback.mediumImpact,
      );
      if (soundOn.value) await playChime();
      return;
    }
    final header = channelLabel != null && channelLabel.trim().isNotEmpty
        ? '${S.fullAppName} · ${channelLabel.trim()}'
        : S.fullAppName;
    final headline = amount != null && amount.trim().isNotEmpty
        ? '$title · $amount'
        : title;
    final info = headline.trim().isEmpty
        ? body
        : (body.trim().isEmpty ? headline : '$headline\n$body');
    try {
      await _plugin.show(
        id: _nextId++,
        title: header,
        body: info,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            'New orders',
            channelDescription:
                'Live alerts for Telegram Mini App & Digital Menu orders',
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.message,
            color: AngkorTheme.emeraldDeep,
            playSound: soundOn.value,
            enableVibration: true,
            ticker: header,
            subText: channelLabel,
            styleInformation: BigTextStyleInformation(
              info,
              contentTitle: header,
              summaryText: amount,
            ),
          ),
          iOS: DarwinNotificationDetails(
            subtitle: channelLabel,
            presentAlert: true,
            presentBanner: true,
            presentList: true,
            presentSound: soundOn.value,
            interruptionLevel: InterruptionLevel.timeSensitive,
          ),
        ),
      );
    } catch (e) {
      debugPrint('KBI notification not shown: $e');
    }
  }

  /// The order chime. Plays even with the silent switch on — a shop must
  /// hear its orders — and only lowers other audio for a moment.
  Future<void> playChime() async {
    try {
      final player = _player ??= AudioPlayer();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.stop();
      await player.play(
        AssetSource(chimeAsset),
        volume: 1.0,
        ctx: AudioContextConfig(
          focus: AudioContextConfigFocus.duckOthers,
          respectSilence: false,
        ).build(),
      );
    } catch (e) {
      debugPrint('KBI chime not played: $e');
    }
  }
}
