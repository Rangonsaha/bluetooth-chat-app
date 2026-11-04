import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Where sent and received attachments live (app-private storage).
class AttachmentStore {
  AttachmentStore._();

  /// Bluetooth Classic manages roughly 100–200 KB/s, so 25 MB is already a
  /// couple of minutes of transfer.
  static const int maxBytes = 25 * 1024 * 1024;

  static Directory? _dir;

  static Future<Directory> directory() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'attachments'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return _dir = dir;
  }

  /// Final location for an attachment with message id [id].
  static Future<String> pathFor(String id, String name) async {
    final dir = await directory();
    return p.join(dir.path, '${id}_${sanitize(name)}');
  }

  /// Copies a picked file into app storage so it outlives the picker's cache
  /// (needed for resending after a reconnect).
  static Future<File> import(Stream<List<int>> source, String id, String name) async {
    final file = File(await pathFor(id, name));
    final sink = file.openWrite();
    try {
      await sink.addStream(source);
    } finally {
      await sink.close();
    }
    return file;
  }

  static String sanitize(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_').trim();
    if (cleaned.isEmpty) return 'file';
    return cleaned.length > 100 ? cleaned.substring(cleaned.length - 100) : cleaned;
  }

  static AttachmentKind kindFor(String name) {
    final ext = p.extension(name).toLowerCase().replaceFirst('.', '');
    const images = {'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'heic', 'heif'};
    const videos = {'mp4', 'mov', 'm4v', '3gp', 'mkv', 'webm', 'avi'};
    const audio = {'m4a', 'aac', 'mp3', 'wav', 'ogg', 'opus', 'amr'};
    if (images.contains(ext)) return AttachmentKind.image;
    if (videos.contains(ext)) return AttachmentKind.video;
    if (audio.contains(ext)) return AttachmentKind.audio;
    return AttachmentKind.document;
  }

  static String formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

/// A file being received: chunks are written at their offset into a `.part`
/// file, which is renamed once every chunk has arrived.
class IncomingTransfer {
  final String id;
  final String name;
  final int size;
  final int totalChunks;
  final int chunkSize;
  final String finalPath;
  final RandomAccessFile _raf;
  final Set<int> _received = {};
  Future<void> _writes = Future.value();

  IncomingTransfer._(this.id, this.name, this.size, this.totalChunks, this.chunkSize, this.finalPath, this._raf);

  static Future<IncomingTransfer> open({
    required String id,
    required String name,
    required int size,
    required int totalChunks,
    required int chunkSize,
  }) async {
    final finalPath = await AttachmentStore.pathFor(id, name);
    final raf = await File('$finalPath.part').open(mode: FileMode.write);
    return IncomingTransfer._(id, name, size, totalChunks, chunkSize, finalPath, raf);
  }

  int get receivedCount => _received.length;
  bool get isComplete => _received.length >= totalChunks;
  double get progress => totalChunks == 0 ? 1 : _received.length / totalChunks;

  Future<void> write(int index, Uint8List data) {
    if (index < 0 || index >= totalChunks || _received.contains(index)) {
      return _writes;
    }
    // RandomAccessFile allows one pending operation at a time, so chain them.
    _writes = _writes.then((_) async {
      await _raf.setPosition(index * chunkSize);
      await _raf.writeFrom(data);
      _received.add(index);
    });
    return _writes;
  }

  /// Closes the file. Returns the final path if complete, otherwise deletes it.
  Future<String?> finish() async {
    await _writes;
    await _raf.close();
    final part = File('$finalPath.part');
    if (!isComplete) {
      if (await part.exists()) await part.delete();
      return null;
    }
    await part.rename(finalPath);
    return finalPath;
  }

  Future<void> abort() async {
    try {
      await _writes;
      await _raf.close();
    } catch (_) {}
    final part = File('$finalPath.part');
    if (await part.exists()) await part.delete();
  }
}
