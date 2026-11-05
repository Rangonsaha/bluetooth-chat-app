import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/app_strings.dart';
import 'core/background/bluetooth_monitor_service.dart';
import 'core/notifications/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'presentation/providers/settings_provider.dart';
import 'presentation/screens/chat_list_screen.dart';
import 'presentation/screens/chat_screen.dart';
import 'presentation/widgets/call/call_overlay_host.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.initialize();
  await NotificationService.instance.requestPermission();

  // Keep notifying on Bluetooth ON even when the app is closed (Android).
  await BluetoothMonitorService.instance.start();

  // Load the saved theme before the first frame to avoid a light/dark flash.
  await ThemeModeNotifier.preload();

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

class BluetoothChatApp extends ConsumerWidget {
  const BluetoothChatApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      navigatorKey: NotificationService.navigatorKey,
      debugShowCheckedModeBanner: false,
      title: AppStrings.appTitle,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      home: const ChatListScreen(),
      // Voice calls: call screen + "return to call" banner over every screen.
      builder: (context, child) => CallOverlayHost(child: child ?? const SizedBox.shrink()),
    );
  }
}
