import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  /// Global navigator key used for opening chat screens from notifications
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  /// Callback to handle navigation when a notification is clicked
  static void Function(String deviceAddress, String deviceName)? onNotificationClick;

  final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  DateTime? _lastBluetoothNotificationTime;

  static const String _messagesChannelId = 'chat_messages_channel';
  static const String _messagesChannelName = 'Chat Messages';
  static const String _messagesChannelDesc = 'Notifications for incoming Bluetooth chat messages';
  static const String _bluetoothChannelId = 'bluetooth_status_channel';
  static const String _bluetoothChannelName = 'Bluetooth Status';
  static const String _bluetoothChannelDesc = 'Notifications for Bluetooth status changes';

  /// Initializes the local notifications plugin and creates notification channels for Android.
  Future<void> initialize() async {
    if (_isInitialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    await _notificationsPlugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          _handlePayload(payload);
        }
      },
    );

    // Create notification channels for Android 8.0+
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final androidImplementation = _notificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

      await androidImplementation?.createNotificationChannel(
        const AndroidNotificationChannel(
          _messagesChannelId,
          _messagesChannelName,
          description: _messagesChannelDesc,
          importance: Importance.high,
          enableVibration: true,
          playSound: true,
        ),
      );

      await androidImplementation?.createNotificationChannel(
        const AndroidNotificationChannel(
          _bluetoothChannelId,
          _bluetoothChannelName,
          description: _bluetoothChannelDesc,
          importance: Importance.defaultImportance,
        ),
      );
    }

    _isInitialized = true;
  }

  /// Checks if the app was launched by tapping a notification
  Future<void> checkLaunchNotification() async {
    try {
      final details = await _notificationsPlugin.getNotificationAppLaunchDetails();
      if (details != null && details.didNotificationLaunchApp) {
        final payload = details.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _handlePayload(payload);
          });
        }
      }
    } catch (e) {
      debugPrint('Error checking launch notification: $e');
    }
  }

  void _handlePayload(String payload) {
    try {
      final Map<String, dynamic> data = jsonDecode(payload);
      final address = data['address'] as String?;
      final name = (data['name'] as String?) ?? 'Chat';

      if (address != null && address.isNotEmpty) {
        onNotificationClick?.call(address, name);
      }
    } catch (e) {
      debugPrint('Error handling notification payload: $e');
    }
  }

  /// Requests notification permissions for Android 13+ and iOS.
  Future<bool> requestPermission() async {
    if (kIsWeb) return true;

    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidImplementation = _notificationsPlugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        final granted = await androidImplementation?.requestNotificationsPermission();
        return granted ?? false;
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosImplementation = _notificationsPlugin
            .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
        final granted = await iosImplementation?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
    } catch (e) {
      debugPrint('Error requesting notification permissions: $e');
    }
    return false;
  }

  /// Displays a notification when Bluetooth has been turned on.
  Future<void> showBluetoothEnabledNotification({
    String title = 'Bluetooth Turned ON',
    String body = 'Bluetooth is active and ready to connect or receive messages.',
  }) async {
    final now = DateTime.now();
    if (_lastBluetoothNotificationTime != null &&
        now.difference(_lastBluetoothNotificationTime!) < const Duration(seconds: 3)) {
      return; // Debounce duplicate triggers
    }
    _lastBluetoothNotificationTime = now;

    try {
      if (!_isInitialized) await initialize();

      const androidDetails = AndroidNotificationDetails(
        _bluetoothChannelId,
        _bluetoothChannelName,
        channelDescription: _bluetoothChannelDesc,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        icon: '@mipmap/ic_launcher',
      );

      const darwinDetails = DarwinNotificationDetails();

      const details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      );

      await _notificationsPlugin.show(
        id: 1001,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (e) {
      debugPrint('Error showing bluetooth notification: $e');
    }
  }

  /// Displays a notification when an incoming chat message is received.
  Future<void> showMessageNotification({
    required String senderName,
    required String message,
    String? deviceAddress,
  }) async {
    try {
      if (!_isInitialized) await initialize();

      final androidDetails = AndroidNotificationDetails(
        _messagesChannelId,
        _messagesChannelName,
        channelDescription: _messagesChannelDesc,
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
        enableVibration: true,
        playSound: true,
        styleInformation: BigTextStyleInformation(
          message,
          contentTitle: senderName,
          summaryText: 'Bluetooth Message',
        ),
      );

      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      final details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      );

      final notificationId =
          DateTime.now().millisecondsSinceEpoch.remainder(100000);

      final payload = jsonEncode({
        'address': deviceAddress ?? '',
        'name': senderName,
      });

      await _notificationsPlugin.show(
        id: notificationId,
        title: senderName,
        body: message,
        notificationDetails: details,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Error showing message notification: $e');
    }
  }
}
