import 'dart:io';

import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/files/attachment_store.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/voice_message_player.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';

/// Photo / video / document content of a chat bubble.
class AttachmentView extends StatelessWidget {
  final ChatMessage message;

  /// 0..1 while the file is being sent or received, otherwise null.
  final double? progress;
  final Color fg;
  final Color meta;

  const AttachmentView({
    super.key,
    required this.message,
    required this.progress,
    required this.fg,
    required this.meta,
  });

  static const double _mediaWidth = 240;

  bool get _available => message.attachmentPath != null;

  String? get _statusLine {
    if (progress != null) {
      final pct = (progress! * 100).clamp(0, 100).toStringAsFixed(0);
      return '${message.isMe ? AppStrings.sending : AppStrings.receiving} $pct%';
    }
    if (!_available) return AppStrings.notReceived;
    if (message.isMe && message.isPending) return AppStrings.waitingToSend;
    return null;
  }

  Future<void> _open(BuildContext context) async {
    final path = message.attachmentPath;
    if (path == null || progress != null && !message.isMe) return;
    if (!await File(path).exists()) {
      if (context.mounted) _snack(context, AppStrings.fileMissing);
      return;
    }
    if (message.attachmentKind == AttachmentKind.image) {
      if (!context.mounted) return;
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ImageViewerScreen(path: path, title: message.attachmentName ?? ''),
      ));
      return;
    }
    final result = await OpenFilex.open(path);
    if (result.type != ResultType.done && context.mounted) {
      _snack(context, result.type == ResultType.noAppToOpen ? AppStrings.cannotOpenFile : result.message);
    }
  }

  void _snack(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    final isImage = message.attachmentKind == AttachmentKind.image;
    if (message.attachmentKind == AttachmentKind.audio && _available) {
      final status = _statusLine;
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 0, 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            VoiceMessagePlayer(message: message, fg: fg, meta: meta),
            if (status != null) ...[
              const SizedBox(height: 4),
              Text(status, style: TextStyle(fontSize: 11, color: meta)),
            ],
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: GestureDetector(
        onTap: () => _open(context),
        child: isImage && _available ? _imagePreview(context) : _fileTile(context),
      ),
    );
  }

  Widget _imagePreview(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: AppRadius.mdAll,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _mediaWidth, maxHeight: 320, minWidth: 120, minHeight: 80),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Image.file(
              File(message.attachmentPath!),
              cacheWidth: (_mediaWidth * dpr).round(),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => SizedBox(
                width: _mediaWidth,
                height: 120,
                child: Icon(Icons.broken_image_outlined, color: meta, size: 36),
              ),
            ),
            if (progress != null) ...[
              Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: 0.35))),
              _ProgressRing(value: progress!, color: Colors.white),
            ],
          ],
        ),
      ),
    );
  }

  Widget _fileTile(BuildContext context) {
    final air = context.air;
    final (IconData icon, Color tint) = switch (message.attachmentKind) {
      AttachmentKind.image => (Icons.image_outlined, const Color(0xFF7C3AED)),
      AttachmentKind.video => (Icons.play_circle_fill_rounded, const Color(0xFFDC2626)),
      AttachmentKind.audio => (Icons.mic_rounded, const Color(0xFF059669)),
      _ => (Icons.insert_drive_file_rounded, const Color(0xFF2563EB)),
    };
    final status = _statusLine;
    final sizeText = message.attachmentSize != null ? AttachmentStore.formatSize(message.attachmentSize!) : '';

    return Container(
      width: _mediaWidth,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: message.isMe ? Colors.white.withValues(alpha: 0.16) : air.surfaceMuted,
        borderRadius: AppRadius.mdAll,
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: tint.withValues(alpha: message.isMe ? 0.9 : 0.14), borderRadius: AppRadius.smAll),
            child: progress != null
                ? Center(child: _ProgressRing(value: progress!, color: message.isMe ? Colors.white : tint, size: 26))
                : Icon(icon, color: message.isMe ? Colors.white : tint, size: 24),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.attachmentName ?? 'File',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: fg),
                ),
                const SizedBox(height: 2),
                Text(
                  [sizeText, ?status].where((s) => s.isNotEmpty).join(' · '),
                  maxLines: 2,
                  style: TextStyle(fontSize: 12, color: meta),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressRing extends StatelessWidget {
  final double value;
  final Color color;
  final double size;
  const _ProgressRing({required this.value, required this.color, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        // Indeterminate until the first chunk lands, so it never looks stuck at 0.
        value: value <= 0 ? null : value,
        strokeWidth: 3,
        color: color,
        backgroundColor: color.withValues(alpha: 0.25),
      ),
    );
  }
}

/// Full-screen, pinch-to-zoom image.
class ImageViewerScreen extends StatelessWidget {
  final String path;
  final String title;
  const ImageViewerScreen({super.key, required this.path, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title, style: const TextStyle(fontSize: 15, color: Colors.white), overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Open with…',
            icon: const Icon(Icons.open_in_new_rounded),
            onPressed: () => OpenFilex.open(path),
          ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          maxScale: 5,
          child: Image.file(File(path)),
        ),
      ),
    );
  }
}
