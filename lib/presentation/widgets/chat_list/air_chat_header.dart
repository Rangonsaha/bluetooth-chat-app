import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/air_avatar.dart';
import 'package:flutter/material.dart';

/// Brand mark: a rounded square with a chat glyph riding an "air" wave.
class AirChatLogo extends StatelessWidget {
  final double size;
  const AirChatLogo({super.key, this.size = 32});

  @override
  Widget build(BuildContext context) {
    final primary = context.colors.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(primary, Colors.white, 0.15)!, primary],
        ),
      ),
      child: Icon(Icons.forum_rounded, color: Colors.white, size: size * 0.56),
    );
  }
}

/// Top bar of the chat list: brand on the left, devices + profile/settings on the right.
class AirChatHeader extends StatelessWidget {
  final String profileName;
  final bool isScanning;
  final VoidCallback onDevices;
  final VoidCallback onSettings;

  const AirChatHeader({
    super.key,
    required this.profileName,
    required this.isScanning,
    required this.onDevices,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.sm, AppSpacing.xs),
      child: Row(
        children: [
          const AirChatLogo(),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(child: Text(AppStrings.appTitle, style: context.text.headlineSmall)),
          IconButton(
            tooltip: AppStrings.devicesTooltip,
            onPressed: onDevices,
            icon: AnimatedSwitcher(
              duration: AppDurations.normal,
              child: isScanning
                  ? Icon(Icons.bluetooth_searching_rounded, key: const ValueKey('s'), color: context.colors.primary)
                  : const Icon(Icons.bluetooth_rounded, key: ValueKey('i')),
            ),
          ),
          Tooltip(
            message: AppStrings.settingsTooltip,
            child: InkResponse(
              onTap: onSettings,
              radius: 24,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: AirAvatar(name: profileName, size: 34),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
