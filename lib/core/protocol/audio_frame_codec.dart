import 'dart:convert';
import 'dart:typed_data';

import 'package:bluetooth_chat_app/core/encryption/encryption_service.dart';

/// One frame of live call audio (40 ms of G.711 μ-law at 16 kHz).
class AudioFrame {
  final String callId;
  final int seq;
  final Uint8List data;

  const AudioFrame({required this.callId, required this.seq, required this.data});
}

/// Wire format for call audio, sent as its own line next to the JSON frames:
///
///   `EAC:` + base64( encryptBytes( seq:u32 | idLen:u8 | callId | data ) )
///
/// Frames are small (~1 KB per line), so they're encoded on the calling
/// isolate — spawning an isolate per frame would cost more than the AES.
class AudioFrameCodec {
  static const String prefix = 'EAC:';

  static bool isAudioLine(String line) => line.startsWith(prefix);

  static String encode(AudioFrame frame, List<int> key) {
    final idBytes = utf8.encode(frame.callId);
    final plain = Uint8List(5 + idBytes.length + frame.data.length);
    ByteData.sublistView(plain).setUint32(0, frame.seq);
    plain[4] = idBytes.length;
    plain.setRange(5, 5 + idBytes.length, idBytes);
    plain.setRange(5 + idBytes.length, plain.length, frame.data);
    return '$prefix${base64.encode(EncryptionService.encryptBytes(plain, key))}';
  }

  static AudioFrame? decode(String line, List<int> key) {
    try {
      final encrypted = base64.decode(line.substring(prefix.length).trim());
      final plain = EncryptionService.decryptBytes(encrypted, key);
      if (plain == null || plain.length < 5) return null;
      final seq = ByteData.sublistView(plain).getUint32(0);
      final idLen = plain[4];
      if (plain.length < 5 + idLen) return null;
      return AudioFrame(
        callId: utf8.decode(plain.sublist(5, 5 + idLen)),
        seq: seq,
        data: Uint8List.sublistView(plain, 5 + idLen),
      );
    } catch (_) {
      return null;
    }
  }
}
