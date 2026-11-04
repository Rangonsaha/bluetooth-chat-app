import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:bluetooth_chat_app/core/encryption/encryption_service.dart';

/// One piece of a file in transit.
class FileChunk {
  final String transferId;
  final int index;
  final Uint8List data;

  const FileChunk({required this.transferId, required this.index, required this.data});
}

/// Wire format for file data, sent as its own line next to the JSON frames:
///
///   `EFC:` + base64( encryptBytes( index:u32 | idLen:u8 | id | data ) )
///
/// Encryption runs in a background isolate so large transfers don't freeze
/// the UI (the AES implementation is pure Dart).
class FileChunkCodec {
  static const String prefix = 'EFC:';

  /// Raw bytes per chunk. ~21 KB per line once encrypted and base64 encoded.
  static const int chunkSize = 16 * 1024;

  static bool isChunkLine(String line) => line.startsWith(prefix);

  static Future<String> encode(FileChunk chunk, List<int> key) =>
      Isolate.run(() => _encodeSync(chunk.transferId, chunk.index, chunk.data, key));

  static Future<FileChunk?> decode(String line, List<int> key) =>
      Isolate.run(() => _decodeSync(line, key));

  static String _encodeSync(String transferId, int index, Uint8List data, List<int> key) {
    final idBytes = utf8.encode(transferId);
    final plain = Uint8List(5 + idBytes.length + data.length);
    ByteData.sublistView(plain).setUint32(0, index);
    plain[4] = idBytes.length;
    plain.setRange(5, 5 + idBytes.length, idBytes);
    plain.setRange(5 + idBytes.length, plain.length, data);
    return '$prefix${base64.encode(EncryptionService.encryptBytes(plain, key))}';
  }

  static FileChunk? _decodeSync(String line, List<int> key) {
    try {
      final encrypted = base64.decode(line.substring(prefix.length).trim());
      final plain = EncryptionService.decryptBytes(encrypted, key);
      if (plain == null || plain.length < 5) return null;
      final index = ByteData.sublistView(plain).getUint32(0);
      final idLen = plain[4];
      if (plain.length < 5 + idLen) return null;
      return FileChunk(
        transferId: utf8.decode(plain.sublist(5, 5 + idLen)),
        index: index,
        data: Uint8List.sublistView(plain, 5 + idLen),
      );
    } catch (_) {
      return null;
    }
  }
}
