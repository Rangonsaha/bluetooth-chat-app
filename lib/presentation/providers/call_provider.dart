import 'dart:async';
import 'dart:typed_data';

import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/call/call_audio_engine.dart';
import 'package:bluetooth_chat_app/core/notifications/notification_service.dart';
import 'package:bluetooth_chat_app/core/protocol/audio_frame_codec.dart';
import 'package:bluetooth_chat_app/core/protocol/bluetooth_protocol.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/presentation/providers/bluetooth_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

final callProvider = NotifierProvider<CallNotifier, CallState>(CallNotifier.new);

enum CallPhase {
  idle,

  /// Opening the Bluetooth link before the offer can be sent.
  connecting,

  /// Offer sent, waiting for the peer to answer.
  outgoing,

  /// Peer is calling us.
  incoming,
  active,

  /// Briefly shown ("Call ended") before returning to [idle].
  ended,
}

enum CallEndReason { hungUp, cancelled, declined, busy, noAnswer, missed, connectionLost, micUnavailable, failed }

class CallState {
  final CallPhase phase;
  final String? callId;
  final String peerAddress;
  final String peerName;
  final bool isOutgoing;
  final DateTime? connectedAt;
  final bool isMuted;
  final bool isSpeakerOn;
  final CallEndReason? endReason;

  const CallState({
    this.phase = CallPhase.idle,
    this.callId,
    this.peerAddress = '',
    this.peerName = '',
    this.isOutgoing = false,
    this.connectedAt,
    this.isMuted = false,
    this.isSpeakerOn = false,
    this.endReason,
  });

  /// A call is in progress (anything but idle / ended).
  bool get isOngoing => phase != CallPhase.idle && phase != CallPhase.ended;

  CallState copyWith({
    CallPhase? phase,
    DateTime? connectedAt,
    bool? isMuted,
    bool? isSpeakerOn,
    CallEndReason? endReason,
  }) {
    return CallState(
      phase: phase ?? this.phase,
      callId: callId,
      peerAddress: peerAddress,
      peerName: peerName,
      isOutgoing: isOutgoing,
      connectedAt: connectedAt ?? this.connectedAt,
      isMuted: isMuted ?? this.isMuted,
      isSpeakerOn: isSpeakerOn ?? this.isSpeakerOn,
      endReason: endReason ?? this.endReason,
    );
  }
}

