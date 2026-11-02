import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:flutter/material.dart';

/// Full-width "Scan Nearby Devices" button.
class ScanButton extends StatelessWidget {
  final bool isScanning;
  final VoidCallback? onPressed;

  const ScanButton({super.key, required this.isScanning, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.bluetooth_searching),
          label: Text(
            isScanning ? AppStrings.scanningForDevices : AppStrings.scanNearbyDevices,
          ),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ),
    );
  }
}