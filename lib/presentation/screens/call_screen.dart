import 'dart:async';

import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/notifications/notification_service.dart';
import 'package:bluetooth_chat_app/core/theme/app_palette.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/presentation/providers/call_provider.dart';
import 'package:bluetooth_chat_app/presentation/widgets/call/call_control_button.dart';
import 'package:bluetooth_chat_app/presentation/widgets/call/pulsing_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Full-screen voice call UI (incoming, outgoing and active).
///
/// Opened automatically by [CallOverlayHost]; back minimizes it and the host
/// then shows a "return to call" banner. It closes itself once the call is over.
class CallScreen extends ConsumerStatefulWidget {
  const CallScreen({super.key});

  /// Whether a call screen is currently mounted.
  static final ValueNotifier<bool> isVisible = ValueNotifier(false);
  static int _mounted = 0;

  static void open() {
    if (_mounted > 0) return;
    NotificationService.navigatorKey.currentState?.push(
      PageRouteBuilder<void>(
        settings: const RouteSettings(name: '/call'),
        transitionDuration: AppDurations.slow,
        reverseTransitionDuration: AppDurations.normal,
        pageBuilder: (_, _, _) => const CallScreen(),
        transitionsBuilder: (_, animation, _, child) => SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero)
              .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
    );
  }

  @override
  ConsumerState<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends ConsumerState<CallScreen> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    CallScreen._mounted++;
    _syncVisibility();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    CallScreen._mounted--;
    _syncVisibility();
    _ticker?.cancel();
    super.dispose();
  }

  /// Deferred: this runs while the navigator is building / finalizing.
  static void _syncVisibility() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      CallScreen.isVisible.value = CallScreen._mounted > 0;
    });
  }

  void _close() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) Navigator.of(context).removeRoute(route);
  }

  String _status(CallState call) {
    switch (call.phase) {
      case CallPhase.connecting:
        return AppStrings.callConnecting;
      case CallPhase.outgoing:
        return AppStrings.callCalling;
      case CallPhase.incoming:
        return AppStrings.callIncoming;
      case CallPhase.active:
        final since = call.connectedAt ?? DateTime.now();
        return formatCallDuration(DateTime.now().difference(since));
      case CallPhase.ended:
        return switch (call.endReason) {
          CallEndReason.noAnswer => AppStrings.callNoAnswer,
          CallEndReason.declined when call.isOutgoing => AppStrings.callDeclinedByPeer,
          CallEndReason.busy => AppStrings.callBusy,
          CallEndReason.connectionLost => AppStrings.callConnectionLost,
          CallEndReason.micUnavailable => AppStrings.callMicUnavailable,
          CallEndReason.failed => AppStrings.callFailed,
          _ => AppStrings.callEnded,
        };
      case CallPhase.idle:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final call = ref.watch(callProvider);
    final notifier = ref.read(callProvider.notifier);

    ref.listen(callProvider, (_, next) {
      if (next.phase == CallPhase.idle) _close();
    });

    final name = call.peerName.isNotEmpty ? call.peerName : AppStrings.unknownDevice;
    final ringing = call.phase == CallPhase.incoming ||
        call.phase == CallPhase.outgoing ||
        call.phase == CallPhase.connecting;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppPalette.slate950,
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppPalette.primaryDark, AppPalette.slate900, AppPalette.slate950],
              stops: [0, 0.55, 1],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                    color: Colors.white,
                    icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
                const Spacer(flex: 2),
                PulsingAvatar(name: name, size: 128, pulsing: ringing),
                const SizedBox(height: AppSpacing.xxl),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AnimatedSwitcher(
                  duration: AppDurations.normal,
                  child: Text(
                    _status(call),
                    key: ValueKey(call.phase),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 16,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_rounded, size: 12, color: Colors.white.withValues(alpha: 0.5)),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      AppStrings.callEncrypted,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                    ),
                  ],
                ),
                const Spacer(flex: 3),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, 0, AppSpacing.xxl, AppSpacing.xxxl * 1.5),
                  child: AnimatedSwitcher(
                    duration: AppDurations.normal,
                    child: _controls(call, notifier),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls(CallState call, CallNotifier notifier) {
    if (call.phase == CallPhase.incoming) {
      return Row(
        key: const ValueKey('incoming'),
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          CallControlButton(
            icon: Icons.call_end_rounded,
            label: AppStrings.callDecline,
            background: AppPalette.disconnected,
            onPressed: notifier.decline,
          ),
          CallControlButton(
            icon: Icons.call_rounded,
            label: AppStrings.callAccept,
            background: AppPalette.connected,
            onPressed: notifier.accept,
          ),
        ],
      );
    }

    final active = call.phase == CallPhase.active;
    final ended = call.phase == CallPhase.ended;
    return Row(
      key: const ValueKey('in-call'),
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        CallControlButton(
          icon: call.isSpeakerOn ? Icons.volume_up_rounded : Icons.volume_down_rounded,
          label: AppStrings.callSpeaker,
          selected: call.isSpeakerOn,
          onPressed: active ? notifier.toggleSpeaker : null,
        ),
        CallControlButton(
          icon: Icons.call_end_rounded,
          label: AppStrings.callEnd,
          background: AppPalette.disconnected,
          onPressed: ended ? null : notifier.hangUp,
        ),
        CallControlButton(
          icon: call.isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
          label: call.isMuted ? AppStrings.callUnmute : AppStrings.callMute,
          selected: call.isMuted,
          onPressed: active ? notifier.toggleMute : null,
        ),
      ],
    );
  }
}
