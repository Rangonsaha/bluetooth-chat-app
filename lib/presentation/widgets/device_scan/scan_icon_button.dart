import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:flutter/material.dart';

/// App bar refresh button that shows a spinner while scanning.
class ScanIconButton extends StatelessWidget {
  final bool isScanning;
  final VoidCallback? onPressed;

  const ScanIconButton({super.key, required this.isScanning, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: isScanning
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white),
            )
          : const Icon(Icons.refresh),
      tooltip: AppStrings.scanDevicesTooltip,
      onPressed: onPressed,
    );
  }
}