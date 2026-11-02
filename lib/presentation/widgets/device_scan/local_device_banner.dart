import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:flutter/material.dart';

/// Shows this phone's Bluetooth adapter name and address.
class LocalDeviceBanner extends StatelessWidget {
  /// Android returns this placeholder when the real MAC is hidden for privacy.
  static const String _protectedAddress = '02:00:00:00:00:00';

  final String? name;
  final String? address;

  const LocalDeviceBanner({super.key, this.name, this.address});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final hasRealAddress = address != null && address != _protectedAddress;

    return Container(
      width: double.infinity,
      color: AppColors.infoSurface,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: primary.withAlpha(40),
            child: Icon(Icons.smartphone, size: 20, color: primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.myDevice(name ?? AppStrings.thisDevice),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  hasRealAddress ? AppStrings.address(address!) : AppStrings.addressProtected,
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}