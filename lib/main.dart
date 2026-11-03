import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/app_colors.dart';
import 'core/app_strings.dart';
import 'core/background/bluetooth_monitor_service.dart';
import 'core/notifications/notification_service.dart';
import 'presentation/screens/chat_screen.dart';
import 'presentation/screens/device_scan_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.initialize();
  await NotificationService.instance.requestPermission();

  // Keep notifying on Bluetooth ON even when the app is closed (Android).
  await BluetoothMonitorService.instance.start();

  // Handle notification tap navigation directly to ChatScreen
  NotificationService.onNotificationClick = (deviceAddress, deviceName) {
    NotificationService.navigatorKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          deviceName: deviceName,
          deviceAddress: deviceAddress,
        ),
      ),
    );
  };

  // Check if app was opened by tapping a notification
  await NotificationService.instance.checkLaunchNotification();
  // Or by tapping a message notification posted while the app was closed
  await BluetoothMonitorService.instance.checkLaunchChat();

  runApp(
    const ProviderScope(
      child: BluetoothChatApp(),
    ),
  );
}

class BluetoothChatApp extends StatelessWidget {
  const BluetoothChatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: NotificationService.navigatorKey,
      debugShowCheckedModeBanner: false,
      title: AppStrings.appTitle,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.seed,
        ),
        useMaterial3: true,
      ),
      home: const DeviceScanScreen(),
    );
  }
}
