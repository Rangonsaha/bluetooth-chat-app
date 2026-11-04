import 'package:bluetooth_chat_app/presentation/screens/chat_screen.dart';
import 'package:bluetooth_chat_app/presentation/screens/device_scan_screen.dart';
import 'package:bluetooth_chat_app/presentation/screens/settings_screen.dart';
import 'package:flutter/material.dart';

/// Central place for screen navigation so every entry point uses the same routes.
class AppNavigator {
  AppNavigator._();

  static Future<void> openChat(BuildContext context, {required String name, String? address}) {
    return Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ChatScreen(deviceName: name, deviceAddress: address)),
    );
  }

  static Future<void> openDevices(BuildContext context) {
    return Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DeviceScanScreen()));
  }

  static Future<void> openSettings(BuildContext context) {
    return Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
  }
}
