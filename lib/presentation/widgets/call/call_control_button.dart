import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

/// Round call action (accept, end, mute, speaker) with a caption underneath.
class CallControlButton extends StatelessWidget {
  final IconData icon;
  final String label;

  /// Solid fill for primary actions (accept / end). Toggles leave it null.
  final Color? background;

  /// Highlighted state for toggles (muted, speaker on).
  final bool selected;
  final VoidCallback? onPressed;

  const CallControlButton({
    super.key,
    required this.icon,
    required this.label,
    this.background,
    this.selected = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final fill = background ?? (selected ? Colors.white : Colors.white.withValues(alpha: 0.14));
    final iconColor = background != null ? Colors.white : (selected ? Colors.black87 : Colors.white);

    return Semantics(
      button: true,
      label: label,
      enabled: enabled,
      child: AnimatedOpacity(
        duration: AppDurations.fast,
        opacity: enabled ? 1 : 0.4,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: fill,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPressed,
                child: SizedBox(
                  width: 68,
                  height: 68,
                  child: Icon(icon, color: iconColor, size: 30),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ExcludeSemantics(
              child: Text(
                label,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
