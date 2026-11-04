import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

/// Top card of the Devices screen: radar animation + scan / stop button.
class ScanPanel extends StatelessWidget {
  final bool isScanning;

  /// Null disables scanning (e.g. Bluetooth off).
  final VoidCallback? onScan;
  final VoidCallback onStop;

  const ScanPanel({super.key, required this.isScanning, required this.onScan, required this.onStop});

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: air.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: air.border),
      ),
      child: Row(
        children: [
          _Radar(active: isScanning),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isScanning ? AppStrings.scanning : AppStrings.scanNearbyDevices,
                  style: context.text.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  isScanning ? AppStrings.scanningHint : AppStrings.scanHint,
                  style: context.text.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  height: 40,
                  child: isScanning
                      ? OutlinedButton(onPressed: onStop, child: const Text(AppStrings.stop))
                      : FilledButton.icon(
                          onPressed: onScan,
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                          icon: const Icon(Icons.radar_rounded, size: 18),
                          label: const Text(AppStrings.scan),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Radar extends StatefulWidget {
  final bool active;
  const _Radar({required this.active});

  @override
  State<_Radar> createState() => _RadarState();
}

class _RadarState extends State<_Radar> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.repeat();
  }

  @override
  void didUpdateWidget(_Radar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = context.colors.primary;
    const size = 72.0;
    return SizedBox(
      width: size,
      height: size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Stack(
            alignment: Alignment.center,
            children: [
              if (widget.active)
                for (final offset in const [0.0, 0.5])
                  Builder(builder: (_) {
                    final t = (_controller.value + offset) % 1.0;
                    return Container(
                      width: 36 + (size - 36) * t,
                      height: 36 + (size - 36) * t,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: primary.withValues(alpha: 0.5 * (1 - t)), width: 1.5),
                      ),
                    );
                  }),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: context.air.primarySoft, shape: BoxShape.circle),
                child: Icon(
                  widget.active ? Icons.bluetooth_searching_rounded : Icons.bluetooth_rounded,
                  color: primary,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
