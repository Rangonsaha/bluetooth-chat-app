import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../notifications/notification_service.dart';
import 'background_message.dart';

/// Bridge to the native Android `BluetoothMonitorService`.
///
/// The native foreground service keeps working while the app is closed:
/// - posts a "Bluetooth Turned ON" notification when Bluetooth is enabled
/// - receives chat messages from peers, shows them as notifications and
///   stores them so they can be merged into chat history on next launch.
class BluetoothMonitorService {
  BluetoothMonitorService._();
  static final BluetoothMonitorService instance = BluetoothMonitorService._();

  static const MethodChannel _channel = MethodChannel('bluetooth_chat_app/bluetooth_monitor');

  /// Background monitoring is only implemented on Android.
  bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool _isRunning = false;

  /// True when the native service is handling "Bluetooth ON" notifications,
  /// so the in-app listener should not post a duplicate.
  bool get handlesBluetoothOnNotification => isSupported && _isRunning;

  /// Starts the background monitor (survives app close, restarts after reboot).
  Future<void> start() async {
    if (!isSupported) return;
    _channel.setMethodCallHandler(_handleNativeCall);
    try {
      _isRunning = await _channel.invokeMethod<bool>('start') ?? false;
    } catch (e) {
      _isRunning = false;
      debugPrint('Error starting Bluetooth monitor: $e');
    }
  }

  /// Stops the background monitor and disables auto-restart on boot.
  Future<void> stop() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('stop');
    } catch (e) {
      debugPrint('Error stopping Bluetooth monitor: $e');
    } finally {
      _isRunning = false;
    }
  }

  /// Shares the chat passphrase so background messages can be decrypted natively.
  Future<void> setPassphrase(String passphrase) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('setPassphrase', {'passphrase': passphrase});
    } catch (e) {
      debugPrint('Error saving passphrase for background monitor: $e');
    }
  }

  /// Returns (and clears) messages received while the app was closed.
  Future<List<BackgroundMessage>> consumeBackgroundMessages() async {
    if (!isSupported) return const [];
    try {
      final result = await _channel.invokeListMethod<Map<dynamic, dynamic>>('consumeBackgroundMessages');
      return (result ?? const []).map(BackgroundMessage.fromMap).toList();
    } catch (e) {
      debugPrint('Error loading background messages: $e');
      return const [];
    }
  }

  /// Opens the chat if the app was launched by tapping a background-message notification.
  Future<void> checkLaunchChat() async {
    if (!isSupported) return;
    try {
      final data = await _channel.invokeMapMethod<String, String>('consumeLaunchChat');
      if (data != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _openChat(data));
      }
    } catch (e) {
      debugPrint('Error checking launch chat: $e');
    }
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'openChat' && call.arguments is Map) {
      _openChat(Map<String, String>.from(call.arguments as Map));
    }
  }

  void _openChat(Map<String, String> data) {
    final address = data['address'];
    if (address == null || address.isEmpty) return;
    NotificationService.onNotificationClick?.call(address, data['name'] ?? address);
  }
}
