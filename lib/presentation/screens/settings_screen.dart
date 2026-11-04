import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/presentation/navigation/app_navigator.dart';
import 'package:bluetooth_chat_app/presentation/providers/bluetooth_provider.dart';
import 'package:bluetooth_chat_app/presentation/providers/settings_provider.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat_list/air_chat_header.dart';
import 'package:bluetooth_chat_app/presentation/widgets/device_scan/local_device_banner.dart';
import 'package:bluetooth_chat_app/presentation/widgets/settings/settings_group.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Only real, working settings live here — no placeholder switches.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final air = context.air;
    final themeMode = ref.watch(themeModeProvider);
    final bt = ref.watch(bluetoothProvider.select((s) => (
          enabled: s.isBluetoothEnabled,
          name: s.localAdapterName,
          address: s.localAdapterAddress,
        )));
    final notifier = ref.read(bluetoothProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.settings)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xxxl),
        children: [
          // ---------- Profile ----------
          Container(
            margin: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 0),
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: air.surface,
              borderRadius: AppRadius.lgAll,
              border: Border.all(color: air.border),
            ),
            child: LocalDeviceBanner(name: bt.name, address: bt.address),
          ),

          // ---------- Appearance ----------
          SettingsGroup(
            title: AppStrings.appearance,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_outlined, size: 18),
                        label: Text(AppStrings.themeSystem),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_outlined, size: 18),
                        label: Text(AppStrings.themeLight),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_outlined, size: 18),
                        label: Text(AppStrings.themeDark),
                      ),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).setMode(s.first),
                  ),
                ),
              ),
            ],
          ),

          // ---------- Bluetooth ----------
          SettingsGroup(
            title: AppStrings.bluetooth,
            children: [
              SettingsTile(
                icon: bt.enabled ? Icons.bluetooth_rounded : Icons.bluetooth_disabled_rounded,
                iconColor: bt.enabled ? air.connected : air.disconnected,
                title: AppStrings.bluetoothStatus,
                subtitle: bt.enabled ? AppStrings.on : AppStrings.off,
                trailing: bt.enabled ? null
                    : TextButton(onPressed: notifier.enableBluetooth, child: const Text(AppStrings.turnOn)),
              ),
              SettingsTile(
                icon: Icons.visibility_outlined,
                title: AppStrings.visibility,
                subtitle: AppStrings.visibilityBody,
                onTap: bt.enabled
                    ? () {
                        notifier.setDiscoverable(120);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text(AppStrings.visibilityRequested)),
                        );
                      }
                    : null,
              ),
              SettingsTile(
                icon: Icons.devices_other_rounded,
                title: AppStrings.devices,
                subtitle: AppStrings.manageDevices,
                onTap: () => AppNavigator.openDevices(context),
              ),
            ],
          ),

          // ---------- Notifications & permissions ----------
          SettingsGroup(
            title: AppStrings.notifications,
            children: [
              SettingsTile(
                icon: Icons.notifications_none_rounded,
                iconColor: air.warning,
                title: AppStrings.notifications,
                subtitle: AppStrings.notificationsBody,
                onTap: notifier.openAppSettings,
              ),
              SettingsTile(
                icon: Icons.shield_outlined,
                iconColor: air.warning,
                title: AppStrings.permissions,
                subtitle: AppStrings.permissionsBody,
                onTap: notifier.openAppSettings,
              ),
            ],
          ),

          // ---------- Privacy ----------
          SettingsGroup(
            title: AppStrings.privacy,
            children: [
              SettingsTile(
                icon: Icons.lock_outline_rounded,
                iconColor: air.connected,
                title: AppStrings.encryption,
                subtitle: AppStrings.encryptionBody,
              ),
              SettingsTile(
                icon: Icons.phone_android_rounded,
                iconColor: air.connected,
                title: AppStrings.localStorage,
                subtitle: AppStrings.localStorageBody,
              ),
            ],
          ),

          // ---------- About ----------
          SettingsGroup(
            title: AppStrings.about,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: [
                    const AirChatLogo(size: 44),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(AppStrings.appTitle, style: context.text.titleMedium),
                          Text(AppStrings.aboutBody, style: context.text.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SettingsTile(
                icon: Icons.info_outline_rounded,
                title: AppStrings.version,
                trailing: Text(AppStrings.appVersion),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
