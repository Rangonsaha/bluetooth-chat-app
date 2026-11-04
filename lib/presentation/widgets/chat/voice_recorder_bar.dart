import 'dart:async';
import 'dart:io';

import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Messenger-style recording strip that replaces the composer while a voice
/// message is being recorded: delete · live waveform + timer · send.
class VoiceRecorderBar extends StatefulWidget {
  final VoidCallback onCancel;
  final void Function(String path, Duration duration) onSend;

  const VoiceRecorderBar({super.key, required this.onCancel, required this.onSend});

  /// Long enough for a real message, small enough for Bluetooth (~1.2 MB).
  static const Duration maxDuration = Duration(minutes: 5);
  static const Duration minDuration = Duration(seconds: 1);

  @override
  State<VoiceRecorderBar> createState() => _VoiceRecorderBarState();
}

class _VoiceRecorderBarState extends State<VoiceRecorderBar> with SingleTickerProviderStateMixin {
  final AudioRecorder _recorder = AudioRecorder();
  final Stopwatch _stopwatch = Stopwatch();
  final List<double> _levels = [];
  StreamSubscription<Amplitude>? _ampSub;
  Timer? _ticker;
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);

  bool _recording = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      if (!await _recorder.hasPermission()) {
        _fail(AppStrings.micPermissionDenied);
        return;
      }
      final dir = await getTemporaryDirectory();
      final path = p.join(dir.path, 'voice_${DateTime.now().millisecondsSinceEpoch}.m4a');
      // Mono AAC at 32 kbps: clear speech at ~240 KB per minute.
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 32000, sampleRate: 22050, numChannels: 1),
        path: path,
      );
      if (!mounted || _finished) {
        await _recorder.cancel();
        return;
      }
      _stopwatch.start();
      _ampSub = _recorder.onAmplitudeChanged(const Duration(milliseconds: 100)).listen((amp) {
        // dBFS (-160..0) -> 0..1, speech mostly lives in the top 50 dB.
        final level = ((amp.current + 50) / 50).clamp(0.08, 1.0);
        setState(() {
          _levels.add(level);
          if (_levels.length > 60) _levels.removeAt(0);
        });
      });
      _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (_stopwatch.elapsed >= VoiceRecorderBar.maxDuration) {
          _send();
        } else {
          setState(() {});
        }
      });
      setState(() => _recording = true);
    } catch (e) {
      _fail('${AppStrings.recordFailed}: $e');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    widget.onCancel();
  }

  void _stopTimers() {
    _finished = true;
    _stopwatch.stop();
    _ticker?.cancel();
    _ampSub?.cancel();
  }

  Future<void> _cancel() async {
    if (_finished) return;
    _stopTimers();
    try {
      await _recorder.cancel(); // also deletes the file
    } catch (_) {}
    widget.onCancel();
  }

  Future<void> _send() async {
    if (_finished || !_recording) return;
    _stopTimers();
    final duration = _stopwatch.elapsed;
    String? path;
    try {
      path = await _recorder.stop();
    } catch (_) {}

    if (path == null || duration < VoiceRecorderBar.minDuration) {
      if (path != null) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.voiceTooShort), duration: Duration(seconds: 2)),
        );
      }
      widget.onCancel();
      return;
    }
    widget.onSend(path, duration);
  }

  @override
  void dispose() {
    if (!_finished) {
      _stopTimers();
      _recorder.cancel().catchError((_) {});
    }
    _pulse.dispose();
    _recorder.dispose();
    super.dispose();
  }

  String _format(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    final primary = context.colors.primary;

    return Row(
      children: [
        IconButton(
          tooltip: AppStrings.cancel,
          icon: const Icon(Icons.delete_rounded, color: Color(0xFFE11D48)),
          onPressed: _cancel,
        ),
        Expanded(
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: BoxDecoration(color: primary, borderRadius: BorderRadius.circular(22)),
            child: Row(
              children: [
                FadeTransition(
                  opacity: _pulse,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(color: Color(0xFFFF4D6D), shape: BoxShape.circle),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: _LiveWaveform(levels: _levels)),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  _format(_stopwatch.elapsed),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Material(
          color: _recording ? primary : air.surfaceMuted,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _recording ? _send : null,
            child: const SizedBox(
              width: 44,
              height: 44,
              child: Icon(Icons.send_rounded, size: 20, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}

/// Newest level on the right; bars scroll left as you speak.
class _LiveWaveform extends StatelessWidget {
  final List<double> levels;
  const _LiveWaveform({required this.levels});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      const barWidth = 3.0, gap = 2.0;
      final count = (c.maxWidth / (barWidth + gap)).floor().clamp(1, 200);
      final visible = levels.length > count ? levels.sublist(levels.length - count) : levels;
      return Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (final l in visible)
            Container(
              width: barWidth,
              height: 4 + 22 * l,
              margin: const EdgeInsets.only(left: gap),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(2)),
            ),
        ],
      );
    });
  }
}
