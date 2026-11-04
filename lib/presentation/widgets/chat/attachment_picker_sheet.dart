import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// A file the user chose, ready to hand to `BluetoothNotifier.sendAttachment`.
class PickedAttachment {
  final String name;
  final int size;
  final AttachmentKind? kind;
  final Stream<List<int>> Function() open;

  const PickedAttachment({required this.name, required this.size, required this.open, this.kind});
}

enum _Source { photo, camera, video, document }

/// Bottom sheet with Photo / Camera / Video / Document. Returns the picked
/// files (empty if cancelled).
class AttachmentPickerSheet {
  static Future<List<PickedAttachment>> show(BuildContext context) async {
    final source = await showModalBottomSheet<_Source>(
      context: context,
      builder: (ctx) => const _Sheet(),
    );
    if (source == null) return const [];
    return _pick(source);
  }

  static Future<List<PickedAttachment>> _pick(_Source source) async {
    final picker = ImagePicker();
    switch (source) {
      case _Source.photo:
        // Re-encode to keep photos small: Bluetooth is slow.
        final files = await picker.pickMultiImage(imageQuality: 80, maxWidth: 2048, maxHeight: 2048, limit: 10);
        return Future.wait(files.map((f) => _fromXFile(f, AttachmentKind.image)));
      case _Source.camera:
        final f = await picker.pickImage(source: ImageSource.camera, imageQuality: 80, maxWidth: 2048, maxHeight: 2048);
        return f == null ? const [] : [await _fromXFile(f, AttachmentKind.image)];
      case _Source.video:
        final f = await picker.pickVideo(source: ImageSource.gallery);
        return f == null ? const [] : [await _fromXFile(f, AttachmentKind.video)];
      case _Source.document:
        final files = await FilePicker.pickFiles(type: FileType.any);
        return Future.wait(files.map((pf) => _fromXFile(pf.xFile, null, name: pf.name)));
    }
  }

  static Future<PickedAttachment> _fromXFile(XFile f, AttachmentKind? kind, {String? name}) async {
    return PickedAttachment(
      name: name ?? f.name,
      size: await f.length(),
      kind: kind,
      open: f.openRead,
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet();

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    Widget option(_Source s, IconData icon, String label, Color color) {
      return Expanded(
        child: InkWell(
          borderRadius: AppRadius.mdAll,
          onTap: () => Navigator.pop(context, s),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: color.withValues(alpha: 0.14),
                  child: Icon(icon, color: color, size: 26),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(label, style: context.text.bodyMedium),
              ],
            ),
          ),
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppStrings.attachTitle, style: context.text.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                option(_Source.photo, Icons.photo_library_rounded, AppStrings.attachPhoto, const Color(0xFF7C3AED)),
                option(_Source.camera, Icons.photo_camera_rounded, AppStrings.attachCamera, const Color(0xFF0891B2)),
                option(_Source.video, Icons.videocam_rounded, AppStrings.attachVideo, const Color(0xFFDC2626)),
                option(_Source.document, Icons.insert_drive_file_rounded, AppStrings.attachDocument, const Color(0xFF2563EB)),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(AppStrings.attachHint, style: context.text.bodySmall?.copyWith(color: air.textSecondary)),
          ],
        ),
      ),
    );
  }
}