/// `m:ss` (or `h:mm:ss`) for call timers and call-log entries.
String formatCallDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(h > 0 ? 2 : 1, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// Voice calls over the existing Bluetooth chat link.
///
/// Signalling uses JSON frames (`callOffer` / `callAccept` / `callReject` /
/// `callEnd`); audio flows as encrypted `EAC:` lines while [CallPhase.active].
/// [BluetoothNotifier] forwards both to [handleSignal] / [handleAudioLine].
class CallNotifier extends Notifier<CallState> {
  static const Duration _ringTimeout = Duration(seconds: 35);
  static const Duration _endedLinger = Duration(milliseconds: 1600);

  /// Audio lines allowed in flight; beyond that the link is congested and
  /// frames are dropped instead of building up delay.
  static const int _maxInFlight = 4;

  final CallAudioEngine _engine = CallAudioEngine.instance;
  Timer? _ringTimer;
  Timer? _resetTimer;
  StreamSubscription<Uint8List>? _micSubscription;
  List<int> _key = const [];
  int _seq = 0;
  int _inFlight = 0;

  BluetoothNotifier get _bluetooth => ref.read(bluetoothProvider.notifier);

  @override
  CallState build() {
    // End the call if the Bluetooth link to the peer drops.
    ref.listen<BluetoothState>(bluetoothProvider, (_, next) {
      final s = state;
      if (!s.isOngoing || s.phase == CallPhase.connecting) return;
      final linked = next.isConnected &&
          next.connectedDevice?.address.trim().toUpperCase() == s.peerAddress;
      if (!linked) _finish(CallEndReason.connectionLost, notifyPeer: false);
    });
    // Incoming call traffic from the Bluetooth link.
    final bluetooth = ref.read(bluetoothProvider.notifier);
    final signalSub = bluetooth.callSignals.listen((e) => handleSignal(e.frame, e.peerAddress, e.senderName));
    final audioSub = bluetooth.callAudioLines.listen(handleAudioLine);
    ref.onDispose(() {
      signalSub.cancel();
      audioSub.cancel();
      _teardown();
    });
    return const CallState();
  }

  bool get isSupported => _engine.isSupported;

  // ---------------------------------------------------------------------------
  // User actions
  // ---------------------------------------------------------------------------

  /// Calls [address], connecting first if needed. Returns an error message for
  /// the UI, or null once the call has started ringing.
  Future<String?> startCall(String address, String name) async {
    if (!_engine.isSupported) return AppStrings.callUnsupported;
    if (state.isOngoing) return AppStrings.callAlreadyActive;
    if (!await _hasMicPermission()) return AppStrings.callMicPermission;

    _clearEnded();
    final peer = address.trim().toUpperCase();
    final callId = DateTime.now().millisecondsSinceEpoch.toString();
    final linked = _bluetooth.isConnectedTo(peer);
    state = CallState(
      phase: linked ? CallPhase.outgoing : CallPhase.connecting,
      callId: callId,
      peerAddress: peer,
      peerName: name,
      isOutgoing: true,
    );

    if (!linked) {
      final ok = await _bluetooth.connect(
        BluetoothDeviceEntity(name: name, address: peer, isPaired: true),
        isSilent: true,
      );
      if (!_isCurrent(callId)) return null; // cancelled while connecting
      if (!ok) {
        _finish(CallEndReason.failed, notifyPeer: false);
        return AppStrings.callCouldNotReach(name);
      }
    }

    _log("startCall peer=$peer linked=$linked id=$callId");
    final sent = await _bluetooth.sendCallSignal(FrameType.callOffer, {'callId': callId});
    _log("offer sent=$sent");
    if (!_isCurrent(callId)) return null;
    if (!sent) {
      _finish(CallEndReason.failed, notifyPeer: false);
      return AppStrings.callCouldNotReach(name);
    }

    state = state.copyWith(phase: CallPhase.outgoing);
    _engine.startRingback();
    _ringTimer = Timer(_ringTimeout, () => _finish(CallEndReason.noAnswer, notifyPeer: true));
    return null;
  }

  Future<void> accept() async {
    final s = state;
    if (s.phase != CallPhase.incoming) return;
    _ringTimer?.cancel();
    _engine.stopTones();

    if (!await _hasMicPermission()) {
      await _bluetooth.sendCallSignal(FrameType.callReject, {'callId': s.callId, 'reason': 'mic'});
      _finish(CallEndReason.micUnavailable, notifyPeer: false);
      return;
    }
    if (!_isCurrent(s.callId)) return;

    final sent = await _bluetooth.sendCallSignal(FrameType.callAccept, {'callId': s.callId});
    _log("accept sent=$sent");
    if (!_isCurrent(s.callId)) return;
    if (!sent) {
      _finish(CallEndReason.connectionLost, notifyPeer: false);
      return;
    }
    await _beginAudio();
  }

  void decline() {
    final s = state;
    if (s.phase != CallPhase.incoming) return;
    _bluetooth.sendCallSignal(FrameType.callReject, {'callId': s.callId, 'reason': 'declined'});
    _finish(CallEndReason.declined, notifyPeer: false);
  }

  /// Ends / cancels the current call from this side.
  void hangUp() {
    switch (state.phase) {
      case CallPhase.incoming:
        decline();
      case CallPhase.connecting:
        _finish(CallEndReason.cancelled, notifyPeer: false);
      case CallPhase.outgoing:
        _finish(CallEndReason.cancelled, notifyPeer: true);
      case CallPhase.active:
        _finish(CallEndReason.hungUp, notifyPeer: true);
      case CallPhase.idle:
      case CallPhase.ended:
        break;
    }
  }

  void toggleMute() {
    if (state.phase != CallPhase.active) return;
    final muted = !state.isMuted;
    _engine.setMuted(muted);
    state = state.copyWith(isMuted: muted);
  }

  void toggleSpeaker() {
    if (state.phase != CallPhase.active) return;
    final on = !state.isSpeakerOn;
    _engine.setSpeaker(on);
    state = state.copyWith(isSpeakerOn: on);
  }

  // ---------------------------------------------------------------------------
  // From the Bluetooth link
  // ---------------------------------------------------------------------------

  void handleSignal(BluetoothFrame frame, String peerAddress, String senderName) {
    final callId = frame.payload['callId'] as String?;
    if (callId == null || callId.isEmpty) return;
    final s = state;
    // Call ids are unique per call; matching on them alone avoids false
    // mismatches from address formatting differences between the two sides.
    final isThisCall = s.isOngoing && s.callId == callId;
    _log("signal ${frame.type.name} id=$callId mine=${s.callId} phase=${s.phase.name} match=$isThisCall");

    switch (frame.type) {
      case FrameType.callOffer:
        if (s.isOngoing) {
          if (!isThisCall) {
            _bluetooth.sendCallSignal(FrameType.callReject, {'callId': callId, 'reason': 'busy'});
          }
          return;
        }
        _onIncomingOffer(callId, peerAddress, senderName);
      case FrameType.callAccept:
        if (isThisCall && s.phase == CallPhase.outgoing) _beginAudio();
      case FrameType.callReject:
        if (isThisCall && s.phase == CallPhase.outgoing) {
          final reason = frame.payload['reason'] as String?;
          _finish(reason == 'busy' ? CallEndReason.busy : CallEndReason.declined, notifyPeer: false);
        }
      case FrameType.callEnd:
        if (isThisCall) {
          _finish(s.phase == CallPhase.incoming ? CallEndReason.missed : CallEndReason.hungUp, notifyPeer: false);
        }
      default:
        break;
    }
  }

  void handleAudioLine(String line) {
    final s = state;
    if (s.phase != CallPhase.active && s.phase != CallPhase.outgoing) return;
    final key = _key.isNotEmpty ? _key : _bluetooth.encryptionKey;
    final frame = AudioFrameCodec.decode(line, key);
    if (frame == null || frame.callId != s.callId) {
      _log('audio rx rejected (decoded=${frame != null})');
      return;
    }
    if (++_received % 50 == 1) _log('audio rx=$_received');
    if (s.phase == CallPhase.outgoing) {
      // The peer is already talking: they answered even if their accept
      // frame got lost or delayed. Treat this as the accept.
      _beginAudio();
      return;
    }
    _engine.play(frame.data);
  }

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  void _onIncomingOffer(String callId, String peerAddress, String senderName) {
    _clearEnded();
    state = CallState(
      phase: CallPhase.incoming,
      callId: callId,
      peerAddress: peerAddress,
      peerName: senderName,
      isOutgoing: false,
    );
    _engine.startRingtone();
    // Slightly longer than the caller's own timeout, which normally ends it first.
    _ringTimer = Timer(_ringTimeout + const Duration(seconds: 5), () {
      _finish(CallEndReason.missed, notifyPeer: false);
    });

    // The call screen opens in-app; also alert if the app isn't in front.
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      NotificationService.instance.showMessageNotification(
        senderName: senderName,
        message: AppStrings.callIncomingNotification,
      );
    }
  }

  Future<void> _beginAudio() async {
    final callId = state.callId;
    if (!_isCurrent(callId) || state.phase == CallPhase.active) return;
    // Switch to active right away (both sides' timers start together);
    // nothing awaited before this can hold the UI on "Calling…/Incoming".
    _ringTimer?.cancel();
    _key = _bluetooth.encryptionKey;
    _seq = 0;
    _inFlight = 0;
    _dropped = 0;
    _received = 0;
    state = state.copyWith(phase: CallPhase.active, connectedAt: DateTime.now());
    _engine.stopTones();

    final started = await _engine.start();
    _log("engine.start -> $started");
    if (!_isCurrent(callId)) {
      await _engine.stop();
      return;
    }
    if (!started) {
      _finish(CallEndReason.micUnavailable, notifyPeer: true);
      return;
    }
    await _micSubscription?.cancel();
    _micSubscription = _engine.frames.listen(_sendAudio);
  }

  void _sendAudio(Uint8List data) {
    final s = state;
    if (s.phase != CallPhase.active || s.callId == null) return;
    if (_inFlight >= _maxInFlight) {
      _dropped++;
      return;
    }
    final line = AudioFrameCodec.encode(AudioFrame(callId: s.callId!, seq: _seq++, data: data), _key);
    if (_seq % 50 == 1) _log('audio tx=$_seq dropped=$_dropped rx=$_received inFlight=$_inFlight');
    _inFlight++;
    _bluetooth.sendRawLine(line).catchError((Object e) => _log('audio send error: $e')).whenComplete(() => _inFlight--);
  }

  int _dropped = 0;
  int _received = 0;

  void _log(String message) => debugPrint('[call] $message');

  void _finish(CallEndReason reason, {required bool notifyPeer}) {
    final s = state;
    if (!s.isOngoing) return;
    _log('finish ${reason.name} notifyPeer=$notifyPeer phase=${s.phase.name}');
    if (notifyPeer) {
      _bluetooth.sendCallSignal(FrameType.callEnd, {'callId': s.callId});
    }
    _teardown();
    state = s.copyWith(phase: CallPhase.ended, endReason: reason);
    _logCall(s, reason);

    _resetTimer = Timer(_endedLinger, () {
      if (state.phase == CallPhase.ended && state.callId == s.callId) state = const CallState();
    });
  }

  void _teardown() {
    _ringTimer?.cancel();
    _ringTimer = null;
    _resetTimer?.cancel();
    _resetTimer = null;
    _micSubscription?.cancel();
    _micSubscription = null;
    _key = const [];
    _engine.stopTones();
    _engine.stop();
  }

  void _clearEnded() {
    _resetTimer?.cancel();
    _resetTimer = null;
    if (state.phase == CallPhase.ended) state = const CallState();
  }

  bool _isCurrent(String? callId) => state.isOngoing && state.callId == callId;

  Future<bool> _hasMicPermission() async {
    final recorder = AudioRecorder();
    try {
      return await recorder.hasPermission();
    } catch (_) {
      return false;
    } finally {
      await recorder.dispose();
    }
  }

  void _logCall(CallState s, CallEndReason reason) {
    if (s.callId == null || s.peerAddress.isEmpty) return;
    final connectedAt = s.connectedAt;
    final String text;
    if (connectedAt != null) {
      text = AppStrings.callLogTalked(formatCallDuration(DateTime.now().difference(connectedAt)));
    } else if (s.isOutgoing) {
      text = switch (reason) {
        CallEndReason.noAnswer => AppStrings.callLogNoAnswer,
        CallEndReason.declined => AppStrings.callLogDeclinedByPeer,
        CallEndReason.busy => AppStrings.callLogBusy,
        CallEndReason.cancelled => AppStrings.callLogCancelled,
        _ => AppStrings.callLogFailed,
      };
    } else {
      text = reason == CallEndReason.declined ? AppStrings.callLogDeclined : AppStrings.callLogMissed;
    }
    _bluetooth
        .logCall(
          id: 'call_${s.callId}',
          peerAddress: s.peerAddress,
          peerName: s.peerName,
          text: text,
          isOutgoing: s.isOutgoing,
        )
        .catchError((Object _) {});
  }
}
