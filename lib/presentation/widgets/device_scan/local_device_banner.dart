import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/air_avatar.dart';
import 'package:flutter/material.dart';

/// Shows this phone's Bluetooth adapter name and address.
class LocalDeviceBanner extends StatelessWidget {
  /// Android returns this placeholder when the real MAC is hidden for privacy.
  static const String protectedAddress = '02:00:00:00:00:00';

  final String? name;
  final String? address;
  final Widget? trailing;

  const LocalDeviceBanner({super.key, this.name, this.address, this.trailing});

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    final hasRealAddress = address != null && address!.isNotEmpty && address != protectedAddress;
    final displayName = (name?.isNotEmpty ?? false) ? name! : AppStrings.thisDevice;

    return Row(
      children: [
        AirAvatar(name: displayName, size: 44),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(displayName, style: context.text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(
                hasRealAddress ? address! : AppStrings.addressHidden,
                style: context.text.bodySmall?.copyWith(
                  color: air.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
