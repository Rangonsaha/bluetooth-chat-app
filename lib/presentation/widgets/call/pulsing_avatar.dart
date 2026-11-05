import 'package:bluetooth_chat_app/presentation/widgets/common/air_avatar.dart';
import 'package:flutter/material.dart';

/// Large avatar with expanding rings while a call is ringing.
class PulsingAvatar extends StatefulWidget {
  final String name;
  final double size;
  final bool pulsing;

  const PulsingAvatar({super.key, required this.name, this.size = 128, this.pulsing = true});

  @override
  State<PulsingAvatar> createState() => _PulsingAvatarState();
}

class _PulsingAvatarState extends State<PulsingAvatar> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void initState() {
    super.initState();
    if (widget.pulsing) _controller.repeat();
  }

  @override
  void didUpdateWidget(PulsingAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulsing && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.pulsing && _controller.isAnimating) {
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
    final extent = widget.size * 1.7;
    return SizedBox(
      width: extent,
      height: extent,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.pulsing)
            for (final offset in const [0.0, 0.5])
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final t = (_controller.value + offset) % 1.0;
                  return Container(
                    width: widget.size * (1 + 0.7 * t),
                    height: widget.size * (1 + 0.7 * t),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.16 * (1 - t)),
                    ),
                  );
                },
              ),
          AirAvatar(name: widget.name, size: widget.size),
        ],
      ),
    );
  }
}
