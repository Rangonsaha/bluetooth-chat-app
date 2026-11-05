import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridge to the native Android `CallAudioEngine` (real-time call audio).
///
/// Captured microphone audio arrives on [frames] as 40 ms μ-law frames;
/// frames from the peer are handed to [play].
class CallAudioEngine {
  CallAudioEngine._();
  static final CallAudioEngine instance = CallAudioEngine._();

  static const MethodChannel _channel = MethodChannel('bluetooth_chat_app/call_audio');
  static const EventChannel _events = EventChannel('bluetooth_chat_app/call_audio_frames');

  /// Calls are only implemented on Android.
  bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Stream<Uint8List>? _frames;

  /// Microphone frames while [start]ed and not muted.
  Stream<Uint8List> get frames =>
      _frames ??= _events.receiveBroadcastStream().map((e) => e as Uint8List);

  /// Opens mic + speaker. Returns false if the microphone is unavailable.
  Future<bool> start() => _invoke<bool>('start').then((v) => v ?? false);

  Future<void> stop() => _invoke('stop');

  void play(Uint8List frame) {
    if (!isSupported) return;
    _channel.invokeMethod('play', frame).catchError((Object _) {});
  }

  Future<void> setMuted(bool muted) => _invoke('setMuted', muted);

  Future<void> setSpeaker(bool on) => _invoke('setSpeaker', on);

  /// Incoming call ring + vibration.
  Future<void> startRingtone() => _invoke('startRingtone');

  /// "Ringing…" tone the caller hears while waiting for an answer.
  Future<void> startRingback() => _invoke('startRingback');

  Future<void> stopTones() => _invoke('stopTones');

  Future<T?> _invoke<T>(String method, [Object? args]) async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<T>(method, args);
    } catch (e) {
      debugPrint('CallAudioEngine.$method failed: $e');
      return null;
    }
  }
}
