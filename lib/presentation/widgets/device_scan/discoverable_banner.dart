import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:flutter/material.dart';

/// "Listening for incoming connections" notice with a make-discoverable button.
class DiscoverableBanner extends StatelessWidget {
  final VoidCallback onMakeDiscoverable;

  const DiscoverableBanner({super.key, required this.onMakeDiscoverable});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: AppColors.infoLight,
      child: Row(
        children: [
          Icon(Icons.cell_tower, size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              AppStrings.listeningForConnections,
              style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
            ),
          ),
          OutlinedButton.icon(
            onPressed: onMakeDiscoverable,
            icon: const Icon(Icons.visibility, size: 16),
            label: const Text(AppStrings.makeDiscoverable, style: TextStyle(fontSize: 11)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }
}