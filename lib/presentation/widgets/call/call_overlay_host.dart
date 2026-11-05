import 'dart:async';

import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/app_palette.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/presentation/providers/call_provider.dart';
import 'package:bluetooth_chat_app/presentation/screens/call_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wraps the app (via `MaterialApp.builder`) so calls work from any screen:
/// opens [CallScreen] when a call starts, and shows a "return to call" banner
/// on top of the app while the call screen is minimized.
class CallOverlayHost extends ConsumerWidget {
  final Widget child;
  const CallOverlayHost({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(callProvider, (previous, next) {
      final wasOngoing = previous?.isOngoing ?? false;
      if (!wasOngoing && next.isOngoing) CallScreen.open();
    });

    final call = ref.watch(callProvider);
    final mediaQuery = MediaQuery.of(context);

    return ValueListenableBuilder<bool>(
      valueListenable: CallScreen.isVisible,
      builder: (context, screenVisible, _) {
        final showBanner = call.isOngoing && !screenVisible;
        // Keep the tree shape stable so the app's navigator is never rebuilt.
        return Column(
          children: [
            AnimatedSize(
              duration: AppDurations.normal,
              curve: Curves.easeOut,
              child: showBanner
                  ? _OngoingCallBanner(call: call, topInset: mediaQuery.padding.top)
                  : const SizedBox(width: double.infinity),
            ),
            Expanded(
              child: MediaQuery(
                data: showBanner ? mediaQuery.removePadding(removeTop: true) : mediaQuery,
                child: child,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OngoingCallBanner extends StatefulWidget {
  final CallState call;
  final double topInset;
  const _OngoingCallBanner({required this.call, required this.topInset});

  @override
  State<_OngoingCallBanner> createState() => _OngoingCallBannerState();
}

class _OngoingCallBannerState extends State<_OngoingCallBanner> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.call.phase == CallPhase.active) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final call = widget.call;
    final name = call.peerName.isNotEmpty ? call.peerName : AppStrings.unknownDevice;
    final status = switch (call.phase) {
      CallPhase.active => formatCallDuration(DateTime.now().difference(call.connectedAt ?? DateTime.now())),
      CallPhase.incoming => AppStrings.callIncoming,
      CallPhase.connecting => AppStrings.callConnecting,
      _ => AppStrings.callCalling,
    };

    return Material(
      color: AppPalette.connected,
      child: InkWell(
        onTap: CallScreen.open,
        child: Padding(
          padding: EdgeInsets.fromLTRB(AppSpacing.lg, widget.topInset + AppSpacing.sm, AppSpacing.lg, AppSpacing.sm),
          child: Row(
            children: [
              const Icon(Icons.call_rounded, color: Colors.white, size: 18),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '$name · $status',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Text(
                AppStrings.callReturn,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
