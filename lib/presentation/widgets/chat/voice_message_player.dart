import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:flutter/material.dart';

/// Voice message bubble content: play/pause, waveform that fills as it plays
/// (tap or drag to seek) and the time. Only one voice message plays at a time.
class VoiceMessagePlayer extends StatefulWidget {
  final ChatMessage message;
  final Color fg;
  final Color meta;

  const VoiceMessagePlayer({super.key, required this.message, required this.fg, required this.meta});

  @override
  State<VoiceMessagePlayer> createState() => _VoiceMessagePlayerState();
}

class _VoiceMessagePlayerState extends State<VoiceMessagePlayer> {
  static _VoiceMessagePlayerState? _active;

  AudioPlayer? _player;
  final List<StreamSubscription<dynamic>> _subs = [];
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration? _duration;

  static const int _bars = 30;
  late final List<double> _shape = _waveShape(widget.message.id);

  @override
  void initState() {
    super.initState();
    final ms = widget.message.attachmentDurationMs;
    if (ms != null && ms > 0) _duration = Duration(milliseconds: ms);
  }

  /// Stable pseudo-waveform per message (real amplitude data isn't sent).
  static List<double> _waveShape(String seed) {
    var h = seed.hashCode & 0x7fffffff;
    return List.generate(_bars, (i) {
      h = (h * 1103515245 + 12345) & 0x7fffffff;
      final noise = (h % 1000) / 1000;
      final envelope = 0.55 + 0.45 * (1 - ((i - _bars / 2).abs() / (_bars / 2)));
      return (0.25 + 0.75 * noise) * envelope;
    });
  }

  Future<AudioPlayer> _ensurePlayer() async {
    final existing = _player;
    if (existing != null) return existing;
    final player = AudioPlayer();
    await player.setReleaseMode(ReleaseMode.stop);
    _subs
      ..add(player.onPositionChanged.listen((p) {
        if (mounted) setState(() => _position = p);
      }))
      ..add(player.onDurationChanged.listen((d) {
        if (mounted && d > Duration.zero) setState(() => _duration = d);
      }))
      ..add(player.onPlayerComplete.listen((_) {
        if (!mounted) return;
        setState(() {
          _playing = false;
          _position = Duration.zero;
        });
      }))
      ..add(player.onPlayerStateChanged.listen((s) {
        if (mounted) setState(() => _playing = s == PlayerState.playing);
      }));
    await player.setSourceDeviceFile(widget.message.attachmentPath!);
    return _player = player;
  }

  Future<void> _toggle() async {
    if (widget.message.attachmentPath == null) return;
    try {
      final player = await _ensurePlayer();
      if (_playing) {
        await player.pause();
      } else {
        if (_active != null && _active != this) await _active!._pauseFromOther();
        _active = this;
        await player.resume();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not play: $e')));
      }
    }
  }

  Future<void> _pauseFromOther() async {
    await _player?.pause();
  }

  Future<void> _seekTo(double fraction) async {
    final d = _duration;
    if (d == null || widget.message.attachmentPath == null) return;
    final target = d * fraction.clamp(0.0, 1.0);
    setState(() => _position = target);
    final player = await _ensurePlayer();
    await player.seek(target);
  }

  @override
  void dispose() {
    if (_active == this) _active = null;
    for (final s in _subs) {
      s.cancel();
    }
    _player?.dispose();
    super.dispose();
  }

  String _format(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final isMe = widget.message.isMe;
    final accent = isMe ? Colors.white : context.colors.primary;
    final played = isMe ? Colors.white : context.colors.primary;
    final unplayed = isMe ? Colors.white.withValues(alpha: 0.4) : context.air.textTertiary.withValues(alpha: 0.5);

    final total = _duration;
    final fraction = (total == null || total.inMilliseconds == 0)
        ? 0.0
        : (_position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    // Messenger shows the remaining time while playing, total otherwise.
    final shown = (_playing || _position > Duration.zero) && total != null ? total - _position : (total ?? Duration.zero);

    return SizedBox(
      width: 220,
      child: Row(
        children: [
          Material(
            color: isMe ? Colors.white : context.colors.primary,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _toggle,
              child: SizedBox(
                width: 36,
                height: 36,
                child: Icon(
                  _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: isMe ? context.air.bubbleOutgoing : Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              void seek(Offset local) => _seekTo(local.dx / c.maxWidth);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => seek(d.localPosition),
                onHorizontalDragUpdate: (d) => seek(d.localPosition),
                child: SizedBox(
                  height: 32,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var i = 0; i < _bars; i++)
                        Container(
                          width: 2.5,
                          height: 4 + 24 * _shape[i],
                          decoration: BoxDecoration(
                            color: (i + 0.5) / _bars <= fraction ? played : unplayed,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ),
          const SizedBox(width: 8),
          Text(
            _format(shown.isNegative ? Duration.zero : shown),
            style: TextStyle(fontSize: 12, color: accent, fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}
