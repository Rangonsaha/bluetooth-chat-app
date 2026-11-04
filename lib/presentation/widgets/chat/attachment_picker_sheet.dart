import 'dart:io';

import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/files/attachment_store.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// A file ready to hand to `BluetoothNotifier.sendAttachment`.
class PickedAttachment {
  final String name;
  final int size;
  final AttachmentKind? kind;
  final int? durationMs;
  final Stream<List<int>> Function() open;

  /// Temp file to delete once it has been copied into app storage.
  final String? tempPath;

  const PickedAttachment({
    required this.name,
    required this.size,
    required this.open,
    this.kind,
    this.durationMs,
    this.tempPath,
  });

  static Future<PickedAttachment> voice(String path, Duration duration) async {
    final file = File(path);
    return PickedAttachment(
      name: 'Voice ${DateTime.now().millisecondsSinceEpoch}.m4a',
      size: await file.length(),
      kind: AttachmentKind.audio,
      durationMs: duration.inMilliseconds,
      open: file.openRead,
      tempPath: path,
    );
  }
}

enum AttachmentSource { gallery, camera, video, document }

/// Pickers behind the composer buttons. All return an empty list if cancelled.
class AttachmentPicker {
  static final _picker = ImagePicker();

  static Future<List<PickedAttachment>> pick(AttachmentSource source) async {
    switch (source) {
      case AttachmentSource.gallery:
        // Photos and videos together, like Messenger. Photos are re-encoded
        // smaller because Bluetooth is slow.
        final files = await _picker.pickMultipleMedia(imageQuality: 80, maxWidth: 2048, maxHeight: 2048, limit: 10);
        return Future.wait(files.map((f) => _fromXFile(f, AttachmentStore.kindFor(f.name))));
      case AttachmentSource.camera:
        final f = await _picker.pickImage(source: ImageSource.camera, imageQuality: 80, maxWidth: 2048, maxHeight: 2048);
        return f == null ? const [] : [await _fromXFile(f, AttachmentKind.image)];
      case AttachmentSource.video:
        final f = await _picker.pickVideo(source: ImageSource.gallery);
        return f == null ? const [] : [await _fromXFile(f, AttachmentKind.video)];
      case AttachmentSource.document:
        final files = await FilePicker.pickFiles(type: FileType.any);
        return Future.wait(files.map((pf) => _fromXFile(pf.xFile, null, name: pf.name)));
    }
  }

  static Future<PickedAttachment> _fromXFile(XFile f, AttachmentKind? kind, {String? name}) async {
    return PickedAttachment(name: name ?? f.name, size: await f.length(), kind: kind, open: f.openRead);
  }

  /// The "+" sheet: everything that isn't a one-tap button in the composer.
  static Future<AttachmentSource?> showMore(BuildContext context) {
    return showModalBottomSheet<AttachmentSource>(context: context, builder: (_) => const _MoreSheet());
  }
}

class _MoreSheet extends StatelessWidget {
  const _MoreSheet();

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    Widget option(AttachmentSource s, IconData icon, String label, Color color) {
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
                option(AttachmentSource.gallery, Icons.photo_library_rounded, AppStrings.attachPhoto, const Color(0xFF7C3AED)),
                option(AttachmentSource.camera, Icons.photo_camera_rounded, AppStrings.attachCamera, const Color(0xFF0891B2)),
                option(AttachmentSource.video, Icons.videocam_rounded, AppStrings.attachVideo, const Color(0xFFDC2626)),
                option(AttachmentSource.document, Icons.insert_drive_file_rounded, AppStrings.attachDocument, const Color(0xFF2563EB)),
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
