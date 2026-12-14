import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../data/repositories/shop_repository.dart';
import '../../../data/services/local_store.dart';
import '../../../routing/link_resolver.dart';
import '../../../routing/routes.dart';
import '../../../utils/result.dart';

/// Order and offer notifications through the website's Firebase project.
///
/// The website already sends pushes with Firebase Cloud Messaging; the app
/// registers its device token with the same backend, chooses the same topics
/// (orders, stock, price drops, offers) and gets the same notifications.
///
/// Firebase is configured at build time, e.g.
///   --dart-define=FIREBASE_PROJECT_ID=... --dart-define=FIREBASE_SENDER_ID=...
///   --dart-define=FIREBASE_API_KEY=... --dart-define=FIREBASE_ANDROID_APP_ID=...
///   --dart-define=FIREBASE_IOS_APP_ID=... --dart-define=FIREBASE_IOS_BUNDLE_ID=...
/// Without these (and in demo mode) push is simply turned off.
class PushService extends ChangeNotifier {
  PushService({required ShopRepository shop, required LocalStore local, FirebaseOptions? options})
      : _shop = shop,
        _local = local,
        _options = options ?? optionsFromEnvironment();

  static const channelId = 'store_updates';
  static const _topicsKey = 'push.topics';

  final ShopRepository _shop;
  final LocalStore _local;
  final FirebaseOptions? _options;
  final _notifications = FlutterLocalNotificationsPlugin();

  /// Opens an app route (set by the app once the router exists).
  void Function(String route)? openRoute;
  String siteUrl = '';

  bool _available = false;

  /// Push is set up in this build, on the server, and allowed by the shopper.
  bool get isAvailable => _available;

  String? _token;
  List<String> _allTopics = const [];
  List<String> get allTopics => _allTopics;
  List<String> _topics = const [];
  List<String> get topics => _topics;

  static FirebaseOptions? optionsFromEnvironment() {
    const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
    const senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
    const androidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
    const iosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
    const iosBundleId = String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');
    final appId = defaultTargetPlatform == TargetPlatform.iOS ? iosAppId : androidAppId;
    if (projectId.isEmpty || apiKey.isEmpty || senderId.isEmpty || appId.isEmpty) return null;
    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: senderId,
      projectId: projectId,
      iosBundleId: iosBundleId.isEmpty ? null : iosBundleId,
    );
  }

  String get _platform => defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

  /// Call once at start-up. Safe to call when push isn't configured.
  Future<void> start() async {
    final options = _options;
    if (options == null || kIsWeb) return;
    try {
      final config = await _shop.pushConfig();
      if (config case Ok(value: (final enabled, final topics)) when enabled) {
        _allTopics = topics;
      } else {
        return;
      }

      await Firebase.initializeApp(options: options);
      final messaging = FirebaseMessaging.instance;
      final permission = await messaging.requestPermission();
      if (permission.authorizationStatus == AuthorizationStatus.denied) return;

      await _notifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
        onDidReceiveNotificationResponse: (r) => _openData(r.payload == null ? const {} : jsonDecode(r.payload!) as Map<String, dynamic>),
      );
      await _notifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(const AndroidNotificationChannel(
            channelId,
            'Orders and offers',
            description: 'Order updates, back-in-stock alerts and offers',
            importance: Importance.high,
          ));

      // The website sends with FCM registration tokens (message.token), the
      // same kind its browsers register, so the app uses them too. The newer
      // register()/onRegistered API yields Installation IDs instead.
      // ignore: deprecated_member_use
      _token = await messaging.getToken();
      // ignore: deprecated_member_use
      messaging.onTokenRefresh.listen((t) {
        _token = t;
        register();
      });

      // Shown by the system in the background; shown by us while the app is open.
      FirebaseMessaging.onMessage.listen(_showForeground);
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _openData(m.data));
      final initial = await messaging.getInitialMessage();
      if (initial != null) _openData(initial.data);

      _available = true;
      await register();
      notifyListeners();
    } on Object catch (e) {
      debugPrint('Push not available: $e');
    }
  }

  /// (Re)links this device to the shopper. Call after sign-in / sign-out and
  /// after a guest order (with its number, to get that order's updates).
  Future<void> register({String? orderNumber}) async {
    final token = _token;
    if (!_available || token == null) return;
    final saved = _local.readList(_topicsKey).whereType<String>().toList();
    final result = await _shop.registerDevice(
      token: token,
      platform: _platform,
      topics: saved.isEmpty ? null : saved,
      orderNumber: orderNumber,
    );
    if (result case Ok(:final value)) {
      _topics = value;
      notifyListeners();
    }
  }

  Future<void> setTopic(String topic, bool on) async {
    final token = _token;
    if (token == null) return;
    final next = on ? {..._topics, topic}.toList() : _topics.where((t) => t != topic).toList();
    _topics = next;
    notifyListeners();
    await _local.writeList(_topicsKey, next);
    final result = await _shop.setDeviceTopics(token, next);
    if (result case Ok(:final value)) {
      _topics = value;
      notifyListeners();
    }
  }

  Future<void> _showForeground(RemoteMessage m) async {
    final title = m.notification?.title ?? m.data['title'] as String?;
    if (title == null) return;
    await _notifications.show(
      id: m.hashCode & 0x7fffffff,
      title: title,
      body: m.notification?.body ?? m.data['body'] as String?,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(channelId, 'Orders and offers', importance: Importance.high, priority: Priority.high),
        iOS: DarwinNotificationDetails(),
      ),
      payload: jsonEncode(m.data),
    );
  }

  /// Opens the screen a notification is about.
  void _openData(Map<String, dynamic> data) {
    final route = routeFor(data, siteUrl: siteUrl);
    if (route != null) openRoute?.call(route);
  }

  /// Maps a push payload to an app route (public for tests).
  static String? routeFor(Map<String, dynamic> data, {String siteUrl = ''}) {
    if (data['order'] case final String number when number.isNotEmpty) return Routes.order(number);
    if (data['ticket'] case final String number when number.isNotEmpty) return Routes.ticket(number);
    final url = data['url'];
    if (url is! String || url.isEmpty) return null;
    // The website wraps links as /push/open?...&to=<target> for click stats.
    final target = Uri.tryParse(url)?.queryParameters['to'] ?? url;
    return LinkResolver.routeFor(target, siteUrl: siteUrl);
  }
}
